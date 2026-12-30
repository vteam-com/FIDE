import 'package:fide/models/flutter_metadata.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:flutter_test/flutter_test.dart';

/// A `.metadata` of [type] listing [platforms] created at [revision], the
/// iOS project among the files left alone when it is one of them.
String _metadata(
  List<String> platforms, {
  String type = 'app',
  String revision = 'aaa',
}) =>
    '''
# This file tracks properties of this Flutter project.
version:
  revision: "$revision"

project_type: $type

# Tracks metadata for the flutter migrate command
migration:
  platforms:
${[for (final platform in platforms) '    - platform: $platform\n      create_revision: $revision\n      base_revision: $revision\n'].join()}
  # User provided section
  unmanaged_files:
    - 'lib/main.dart'
${platforms.contains('ios') ? "    - 'ios/Runner.xcodeproj/project.pbxproj'\n" : ''}''';

void main() {
  test('a platform added is listed as its own project lists it, the rest '
      'and the comments kept', () {
    final yaml = FlutterMetadata.withPlatform(
      _metadata(['root', 'macos']),
      FlutterPlatform.ios,
      created: _metadata(['root', 'ios'], revision: 'bbb'),
    );

    expect(yaml, contains('# User provided section'));
    expect(yaml, contains('# Tracks metadata for the flutter migrate command'));
    expect('create_revision: aaa'.allMatches(yaml), hasLength(2));
    expect('create_revision: bbb'.allMatches(yaml), hasLength(1));
    expect(yaml, contains('ios/Runner.xcodeproj/project.pbxproj'));
    expect('lib/main.dart'.allMatches(yaml), hasLength(1));
  });

  test('a platform removed goes with its files, and only it', () {
    final yaml = FlutterMetadata.withoutPlatform(
      _metadata(['root', 'ios', 'macos']),
      FlutterPlatform.ios,
    );

    expect(yaml, isNot(contains('ios')));
    expect(yaml, contains('platform: root'));
    expect(yaml, contains('platform: macos'));
    expect(yaml, contains("- 'lib/main.dart'"));
  });

  test('removing the last platform keeps the comments after it, and adding '
      'it again gives the file back', () {
    final both = _metadata(['root', 'ios']);

    final without = FlutterMetadata.withoutPlatform(both, FlutterPlatform.ios);
    expect(without, contains('# User provided section'));

    expect(
      FlutterMetadata.withPlatform(without, FlutterPlatform.ios, created: both),
      both,
    );
  });

  test('a platform listed already is listed once', () {
    final both = _metadata(['root', 'ios']);

    final yaml = FlutterMetadata.withPlatform(
      both,
      FlutterPlatform.ios,
      created: both,
    );

    expect('platform: ios'.allMatches(yaml), hasLength(1));
  });

  test('a file listing no platforms stays as it is', () {
    const old = 'version:\n  revision: aaa\n';

    expect(
      FlutterMetadata.withPlatform(
        old,
        FlutterPlatform.web,
        created: _metadata(['web']),
      ),
      old,
    );
    expect(FlutterMetadata.withoutPlatform(old, FlutterPlatform.web), old);
  });

  test('a plugin, a package or a module is no app', () {
    expect(FlutterMetadata.isNoApp(_metadata([], type: 'plugin')), isTrue);
    expect(FlutterMetadata.isNoApp(_metadata([], type: 'module')), isTrue);
    expect(FlutterMetadata.isNoApp(_metadata([])), isFalse);
    expect(FlutterMetadata.isNoApp('version: 1\n'), isFalse);
  });
}
