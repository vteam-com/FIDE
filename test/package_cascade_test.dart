import 'dart:convert';

import 'package:fide/models/package_cascade.dart';
import 'package:fide/models/package_manifest.dart';
import 'package:fide/models/package_resolution.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/services/package_resolution_reader.dart';
import 'package:fide/services/pub_dev.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_files.dart';

/// The package [name], declared unless [kind] says otherwise, at
/// [current], resolving to [resolvable], [latest] its newest.
PubOutdatedPackage _package(
  String name,
  String current,
  String resolvable, {
  String? latest,
  String kind = PubOutdatedPackage.directKind,
}) => PubOutdatedPackage(
  name: name,
  kind: kind,
  current: current,
  resolvable: resolvable,
  latest: latest ?? resolvable,
);

/// The manifest of [name] at [version], needing [dependencies].
PackageManifest _manifest(
  String name,
  String version, [
  Map<String, String> dependencies = const {},
]) => PackageManifest(name: name, version: version, dependencies: dependencies);

/// Story's case: fpaint's new release needs newer archive, http and image
/// than the app resolves, and image's new release a newer xml; the app
/// pins archive and xml exactly, lets http move within a caret, and
/// image comes through fpaint.
final _report = PubOutdated([
  _package('fpaint', '2.3.1', '2.3.3'),
  _package('archive', '4.7.1', '4.8.0'),
  _package('http', '1.6.0', '1.7.0'),
  _package('image', '4.13.0', '4.14.0', kind: 'transitive'),
  _package('xml', '7.1.0', '7.2.0'),
  _package('path', '1.9.0', '1.9.0'),
]);

/// Story's pubspec.yaml.
final _pubspec = Pubspec.parse(
  'dependencies:\n'
  '  fpaint: any\n'
  '  archive: 4.7.1\n'
  '  http: ^1.6.0\n'
  '  xml: 7.1.0\n'
  '  path: 1.9.0\n',
);

/// The packages resolved now.
final _locked = {
  for (final manifest in [
    _manifest('fpaint', '2.3.1', {
      'archive': '^4.7.0',
      'http': '^1.6.0',
      'image': '^4.13.0',
    }),
    _manifest('image', '4.13.0', {'archive': '^4.0.0', 'xml': '^7.1.0'}),
    _manifest('archive', '4.7.1', {'path': '^1.8.0'}),
    _manifest('http', '1.6.0'),
    _manifest('xml', '7.1.0'),
    _manifest('path', '1.9.0'),
  ])
    manifest.name: manifest,
};

/// The releases pub's cache lists, by name and version.
final _releases = {
  for (final manifest in [
    _manifest('fpaint', '2.3.3', {
      'archive': '^4.8.0',
      'http': '^1.7.0',
      'image': '^4.14.0',
      'path': '^1.9.0',
    }),
    _manifest('image', '4.14.0', {'archive': '^4.0.0', 'xml': '^7.2.0'}),
    _manifest('archive', '4.8.0', {'path': '^1.8.0'}),
    _manifest('http', '1.7.0'),
    _manifest('xml', '7.2.0'),
  ])
    '${manifest.name} ${manifest.version}': manifest,
};

/// The release of [name] at [version] in [_releases].
PackageManifest? _release(String name, String version) =>
    _releases['$name $version'];

void main() {
  group('PackageCascade.ofUpgrade', () {
    test('lists the pins the new version outgrows, through the packages it '
        'needs, leaving pub the ones a range already allows', () {
      final cascade = PackageCascade.ofUpgrade(
        _report.byName['fpaint']!,
        report: _report.byName,
        pubspec: _pubspec,
        locked: _locked,
        release: _release,
      );

      // http moves within its caret, and image isn't declared: pub moves
      // them, pubspec.yaml need not
      expect(cascade.moves.map((move) => move.text), [
        'archive 4.7.1 → 4.8.0',
        'xml 7.1.0 → 7.2.0',
      ]);
      expect(cascade.isComplete, isTrue);
      expect(cascade.withMoves('2.3.3'), '2.3.3 and the 2 packages it needs');
      expect(cascade.packages.map((package) => package.name), [
        'archive',
        'xml',
      ]);
    });

    test('moves a package resolved whose pin excludes the new version', () {
      final report = {
        'cross_file': _package('cross_file', '0.3.5', '0.4.0'),
        'file_picker': _package('file_picker', '13.6.3', '14.0.0'),
      };

      final cascade = PackageCascade.ofUpgrade(
        report['cross_file']!,
        report: report,
        pubspec: Pubspec.parse(
          'dependencies:\n  cross_file: ^0.3.5\n  file_picker: 13.6.3\n',
        ),
        locked: {
          'file_picker': _manifest('file_picker', '13.6.3', {
            'cross_file': '^0.3.5',
          }),
        },
        release: (name, version) => switch ((name, version)) {
          ('cross_file', '0.4.0') => _manifest(name, version),
          ('file_picker', '14.0.0') => _manifest(name, version, {
            'cross_file': '^0.4.0',
          }),
          _ => null,
        },
      );

      expect(cascade.moves.map((move) => move.text), [
        'file_picker 13.6.3 → 14.0.0',
      ]);
      expect(cascade.moves.single.isBreaking, isTrue);
    });

    test('tells it may need more when a release is not in the cache, and '
        'never moves an overridden package', () {
      final cascade = PackageCascade.ofUpgrade(
        _report.byName['fpaint']!,
        report: _report.byName,
        pubspec: _pubspec,
        locked: _locked,
        release: (name, version) =>
            name == 'image' ? null : _release(name, version),
        overridden: const {'archive'},
      );

      expect(cascade.moves, isEmpty);
      expect(cascade.isComplete, isFalse);
      expect(cascade.isEmpty, isFalse);
    });
  });

  test('PackageCascade.ofOverride forces the latest of every package the '
      'latest needs, whatever accepts it', () {
    final report = {
      'desktop_drop': _package(
        'desktop_drop',
        '0.8.4',
        '0.8.4',
        latest: '0.9.2',
      ),
      'cross_file': _package(
        'cross_file',
        '0.3.5+5',
        '0.3.5+5',
        latest: '0.4.1',
        kind: 'transitive',
      ),
      'plugin_platform_interface': _package(
        'plugin_platform_interface',
        '2.1.8',
        '2.1.8',
        kind: 'transitive',
      ),
    };

    final cascade = PackageCascade.ofOverride(
      report['desktop_drop']!,
      report: report,
      release: (name, version) => switch ((name, version)) {
        ('desktop_drop', '0.9.2') => _manifest(name, version, {
          'cross_file': '^0.4.0',
          'plugin_platform_interface': '^2.0.0',
        }),
        ('cross_file', '0.4.1') => _manifest(name, version),
        _ => null,
      },
    );

    expect(cascade.moves.map((move) => move.text), [
      'cross_file 0.3.5+5 → 0.4.1',
    ]);
    expect(cascade.isComplete, isTrue);
  });

  test('PackageResolution keeps the upgrades taking another package', () {
    final resolution = PackageResolution.of(
      _report,
      pubspec: _pubspec,
      locked: _locked,
      release: _release,
    );

    expect(resolution.upgrades.keys, ['fpaint']);
    expect(resolution.upgradeOf('http'), PackageCascade.none);
    expect(resolution.overrides, isEmpty);
    expect(
      resolution,
      PackageResolution.of(
        _report,
        pubspec: _pubspec,
        locked: _locked,
        release: _release,
      ),
    );
  });

  group('PackageResolutionReader', () {
    final folder = useTempDir('fide_cascade_');

    test('reads the releases from the version listings pub keeps', () {
      final root = folder().path;
      final project = '$root/app';
      final cache = '$root/cache';
      writeFile(
        '$project/pubspec.yaml',
        'name: app\ndependencies:\n  a: 1.0.0\n  b: 1.0.0\n',
      );
      for (final (name, needs) in [('a', 'b: ^1.0.0'), ('b', '')]) {
        writeFile(
          '$root/packages/$name/pubspec.yaml',
          'name: $name\nversion: 1.0.0\ndependencies:\n  $needs\n',
        );
      }
      writeFile(
        '$project/.dart_tool/package_config.json',
        jsonEncode({
          'configVersion': 2,
          'packages': [
            {'name': 'app', 'rootUri': '../'},
            for (final name in ['a', 'b'])
              {'name': name, 'rootUri': 'file://$root/packages/$name'},
          ],
        }),
      );
      for (final (name, needs) in [
        ('a', {'b': '^1.1.0'}),
        ('b', const <String, String>{}),
      ]) {
        writeFile(
          PubDev.listingIn(cache, name)!.path,
          jsonEncode({
            'versions': [
              {
                'version': '1.1.0',
                'pubspec': {'name': name, 'dependencies': needs},
              },
            ],
          }),
        );
      }

      final resolution = PackageResolutionReader.readSync(
        project,
        PubOutdated([
          _package('a', '1.0.0', '1.1.0'),
          _package('b', '1.0.0', '1.1.0'),
        ]),
        pubCache: cache,
      );

      expect(resolution.upgradeOf('a').moves.map((move) => move.text), [
        'b 1.0.0 → 1.1.0',
      ]);
      expect(resolution.upgradeOf('b'), PackageCascade.none);
    });
  });
}
