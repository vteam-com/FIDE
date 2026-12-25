import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/changelog.dart';
import 'package:fide/models/dead_package.dart';
import 'package:fide/models/dead_package_report.dart';
import 'package:fide/models/package_cascade.dart';
import 'package:fide/models/package_declaration.dart';
import 'package:fide/models/package_freshness.dart';
import 'package:fide/models/package_health.dart';
import 'package:fide/models/package_hold.dart';
import 'package:fide/models/package_holds.dart';
import 'package:fide/models/package_lists.dart';
import 'package:fide/models/package_name_use.dart';
import 'package:fide/models/package_resolution.dart';
import 'package:fide/models/package_risks.dart';
import 'package:fide/models/package_usage.dart';
import 'package:fide/models/packages_findings.dart';
import 'package:fide/models/packages_health.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/semantic_version.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/left/left_panel_tabs.dart';
import 'package:fide/panels/left/packages_panel.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/package_inline_controller.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/dead_package_analyzer.dart';
import 'package:fide/services/package_changelog_service.dart';
import 'package:fide/services/package_health_service.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:fide/services/tar_archive.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pub_semver/pub_semver.dart';

import 'disk_services.dart';
import 'disk_usage_test_support.dart';
import 'notifier_container.dart';
import 'test_files.dart';
import 'widget_test_support.dart';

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

/// When the health checks below are made.
final DateTime _checkedAt = DateTime.utc(2026, 12);

/// A version listing, as pub keeps it and pub.dev serves it, of versions
/// published on the dates given, each requiring Dart [dart] and Flutter
/// [flutter].
Map<String, dynamic> _listing(
  Map<String, DateTime> published, {
  String dart = '^3.4.0',
  String? flutter,
}) => {
  'versions': [
    for (final MapEntry(key: version, value: date) in published.entries)
      {
        'version': version,
        'published': date.toIso8601String(),
        'pubspec': {
          'environment': {'sdk': dart, 'flutter': ?flutter},
        },
      },
  ],
};

/// A pub.dev score of [granted] of 160 pub points.
Map<String, dynamic> _score(int granted) => {
  'grantedPoints': granted,
  'maxPoints': 160,
  'likeCount': 1200,
  'downloadCount30Days': 4100000,
  'tags': ['publisher:dart.dev', 'sdk:flutter'],
};

/// The health of [package], last released [lastRelease] with [granted]
/// pub points.
PackageHealth _health(
  PubOutdatedPackage package, {
  required DateTime lastRelease,
  int granted = 160,
  String dart = '^3.4.0',
  String? flutter,
}) => PackageHealth.fromJson(
  package,
  checkedAt: _checkedAt,
  listing: _listing(
    {package.current!: lastRelease},
    dart: dart,
    flutter: flutter,
  ),
  score: _score(granted),
);

/// Runs no command: reports [report], records the packages upgraded and
/// fails with [failure] when set.
class _Maintenance extends ProjectMaintenanceService {
  _Maintenance(this.report) : super(const ProcessRunner(), config: diskConfig);

  final PubOutdated report;
  final List<String> upgraded = [];
  final List<String> removed = [];
  final List<String> overridden = [];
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

  @override
  Future<String> overridesFile(String projectPath) async =>
      'pubspec_overrides.yaml';

  @override
  Future<void> overrideVersions(
    String projectPath,
    Map<String, String> versions,
  ) async {
    if (failure case final error?) throw error;
    overridden.addAll([
      for (final MapEntry(key: name, value: version) in versions.entries)
        '$name $version',
    ]);
  }

  @override
  Future<List<String>> removeDependencies(
    String projectPath,
    Iterable<String> names,
  ) async {
    removed.addAll(names);
    return names.toList();
  }
}

/// The project's dead packages: [name], a plugin when [isPlugin].
DeadPackageReport _dead(String name, {bool isPlugin = false}) =>
    DeadPackageReport(
      pubspecPath: '/demo/pubspec.yaml',
      packages: [DeadPackage(name: name, line: 1, isPlugin: isPlugin)],
    );

/// An analyzer finding `http` dead, whatever the project.
class _HttpDeadAnalyzer extends DeadPackageAnalyzer {
  const _HttpDeadAnalyzer();

  @override
  DeadPackageReport analyze(String projectPath) => _dead('http');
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
      final changelog = Changelog.parse(_changelog);
      final changes = changelog.between('1.0.0', '1.2.0')!;

      expect(changes.entries.map((entry) => '${entry.version}'), [
        '1.2.0',
        '1.1.0',
      ]);
      expect(changes.markdown, startsWith('## 1.2.0\n\n- Adds'));
      expect(Changelog.parse('# Changelog\n\nNothing yet').isEmpty, isTrue);
      expect(changelog.between('any', '1.2.0'), isNull);
    });
  });

  test('PackagesFindings tells each list holding some, as text', () {
    final outdated = PubOutdated([
      _package('1.0.0', '2.0.0', '2.0.0', advisory: true),
      _package('1.0.0', '1.0.0', '2.0.0', name: 'yaml'),
      _package('5.0.0', '5.0.0', '6.0.0', name: 'xml'),
      _package('3.0.0', '3.0.0', '3.0.0', name: 'path'),
    ]);
    final lists = PackageLists.of(
      outdated,
      isHosted: (_) => true,
      isDead: (name) => name == 'path',
    );
    const holds = PackageHolds(
      byPackage: {
        'xml': [
          PackageHold(HoldKind.flutterSdk, holder: 'flutter', accepts: '5.0.0'),
        ],
      },
    );

    expect(
      PackagesFindings(
        lists: lists,
        dead: _dead('path'),
        resolution: PackageResolution(
          holds: holds,
          upgrades: {
            'http': PackageCascade(
              moves: [
                PackageMove(
                  _package('1.15.0', '1.17.0', '1.17.0', name: 'meta'),
                  '1.17.0',
                ),
              ],
            ),
          },
        ),
      ).shareText('Demo'),
      'Demo\n\n'
      'Dead Packages (1):\n'
      '- path 3.0.0: No file of the project imports it, and no tool runs it'
      '\n\n'
      'To Review (1):\n'
      '- http 1.0.0 → 2.0.0: breaking release · '
      'A security advisory affects http 1.0.0 · '
      'raises meta 1.15.0 → 1.17.0 with it\n\n'
      'Held Back (2):\n'
      '- yaml 1.0.0 → 2.0.0: may not be mutually compatible\n'
      '- xml 5.0.0 → 6.0.0: flutter (Flutter SDK) needs xml 5.0.0',
    );
    expect(
      PackagesFindings(
        lists: PackageLists.of(
          PubOutdated(const []),
          isHosted: (_) => true,
          isDead: (_) => false,
        ),
      ).shareText('Demo'),
      'Demo\n\nAll up to date',
    );
  });

  group('PubOutdatedPackage', () {
    test('tells an update, a breaking one and one not yet compatible', () {
      final minor = _package('1.0.0', '1.1.0', '1.1.0');
      expect(
        (minor.hasUpdate, minor.canUpgrade, minor.isBreaking),
        (true, true, false),
      );
      expect(_package('1.0.0', '2.0.0', '2.0.0').isBreaking, isTrue);
      expect(_package('0.4.1', '0.5.0', '0.5.0').isBreaking, isTrue);

      final incompatible = _package('7.0.1', '7.0.1', '7.2.0');
      expect(
        (
          incompatible.hasUpdate,
          incompatible.canUpgrade,
          incompatible.isLatestIncompatible,
        ),
        (true, false, true),
      );
      expect(_package('1.0.0', '1.0.0', '1.0.0').hasUpdate, isFalse);
    });

    test('a report lists the packages needing attention first', () {
      final report = PubOutdated([
        _package('1.0.0', '1.1.0', '1.1.0', name: 'a'),
        _package('1.0.0', '1.0.0', '1.0.0', name: 'b'),
        _package('1.0.0', '1.0.0', '1.0.0', name: 'c', advisory: true),
        _package('7.0.1', '7.0.1', '7.2.0', name: 'xml'),
      ]);

      expect(report.toReview.map((package) => package.name), ['c', 'a']);
      expect(report.heldBack.map((package) => package.name), ['xml']);
      expect(report.upgradable.map((package) => package.name), ['a']);
    });

    test('the lists set the dead and unhosted packages apart', () {
      final report = PubOutdated([
        _package('1.0.0', '1.1.0', '1.1.0', name: 'a'),
        _package('1.0.0', '1.0.0', '1.0.0', name: 'b'),
        _package('1.0.0', '1.0.0', '1.0.0', name: 'c', advisory: true),
        _package('1.0.0', '1.1.0', '1.1.0', name: 'dead'),
        _package('1.0.0', '1.1.0', '1.1.0', name: 'local'),
        _package('7.0.1', '7.0.1', '7.2.0', name: 'xml'),
      ]);

      final lists = PackageLists.of(
        report,
        isHosted: (name) => name != 'local',
        isDead: (name) => name == 'dead',
      );

      List<String> names(List<PubOutdatedPackage> packages) => [
        for (final package in packages) package.name,
      ];
      expect(names(lists.dead), ['dead']);
      expect(names(lists.toReview), ['c', 'a']);
      expect(names(lists.heldBack), ['xml']);
      expect(names(lists.upToDate), ['b']);
      expect(lists.isUrgent, isTrue);
    });
  });

  group('PackageHealth', () {
    final package = _package('1.0.0', '1.0.0', '1.0.0');

    test('a fresh package with full pub points scores 100', () {
      final health = _health(
        package,
        lastRelease: DateTime.utc(2026, 9),
        flutter: '>=3.22.0',
      );

      expect(health.freshness, PackageFreshness.fresh);
      expect((health.score, health.isWeak), (100, false));
      expect(health.weaknesses, isEmpty);
      expect(health.strengths, [
        'Released 3 months ago',
        '160/160 pub points',
        'dart.dev publisher',
      ]);
      // The version in use is the last: its release told once
      expect(health.facts, [
        '1.2K likes',
        '4.1M downloads/month',
        'Dart 3.4.0+',
        'Flutter 3.22.0+',
      ]);
    });

    test('age and missing pub points lower the score', () {
      final aging = _health(
        package,
        lastRelease: DateTime.utc(2025, 6),
        granted: 120,
      );
      expect(aging.freshness, PackageFreshness.aging);
      // 25 for its age, a quarter of the 50 pub points can cost, rounded up
      expect((aging.score, aging.isWeak), (62, false));
      expect(aging.weaknesses, ['No release in 1 year', '120/160 pub points']);
      expect(
        PackageHealth.fromJson(
          package,
          checkedAt: _checkedAt,
          listing: _listing({
            '1.0.0': DateTime.utc(2025, 6),
            '1.1.0': DateTime.utc(2026, 9),
          }),
        ).facts,
        ['Dart 3.4.0+', 'uses 1.0.0 from 1 year ago'],
      );

      // Finished rather than abandoned: every pub point still granted
      final stale = _health(package, lastRelease: DateTime.utc(2023));
      expect(stale.freshness, PackageFreshness.stale);
      expect((stale.score, stale.isWeak), (50, false));
      expect(
        _health(package, lastRelease: DateTime.utc(2023), granted: 150).isWeak,
        isTrue,
      );
    });

    test('a package at risk scores nothing, but is no weak one', () {
      final risky = _health(
        _package('1.0.0', '1.0.0', '1.0.0', advisory: true),
        lastRelease: DateTime.utc(2026, 9),
      );

      expect((risky.score, risky.isWeak), (0, false));
    });

    test('unknown, as offline, it costs nothing and is not scored', () {
      final health = PackageHealth.fromJson(package, checkedAt: _checkedAt);

      expect(health.freshness, PackageFreshness.unknown);
      expect(
        (health.isScored, health.score, health.isWeak),
        (false, 100, false),
      );
      expect(health.facts, isEmpty);
    });

    test('the project needs the highest SDK its packages require', () {
      final health = PackagesHealth([
        _health(
          package,
          lastRelease: DateTime.utc(2023),
          granted: 120,
          dart: '>=3.0.0 <4.0.0',
          flutter: '>=3.10.0',
        ),
        _health(
          _package('2.0.0', '2.0.0', '2.0.0', name: 'path'),
          lastRelease: DateTime.utc(2026, 9),
          dart: '^3.6.0',
        ),
      ]);

      expect(health.dartRequired, (version: Version(3, 6, 0), package: 'path'));
      expect(health.flutterRequired?.version, Version(3, 10, 0));
      // The pubspec's own choice beside them; an SDK nobody constrains
      // left out
      expect(
        PackagesHealth(health.packages, dartDeclared: '^3.14.0').sdks.map(
          (sdk) => (sdk.name, '${sdk.allowed}', '${sdk.needed?.version}'),
        ),
        [('Dart', '3.14.0', '3.6.0'), ('Flutter', 'null', '3.10.0')],
      );
      expect(PackagesHealth(const []).sdks, isEmpty);
      expect(health.weak.map((weak) => weak.name), ['http']);
      expect(SemanticVersion.lowerBound('any'), isNull);
    });
  });

  group('PackageRisks', () {
    test('a discontinued package lowers the score at its pubspec line', () {
      final report = PubOutdated([
        _package('1.0.0', '1.1.0', '1.1.0', name: 'safe'),
        const PubOutdatedPackage(
          name: 'old',
          kind: PubOutdatedPackage.directKind,
          current: '1.0.0',
          resolvable: '1.0.0',
          latest: '1.0.0',
          isDiscontinued: true,
          replacedBy: 'new',
        ),
      ]);

      final risks = PackageRisks.of(
        report,
        pubspecPath: '/demo/pubspec.yaml',
        lines: {'old': 7},
      );
      final issue = risks.issue('/demo')!;

      expect(risks.deduction, 10);
      expect(issue.tone, StatusTone.error);
      expect(issue.label, startsWith('Risky packages: -10%'));
      expect(issue.findings.single.location.line, 7);
      expect(
        issue.findings.single.text,
        'old is discontinued, replaced by new',
      );
      // Replacing it is the user's choice: no fix, no AI
      expect(issue.quickFixes, isEmpty);
      expect(issue.aiVerb, isNull);
    });

    test('weak packages cost less, each in a capped issue of its own', () {
      final weak = [
        for (final name in ['a', 'b', 'c', 'd', 'e', 'f'])
          _health(
            _package('1.0.0', '1.0.0', '1.0.0', name: name),
            lastRelease: DateTime.utc(2023),
            granted: 120,
          ),
      ];
      final risks = PackageRisks.of(
        PubOutdated([for (final health in weak) health.package]),
        pubspecPath: '/demo/pubspec.yaml',
        weak: weak,
        lines: {'a': 9},
      );
      final issue = risks.weakIssue('/demo')!;

      expect(risks.deduction, 10);
      expect(risks.issues('/demo').map((issue) => issue.title), [
        PackageRisks.weakTitle,
      ]);
      expect(issue.tone, StatusTone.warning);
      expect(issue.label, startsWith('Weak packages: -10%'));
      expect(issue.findings.first.location.line, 9);
      expect(
        issue.findings.first.text,
        'a: No release in 3 years, 120/160 pub points',
      );
      expect(issue.quickFixes, isEmpty);
      expect(issue.aiVerb, isNull);
    });

    test('an upgrade fixes an advisory, and the cost is capped', () {
      final risks = PackageRisks.of(
        PubOutdated([
          for (final name in ['a', 'b', 'c', 'd'])
            _package('1.0.0', '1.0.1', '1.0.1', name: name, advisory: true),
        ]),
        pubspecPath: '/demo/pubspec.yaml',
      );

      expect(risks.deduction, 30);
      expect(risks.issue('/demo')!.quickFixes, [QuickFix.upgradePackages]);
      expect(
        PackageRisks.of(
          PubOutdated([_package('1.0.0', '1.1.0', '1.1.0')]),
          pubspecPath: '/demo/pubspec.yaml',
        ).issue('/demo'),
        isNull,
      );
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
    final cache = useTempDir('fide_pub_');

    test('reads the pub cache when pub downloaded the version', () async {
      writeFile(
        '${cache().path}/hosted/pub.dev/http-2.0.0/CHANGELOG.md',
        _changelog,
      );
      final client = MockClient((_) async => http.Response('', 500));

      final changelog = await PackageChangelogService(
        client,
        pubCache: cache().path,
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
        pubCache: cache().path,
      ).read('http', '2.0.0');

      expect(changelog!.entries, hasLength(4));
      expect(requests.first.path, '/api/packages/http/versions/2.0.0');
      expect(
        PackageChangelogService(
          MockClient((_) async => http.Response('', 404)),
          pubCache: cache().path,
        ).read('http', '9.0.0'),
        throwsA(isA<HttpException>()),
      );
    });
  });

  group('PackageHealthService', () {
    final cache = useTempDir('fide_pub_');

    test('reads the listing pub keeps, then the score on pub.dev', () async {
      writeFile(
        '${cache().path}/hosted/pub.dev/.cache/http-versions.json',
        jsonEncode(
          _listing({
            '1.0.0': DateTime.utc(2025, 6),
            '1.1.0': DateTime.utc(2026, 9),
          }),
        ),
      );
      final requests = <String>[];
      final client = MockClient((request) async {
        requests.add(request.url.path);
        return http.Response(jsonEncode(_score(160)), 200);
      });

      final [health] = await PackageHealthService(
        client,
        pubCache: cache().path,
      ).read([_package('1.0.0', '1.1.0', '1.1.0')]);

      expect(requests, ['/api/packages/http/score']);
      expect(health.lastRelease, DateTime.utc(2026, 9));
      expect(health.currentRelease, DateTime.utc(2025, 6));
      expect(health.grantedPoints, 160);
    });

    test('offline, leaves the health unknown', () async {
      final client = MockClient(
        (_) async => throw http.ClientException('offline'),
      );

      final [health] = await PackageHealthService(
        client,
        pubCache: cache().path,
      ).read([_package('1.0.0', '1.0.0', '1.0.0')]);

      expect((health.lastRelease, health.grantedPoints), (null, null));
    });
  });

  group('PackageUpdatesNotifier', () {
    late _Maintenance maintenance;
    late ProviderContainer container;

    setUp(() {
      maintenance = _Maintenance(
        PubOutdated([_package('1.0.0', '1.1.0', '1.1.0')]),
      );
      container = testContainer(
        overrides: [
          currentProjectPathProvider.overrideWith((_) => '/demo'),
          projectMaintenanceServiceProvider.overrideWithValue(maintenance),
        ],
      );
    });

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

    test('upgrades a package with the packages its version needs, in one '
        'pub get', () async {
      await container.read(packageUpdatesProvider.future);
      final cascade = PackageCascade(
        moves: [
          PackageMove(
            _package('4.7.1', '4.8.0', '4.8.0', name: 'archive'),
            '4.8.0',
          ),
          PackageMove(
            _package('7.1.0', '7.2.0', '7.2.0', name: 'xml'),
            '7.2.0',
          ),
        ],
      );

      final outcome = await container
          .read(packageUpdatesProvider.notifier)
          .upgradeWith(_package('1.0.0', '1.1.0', '1.1.0'), cascade);

      expect(
        outcome?.message,
        'Upgraded http to 1.1.0 and the 2 packages it needs',
      );
      expect(maintenance.upgraded, ['http', 'archive', 'xml']);
    });

    test('the Packages tab counts what to review, never checking', () async {
      final badge = leftPanelTabs
          .firstWhere((spec) => spec.tab == LeftPanelTab.packages)
          .badge!;

      expect(container.read(badge), 0);
      expect(maintenance.checks, 0);

      await container.read(packageUpdatesProvider.future);
      expect(container.read(badge), 1);
    });

    test('the Packages tab counts a dead package once, to remove', () async {
      final dead = testContainer(
        overrides: [
          currentProjectPathProvider.overrideWith((_) => '/demo'),
          projectMaintenanceServiceProvider.overrideWithValue(maintenance),
          deadPackagesProvider.overrideWith((ref) async => _dead('http')),
        ],
      );
      final badge = leftPanelTabs
          .firstWhere((spec) => spec.tab == LeftPanelTab.packages)
          .badge!;
      dead.listen(badge, (_, _) {});

      await dead.read(packageUpdatesProvider.future);
      await dead.read(deadPackagesProvider.future);

      expect(dead.read(badge), 1);
      expect(dead.read(packageListsProvider)?.dead.single.name, 'http');
      expect(dead.read(packageListsProvider)?.toReview, isEmpty);
    });

    test('the Packages tab rings until the dead packages are found', () async {
      final found = Completer<DeadPackageReport?>();
      final dead = testContainer(
        overrides: [
          currentProjectPathProvider.overrideWith((_) => '/demo'),
          projectMaintenanceServiceProvider.overrideWithValue(maintenance),
          deadPackagesProvider.overrideWith((ref) => found.future),
        ],
      );
      final ring = leftPanelTabs
          .firstWhere((spec) => spec.tab == LeftPanelTab.packages)
          .busy!;
      dead.listen(ring, (_, _) {});

      dead.read(deadPackagesProvider);
      await dead.read(packageUpdatesProvider.future);
      expect(dead.read(ring), isTrue);

      found.complete(_dead('http'));
      await dead.read(deadPackagesProvider.future);
      expect(dead.read(ring), isFalse);
    });

    test('removes a dead package, then checks again', () async {
      await container.read(packageUpdatesProvider.future);

      final outcome = await container
          .read(packageUpdatesProvider.notifier)
          .remove(['http']);
      await container.read(packageUpdatesProvider.future);

      expect(outcome?.message, 'Removed http');
      expect(maintenance.removed, ['http']);
      expect(maintenance.checks, 2);
    });

    test('removes every dead package, found off the UI thread', () async {
      final every = testContainer(
        overrides: [
          currentProjectPathProvider.overrideWith((_) => '/demo'),
          projectMaintenanceServiceProvider.overrideWithValue(maintenance),
          deadPackageAnalyzerProvider.overrideWithValue(
            const _HttpDeadAnalyzer(),
          ),
        ],
      );
      await every.read(packageUpdatesProvider.future);

      final outcome = await every
          .read(packageUpdatesProvider.notifier)
          .remove();

      expect(outcome?.message, 'Removed http');
      expect(maintenance.removed, ['http']);
    });

    test('overrides a package held back, then checks again', () async {
      await container.read(packageUpdatesProvider.future);

      final outcome = await container
          .read(packageUpdatesProvider.notifier)
          .overrideLatest(_package('7.0.1', '7.0.1', '7.2.0', name: 'xml'));
      await container.read(packageUpdatesProvider.future);

      expect(
        outcome?.message,
        'Overrode xml with 7.2.0 in '
        'pubspec_overrides.yaml',
      );
      expect(maintenance.overridden, ['xml 7.2.0']);
      expect(maintenance.checks, 2);
    });

    test('overrides a package with the latest of those it needs', () async {
      await container.read(packageUpdatesProvider.future);
      final cascade = PackageCascade(
        moves: [
          PackageMove(
            _package('6.0.0', '6.0.0', '7.0.0', name: 'petitparser'),
            '7.0.0',
          ),
        ],
      );

      final outcome = await container
          .read(packageUpdatesProvider.notifier)
          .overrideLatest(
            _package('7.0.1', '7.0.1', '7.2.0', name: 'xml'),
            cascade,
          );

      expect(
        outcome?.message,
        'Overrode xml with 7.2.0 and the 1 package it needs in '
        'pubspec_overrides.yaml',
      );
      expect(maintenance.overridden, ['xml 7.2.0', 'petitparser 7.0.0']);
    });

    test('an override pub can\'t resolve says its file is unchanged', () async {
      maintenance.failure = const VersionConflictException(
        'xml 7.2.0 conflicts',
        'xml',
      );

      final outcome = await container
          .read(packageUpdatesProvider.notifier)
          .overrideLatest(_package('7.0.1', '7.0.1', '7.2.0', name: 'xml'));

      expect(outcome?.tone, StatusTone.error);
      expect(outcome?.message, contains('pubspec_overrides.yaml is unchanged'));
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

  testWidgets('the Packages tab sums up, then opens a package on its changes', (
    tester,
  ) async {
    final report = PubOutdated([
      _package('1.0.0', '1.2.0', '2.0.0'),
      _package('3.0.0', '3.0.0', '3.0.0', name: 'path'),
      const PubOutdatedPackage(
        name: 'lints',
        kind: PubOutdatedPackage.devKind,
        current: '5.0.0',
        resolvable: '6.0.0',
        latest: '6.0.0',
      ),
      _package('7.0.1', '7.0.1', '7.2.0', name: 'xml'),
    ]);
    final maintenance = _Maintenance(report);
    final container = await pumpApp(
      tester,
      const PackagesPanel(projectPath: '/demo'),
      overrides: [
        currentProjectPathProvider.overrideWith((_) => '/demo'),
        ...fakeDiskUsageOverrides(),
        projectMaintenanceServiceProvider.overrideWithValue(maintenance),
        // The Flutter SDK pins xml; path is overridden
        packageResolutionProvider.overrideWith(
          (ref) async => const PackageResolution(
            holds: PackageHolds(
              byPackage: {
                'xml': [
                  PackageHold(
                    HoldKind.flutterSdk,
                    holder: 'flutter',
                    accepts: '7.0.1',
                  ),
                ],
              },
              overrides: {'path': '3.0.0'},
            ),
            // http's new version needs a newer meta than pubspec.yaml pins;
            // xml's latest a petitparser not in pub's cache
            upgrades: {
              'http': PackageCascade(
                moves: [
                  PackageMove(
                    PubOutdatedPackage(
                      name: 'meta',
                      kind: PubOutdatedPackage.directKind,
                      current: '1.15.0',
                      resolvable: '1.17.0',
                      latest: '1.17.0',
                    ),
                    '1.17.0',
                  ),
                ],
              ),
            },
            overrides: {
              'xml': PackageCascade(
                moves: [
                  PackageMove(
                    PubOutdatedPackage(
                      name: 'petitparser',
                      kind: 'transitive',
                      current: '6.0.0',
                      resolvable: '6.0.0',
                      latest: '7.0.0',
                    ),
                    '7.0.0',
                  ),
                ],
                isComplete: false,
              ),
            },
          ),
        ),
        packageChangelogProvider.overrideWith(
          (ref, _) async => Changelog.parse(_changelog),
        ),
        packageUsageProvider.overrideWith(
          (ref, name) async => PackageUsage(
            package: name,
            root: '/pub/$name',
            files: const ['/demo/lib/main.dart'],
            names: const [
              PackageNameUse('get', [SourceLocation('/demo/lib/main.dart', 3)]),
            ],
            exportedNames: 3,
            reached: const [
              PackageDeclaration(
                'get',
                SourceLocation('/pub/http/lib/http.dart', 9),
                40,
              ),
            ],
            totalLines: 900,
          ),
        ),
        packageInlineOfferedProvider.overrideWith(
          (ref, name) async => name == 'http',
        ),
        packageHealthProvider.overrideWith(
          (ref) async => PackagesHealth(
            [
              _health(
                report.packages.first,
                lastRelease: DateTime.utc(2023),
                granted: 120,
                flutter: '>=3.22.0',
              ),
              _health(report.packages[1], lastRelease: DateTime.utc(2026, 9)),
            ],
            dartDeclared: '>=3.14.0',
            flutterDeclared: '>=3.50.0',
          ),
        ),
      ],
    );
    await tester.pumpAndSettle();

    // Named once, in the header: the card's lines describe the tab, with
    // no box, title nor headline; Upgrade Packages while a package can be
    expect(find.text('Packages'), findsOneWidget);
    expect(find.text(QualityStrings.upgradePackages), findsOneWidget);
    expect(find.text('0 dependencies, 0 dev'), findsOneWidget);

    // The graph of the packages opens in the center panel
    await tester.tap(
      find.byTooltip(AppStrings.showView(PackageStrings.packageDependencies)),
    );
    expect(container.read(centerViewProvider), CenterView.packageDependencies);
    expect(find.text('2 packages to review'), findsOneWidget);
    expect(find.text('1 newer version held back'), findsOneWidget);
    expect(find.text('1.0.0 → 1.2.0'), findsOneWidget);
    // Each list split by pubspec section
    expect(find.text('Dependencies'), findsOneWidget);
    expect(find.text('Dev Dependencies'), findsOneWidget);
    expect(find.text('5.0.0 → 6.0.0'), findsOneWidget);
    // Not counted to review, but open, telling who holds it back
    expect(find.text('Held Back'), findsOneWidget);
    expect(find.text('xml'), findsOneWidget);
    expect(find.text('held back by Flutter SDK'), findsOneWidget);
    // Accepted once reviewed: no upgrade before the review opens
    expect(find.text('Upgrade'), findsNothing);
    // Each package scored, the weak ones told on the card
    expect(find.text('37%'), findsOneWidget);
    expect(find.textContaining('1 weak package'), findsOneWidget);
    // What the project asks for, apart from what its packages accept
    expect(
      find.text('pubspec.yaml requires Dart 3.14.0+, Flutter 3.50.0+'),
      findsOneWidget,
    );
    expect(
      find.text('Packages accept Dart 3.4.0+, Flutter 3.22.0+ (http)'),
      findsOneWidget,
    );

    await tester.tap(find.text('http'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Adds'), findsOneWidget);
    expect(find.textContaining('drops'), findsOneWidget);
    expect(find.textContaining('First release'), findsNothing);
    expect(find.textContaining('keep http at 1.2.0'), findsOneWidget);
    // What its upgrade raises with it, listed before Upgrade is pressed
    expect(
      find.text('Upgrading to 1.2.0 raises the 1 package it needs with it:'),
      findsOneWidget,
    );
    expect(find.text('meta 1.15.0 → 1.17.0'), findsOneWidget);
    // Its health, before its changes
    // Its health in brief, before its changes: a line per tone
    expect(
      find.text('No release in 3 years · 120/160 pub points'),
      findsOneWidget,
    );
    expect(
      find.text(
        '1.2K likes · 4.1M downloads/month · Dart 3.4.0+ · '
        'Flutter 3.22.0+',
      ),
      findsOneWidget,
    );
    // How much of it the project uses, and Inline, as it is weak and small
    expect(
      find.text(
        'Used in 1 file · 1 of its 3 names · reaching 40 of its 900 lines',
      ),
      findsOneWidget,
    );
    expect(find.text('get'), findsOneWidget);
    // A row's actions are built full and compact, for a narrow panel
    expect(find.text('Upgrade'), findsWidgets);
    expect(find.text('Inline'), findsWidgets);

    // Its review tells who holds it back, and offers to force it
    await tester.ensureVisible(find.text('xml'));
    await tester.tap(find.text('xml'));
    await tester.pumpAndSettle();
    expect(
      find.text('7.2.0 is held back, keeping xml at 7.0.1:'),
      findsOneWidget,
    );
    expect(find.text('flutter (Flutter SDK) needs xml 7.0.1'), findsOneWidget);
    expect(
      find.text('Overriding with 7.2.0 forces the 1 package it needs with it:'),
      findsOneWidget,
    );
    expect(find.text('petitparser 6.0.0 → 7.0.0'), findsOneWidget);
    expect(find.text(PackageStrings.cascadeMayNeedMore), findsOneWidget);
    await tester.ensureVisible(find.text('Override').first);
    await tester.tap(find.text('Override').first);
    await tester.pumpAndSettle();
    expect(maintenance.overridden, ['xml 7.2.0', 'petitparser 7.0.0']);
    await tester.tap(find.text(AppStrings.close).last);
    await tester.pumpAndSettle();

    // Nothing to tell at full score: a check; an override is told
    await tester.ensureVisible(find.text('Up to Date'));
    await tester.tap(find.text('Up to Date'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('path', skipOffstage: false));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsNothing);
    expect(find.text('Overridden'), findsOneWidget);
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text('path'),
          matching: find.byType(TreeBranch),
        ),
        matching: find.byIcon(StatusTone.success.icon),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the Packages tab lists the dead packages first, to remove', (
    tester,
  ) async {
    final maintenance = _Maintenance(
      PubOutdated([
        _package('1.0.0', '1.0.0', '1.0.0'),
        _package('3.0.0', '3.0.0', '3.0.0', name: 'path'),
      ]),
    );
    await pumpApp(
      tester,
      const PackagesPanel(projectPath: '/demo'),
      overrides: [
        currentProjectPathProvider.overrideWith((_) => '/demo'),
        ...fakeDiskUsageOverrides(),
        projectMaintenanceServiceProvider.overrideWithValue(maintenance),
        packageHealthProvider.overrideWith((ref) async => null),
        packageResolutionProvider.overrideWith(
          (ref) async => PackageResolution.none,
        ),
        deadPackagesProvider.overrideWith((ref) async => _dead('path')),
      ],
    );
    await tester.pumpAndSettle();

    expect(find.text('1 dead package: nothing uses it'), findsOneWidget);
    expect(find.text('Dead Packages'), findsOneWidget);
    // Removed once reviewed: no Remove before the review opens
    expect(find.text('Remove'), findsNothing);

    await tester.tap(find.text('path'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No file of the project imports it'), findsOne);

    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.tap(find.byTooltip('Copy Findings'));
    await tester.pumpAndSettle();
    expect(
      copied,
      'Packages of demo\n\n'
      'Dead Packages (1):\n'
      '- path 3.0.0: No file of the project imports it, and no tool runs it',
    );

    await tester.tap(find.text('Remove').first);
    await tester.pumpAndSettle();
    expect(maintenance.removed, ['path']);
  });
}
