import 'dart:convert';

import 'package:fide/models/package_hold.dart';
import 'package:fide/models/package_holds.dart';
import 'package:fide/models/package_manifest.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/services/pub_dev.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/services/package_resolution_reader.dart';
import 'package:fide/services/pubspec_upgrader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_files.dart';

/// The direct dependency [name], at [current], whose [latest] version
/// resolves no further than [resolvable].
PubOutdatedPackage _held(
  String name,
  String current,
  String latest, {
  String? resolvable,
}) => PubOutdatedPackage(
  name: name,
  kind: PubOutdatedPackage.directKind,
  current: current,
  resolvable: resolvable ?? current,
  latest: latest,
);

void main() {
  group('PackageHolds', () {
    test('tells the Flutter SDK pinning a package it uses', () {
      final package = _held('material_color_utilities', '0.13.0', '0.13.1');

      final holds = PackageHolds.of(
        [package],
        pubspec: Pubspec.parse(
          'dependencies:\n  material_color_utilities: ^0.13.0\n',
        ),
        locked: const {
          'flutter': PackageManifest(
            name: 'flutter',
            isSdk: true,
            dependencies: {'material_color_utilities': '0.13.0'},
          ),
          'meta': PackageManifest(name: 'meta', version: '1.19.0'),
        },
      );

      expect(holds.heldBy(package.name), 'Flutter SDK');
      expect(holds.reasonsOf(package), [
        'flutter (Flutter SDK) needs material_color_utilities 0.13.0',
      ]);
      expect(holds.canOverride(package), isTrue);
      expect(holds.overridesFile, 'pubspec.yaml');
    });

    test('names the outermost package keeping a dependency the latest '
        'needs, and the pin of pubspec.yaml', () {
      final package = _held('desktop_drop', '0.8.4', '0.9.2');
      const needsOldCrossFile = {'cross_file': '^0.3.5+4'};

      final holds = PackageHolds.of(
        [package],
        pubspec: Pubspec.parse('dependencies:\n  desktop_drop: 0.8.4\n'),
        locked: const {
          'cross_file': PackageManifest(name: 'cross_file', version: '0.3.5+5'),
          // Its own version needs the old one too: no reason
          'desktop_drop': PackageManifest(
            name: 'desktop_drop',
            version: '0.8.4',
            dependencies: {'cross_file': '^0.3.0'},
          ),
          'file_picker': PackageManifest(
            name: 'file_picker',
            version: '13.6.3',
            dependencies: {
              ...needsOldCrossFile,
              'file_picker_platform_interface': '^4.5.0',
            },
          ),
          // A platform package of file_picker: told through it
          'file_picker_platform_interface': PackageManifest(
            name: 'file_picker_platform_interface',
            version: '4.5.0',
            dependencies: needsOldCrossFile,
          ),
        },
        latest: const {
          'desktop_drop': PackageManifest(
            name: 'desktop_drop',
            version: '0.9.2',
            dependencies: {'cross_file': '^0.4.0'},
          ),
        },
      );

      expect(holds.heldBy(package.name), 'file_picker');
      expect(holds.reasonsOf(package), [
        'desktop_drop 0.9.2 needs cross_file ^0.4.0, but file_picker 13.6.3 '
            'needs ^0.3.5+4',
        'pubspec.yaml asks for 0.8.4',
      ]);
    });

    test('tells an SDK too old and the overrides pub reads, never '
        'overriding a path', () {
      final pinned = _held('meta', '1.15.0', '1.19.0');
      final local = _held('fcheck', '1.7.0', '1.8.0');
      final recent = _held('xml', '6.0.0', '7.0.0');

      final holds = PackageHolds.of(
        [pinned, local, recent],
        pubspec: Pubspec.parse('dependency_overrides:\n  meta: 1.0.0\n'),
        pubspecOverrides: Pubspec.parse(
          'dependency_overrides:\n'
          '  meta: 1.15.0\n'
          '  fcheck:\n'
          '    path: ../fcheck\n',
        ),
        latest: const {
          'xml': PackageManifest(
            name: 'xml',
            version: '7.0.0',
            environment: {Pubspec.sdkKey: '^3.15.0'},
          ),
        },
        sdks: const {Pubspec.sdkKey: '3.14.3'},
      );

      // pubspec_overrides.yaml's replace the pubspec's, as pub reads them
      expect(holds.overridesFile, 'pubspec_overrides.yaml');
      expect(holds.reasonsOf(pinned), [
        'dependency_overrides in pubspec_overrides.yaml pins 1.15.0',
      ]);
      expect(holds.heldBy(pinned.name), 'dependency_overrides');
      expect(holds.isOverridden(local.name), isTrue);
      expect(holds.canOverride(pinned), isTrue);
      expect(holds.canOverride(local), isFalse);
      expect(holds.reasonsOf(recent), [
        'xml 7.0.0 needs Dart ^3.15.0, and Dart 3.14.3 is installed',
      ]);
      expect(holds.heldBy(recent.name), 'Dart 3.14.3');
    });

    test('offers no override while an older version can be upgraded to', () {
      final holds = PackageHolds.of([
        _held('http', '1.0.0', '2.0.0', resolvable: '1.2.0'),
      ], pubspec: Pubspec.parse(''));

      expect(
        holds.canOverride(_held('http', '1.0.0', '2.0.0', resolvable: '1.2.0')),
        isFalse,
      );
      expect(holds.heldBy('http'), isNull);
    });
  });

  group('PubspecUpgrader.withOverrides', () {
    test('adds the section, keeping the rest', () {
      expect(
        PubspecUpgrader.withOverrides(
          'name: demo\n'
          'dependencies:\n'
          '  # Pinned by the Flutter SDK\n'
          '  material_color_utilities: ^0.13.0\n',
          const {'material_color_utilities': '0.13.1'},
        ),
        'name: demo\n'
        'dependencies:\n'
        '  # Pinned by the Flutter SDK\n'
        '  material_color_utilities: ^0.13.0\n'
        'dependency_overrides:\n'
        '  material_color_utilities: 0.13.1\n',
      );
    });

    test('raises an override, and adds others beside it', () {
      const overrides =
          'dependency_overrides:\n'
          '  meta: 1.15.0\n'
          '  fcheck:\n'
          '    path: ../fcheck\n';

      expect(
        PubspecUpgrader.withOverrides(overrides, const {
          'meta': '1.19.0',
          'xml': '7.0.0',
          'archive': '4.8.0',
        }),
        allOf(
          contains('  meta: 1.19.0\n'),
          contains('  xml: 7.0.0'),
          contains('  archive: 4.8.0'),
          contains('    path: ../fcheck'),
        ),
      );
    });
  });

  group('PackageResolutionReader', () {
    final folder = useTempDir('fide_holds_');

    test('reads the packages pub resolved, the latest listed and the SDK', () {
      final root = folder().path;
      final project = '$root/app';
      final flutter = '$root/flutter';
      writeFile(
        '$project/pubspec.yaml',
        'name: app\ndependencies:\n  x: ^1.0.0\n',
      );
      writeFile(
        '$flutter/packages/flutter/pubspec.yaml',
        'name: flutter\ndependencies:\n  x: 1.0.0\n',
      );
      writeFile(
        '$flutter/bin/cache/flutter.version.json',
        jsonEncode({'frameworkVersion': '3.50.3', 'dartSdkVersion': '3.14.3'}),
      );
      writeFile(
        '$project/.dart_tool/package_config.json',
        jsonEncode({
          'configVersion': 2,
          'packages': [
            {'name': 'app', 'rootUri': '../'},
            {'name': 'flutter', 'rootUri': 'file://$flutter/packages/flutter'},
          ],
          'flutterRoot': 'file://$flutter',
        }),
      );
      writeFile(
        PubDev.listingIn('$root/cache', 'x')!.path,
        jsonEncode({
          'versions': [
            {
              'version': '2.0.0',
              'pubspec': {
                'name': 'x',
                'environment': {'sdk': '^3.15.0'},
              },
            },
          ],
        }),
      );
      final x = _held('x', '1.0.0', '2.0.0');

      final resolution = PackageResolutionReader.readSync(
        project,
        PubOutdated([x]),
        pubCache: '$root/cache',
      );

      expect(resolution.holds.reasonsOf(x), [
        'flutter (Flutter SDK) needs x 1.0.0',
        'x 2.0.0 needs Dart ^3.15.0, and Dart 3.14.3 is installed',
        'pubspec.yaml asks for ^1.0.0',
      ]);
    });
  });

  test('a hold tells who holds a package, without its version', () {
    const hold = PackageHold(
      HoldKind.package,
      holder: 'file_picker',
      version: '13.6.3',
      accepts: '^0.3.5+4',
    );

    expect(hold.by, 'file_picker');
    expect(
      hold.text('cross_file', '0.4.1'),
      'file_picker 13.6.3 needs '
      'cross_file ^0.3.5+4',
    );
  });
}
