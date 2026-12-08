import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fide/models/changelog.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/center/packages_panel.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/package_changelog_service.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:fide/services/tar_archive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

/// A changelog listing releases newest first, as most packages do.
const String _changelog = '''
# Changelog

## 2.0.0

- **Breaking**: drops `Client.old`.

## [1.2.0](https://example.com) - 2024-01-01

- Adds `Client.retry`.

## v1.1.0

- Fixes a crash.

## 1.0.0

- First release.
''';

/// A tar archive of [files], by path, as pub.dev serves a package's.
Uint8List _tar(Map<String, String> files) {
  const block = 512;
  final bytes = BytesBuilder();
  for (final MapEntry(key: path, value: text) in files.entries) {
    final content = utf8.encode(text);
    final header = Uint8List(block)
      ..setAll(0, utf8.encode(path))
      ..setAll(124, utf8.encode('${content.length.toRadixString(8)}\x00'))
      ..[156] = '0'.codeUnitAt(0);
    bytes
      ..add(header)
      ..add(content)
      ..add(Uint8List((block - content.length % block) % block));
  }
  bytes.add(Uint8List(block * 2));
  return bytes.toBytes();
}

/// A package pub reports with versions [current], [resolvable] and
/// [latest].
PubOutdatedPackage _package(
  String current,
  String resolvable,
  String latest, {
  String name = 'http',
  bool advisory = false,
}) => PubOutdatedPackage(
  name: name,
  kind: PubOutdatedPackage.directKind,
  current: current,
  resolvable: resolvable,
  latest: latest,
  isCurrentAffectedByAdvisory: advisory,
);

/// Runs no command: reports [report], records the packages upgraded and
/// fails with [failure] when set.
class _Maintenance extends ProjectMaintenanceService {
  _Maintenance(this.report) : super(const ProcessRunner());

  final PubOutdated report;
  final List<String> upgraded = [];
  Object? failure;
  int checks = 0;

  @override
  Future<PubOutdated> outdated(String projectPath) async {
    checks++;
    return report;
  }

  @override
  Future<List<PubOutdatedPackage>> upgrade(
    String projectPath,
    Iterable<PubOutdatedPackage> packages,
  ) async {
    if (failure case final error?) throw error;
    upgraded.addAll(packages.map((package) => package.name));
    return packages.toList();
  }
}

void main() {
  group('Changelog', () {
    test('reads each release under its heading, whatever its style', () {
      final changelog = Changelog.parse(_changelog);

      expect(changelog.entries.map((entry) => '${entry.version}'), [
        '2.0.0',
        '1.2.0',
        '1.1.0',
        '1.0.0',
      ]);
      expect(changelog.entries[1].notes, '- Adds `Client.retry`.');
    });

    test('lists what an upgrade brings, up to its target', () {
      final changes = Changelog.parse(_changelog).between('1.0.0', '1.2.0');

      expect(changes.entries.map((entry) => '${entry.version}'), [
        '1.2.0',
        '1.1.0',
      ]);
      expect(changes.markdown, startsWith('## 1.2.0\n\n- Adds'));
      expect(Changelog.parse('# Changelog\n\nNothing yet').isEmpty, isTrue);
    });
  });

  group('PubOutdatedPackage', () {
    test('tells an update, a breaking one and one held back', () {
      final minor = _package('1.0.0', '1.1.0', '1.1.0');
      expect(
        (minor.hasUpdate, minor.canUpgrade, minor.isBreaking),
        (true, true, false),
      );
      expect(_package('1.0.0', '2.0.0', '2.0.0').isBreaking, isTrue);
      expect(_package('0.4.1', '0.5.0', '0.5.0').isBreaking, isTrue);

      final heldBack = _package('7.0.1', '7.0.1', '7.2.0');
      expect(
        (heldBack.hasUpdate, heldBack.canUpgrade, heldBack.isHeldBack),
        (true, false, true),
      );
      expect(_package('1.0.0', '1.0.0', '1.0.0').hasUpdate, isFalse);
    });

    test('a report lists the packages needing attention first', () {
      final report = PubOutdated([
        _package('1.0.0', '1.1.0', '1.1.0', name: 'a'),
        _package('1.0.0', '1.0.0', '1.0.0', name: 'b'),
        _package('1.0.0', '1.0.0', '1.0.0', name: 'c', advisory: true),
      ]);

      expect(report.toReview.map((package) => package.name), ['c', 'a']);
      expect(report.upgradable.map((package) => package.name), ['a']);
    });
  });

  test('TarArchive finds a file by its path', () {
    final archive = _tar({
      'lib/http.dart': 'library;',
      './CHANGELOG.md': _changelog,
    });

    final changelog = TarArchive.file(
      archive,
      (path) => path == 'CHANGELOG.md',
    );

    expect(utf8.decode(changelog!), _changelog);
    expect(TarArchive.file(archive, (path) => path == 'README.md'), isNull);
  });

  group('PackageChangelogService', () {
    late Directory cache;

    setUp(() => cache = Directory.systemTemp.createTempSync('fide_pub_'));
    tearDown(() => cache.deleteSync(recursive: true));

    test('reads the pub cache when pub downloaded the version', () async {
      File('${cache.path}/hosted/pub.dev/http-2.0.0/CHANGELOG.md')
        ..createSync(recursive: true)
        ..writeAsStringSync(_changelog);
      final client = MockClient((_) async => http.Response('', 500));

      final changelog = await PackageChangelogService(
        client,
        pubCache: cache.path,
      ).read('http', '2.0.0');

      expect(changelog!.entries.first.version.toString(), '2.0.0');
    });

    test('else unpacks the archive pub.dev serves', () async {
      final requests = <Uri>[];
      final client = MockClient((request) async {
        requests.add(request.url);
        return request.url.path.endsWith('.tar.gz')
            ? http.Response.bytes(
                gzip.encode(_tar({'CHANGELOG.md': _changelog})),
                200,
              )
            : http.Response(
                jsonEncode({
                  'archive_url': 'https://pub.dev/archives/http-2.0.0.tar.gz',
                }),
                200,
              );
      });

      final changelog = await PackageChangelogService(
        client,
        pubCache: cache.path,
      ).read('http', '2.0.0');

      expect(changelog!.entries, hasLength(4));
      expect(requests.first.path, '/api/packages/http/versions/2.0.0');
      expect(
        PackageChangelogService(
          MockClient((_) async => http.Response('', 404)),
          pubCache: cache.path,
        ).read('http', '9.0.0'),
        throwsA(isA<HttpException>()),
      );
    });
  });

  group('PackageUpdatesNotifier', () {
    late _Maintenance maintenance;
    late ProviderContainer container;

    setUp(() {
      maintenance = _Maintenance(
        PubOutdated([_package('1.0.0', '1.1.0', '1.1.0')]),
      );
      container = ProviderContainer(
        overrides: [
          currentProjectPathProvider.overrideWith((_) => '/demo'),
          projectMaintenanceServiceProvider.overrideWithValue(maintenance),
        ],
      );
    });

    tearDown(() => container.dispose());

    test('upgrades one package, then checks again', () async {
      final report = await container.read(packageUpdatesProvider.future);

      final outcome = await container
          .read(packageUpdatesProvider.notifier)
          .upgrade(report!.upgradable);
      await container.read(packageUpdatesProvider.future);

      expect(outcome?.message, 'Upgraded http to 1.1.0');
      expect(maintenance.upgraded, ['http']);
      expect(maintenance.checks, 2);
    });

    test('a conflict says pubspec.yaml is unchanged', () async {
      maintenance.failure = const VersionConflictException(
        'http 1.1.0 conflicts',
        'http',
      );

      final outcome = await container
          .read(packageUpdatesProvider.notifier)
          .upgrade(const []);

      expect(outcome?.tone, StatusTone.error);
      expect(outcome?.message, contains('pubspec.yaml is unchanged'));
    });
  });

  testWidgets('the Packages view opens a package on its changes', (
    tester,
  ) async {
    final report = PubOutdated([
      _package('1.0.0', '1.2.0', '2.0.0'),
      _package('3.0.0', '3.0.0', '3.0.0', name: 'path'),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProjectPathProvider.overrideWith((_) => '/demo'),
          projectMaintenanceServiceProvider.overrideWithValue(
            _Maintenance(report),
          ),
          packageChangelogProvider.overrideWith(
            (ref, _) async => Changelog.parse(_changelog),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: PackagesPanel())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 of 2 packages to review'), findsOneWidget);
    expect(find.text('1.0.0 → 1.2.0'), findsOneWidget);
    // Accepted once reviewed: no upgrade before the review opens
    expect(find.text('Upgrade'), findsNothing);

    await tester.tap(find.text('http'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Adds'), findsOneWidget);
    expect(find.textContaining('drops'), findsOneWidget);
    expect(find.textContaining('First release'), findsNothing);
    expect(find.textContaining('hold http at 1.2.0'), findsOneWidget);
    // A row's actions are built full and compact, for a narrow panel
    expect(find.text('Upgrade'), findsWidgets);
  });
}
