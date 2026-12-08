import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/changelog.dart';
import 'package:fide/services/tar_archive.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// Reads what a pub.dev package's releases changed: the `CHANGELOG.md` of
/// one of its versions, from the local pub cache when pub downloaded that
/// version, else from its archive on pub.dev, as `pub get` downloads it.
/// Only the package's name and version leave the computer, as they do for
/// pub.
class PackageChangelogService {
  /// Creates the service downloading with [_client], reading the pub cache
  /// at [pubCache] (the user's, as [defaultPubCache] finds it, when null).
  PackageChangelogService(this._client, {String? pubCache})
    : _pubCache = pubCache ?? defaultPubCache(Platform.environment);

  final http.Client _client;

  /// The pub cache folder; null when it can't be found.
  final String? _pubCache;

  /// The changelog's file name, as packages write it.
  static const String changelogFile = 'CHANGELOG.md';

  /// The host of the package archives.
  static const String _pubDev = 'pub.dev';

  /// The pub cache folder of packages hosted on pub.dev.
  static const List<String> _hostedFolder = ['hosted', 'pub.dev'];

  /// JSON key of a version's archive address in pub.dev's API.
  static const String _archiveUrlKey = 'archive_url';

  /// The environment variable naming the pub cache, when moved.
  static const String _pubCacheVariable = 'PUB_CACHE';

  /// The changelog of [package] at [version], whose releases up to
  /// [version] it lists; null when the package has none.
  ///
  /// Throws an [HttpException] when pub.dev can't be reached or answers
  /// with an error, a [FormatException] when it answers something else
  /// than a package.
  Future<Changelog?> read(String package, String version) async {
    final text =
        await _cached(package, version) ?? await _downloaded(package, version);
    return text == null ? null : Changelog.parse(text);
  }

  /// The pub cache folder of the user whose [environment] is given:
  /// `PUB_CACHE` when set, else pub's default for the operating system;
  /// null when the home folder is unknown.
  static String? defaultPubCache(Map<String, String> environment) {
    if (environment[_pubCacheVariable] case final cache?) return cache;
    if (Platform.isWindows) {
      final local = environment['LOCALAPPDATA'];
      return local == null ? null : p.join(local, 'Pub', 'Cache');
    }
    final home = environment['HOME'];
    return home == null ? null : p.join(home, '.pub-cache');
  }

  /// Whether [path], in a package, is its changelog, in any letter case.
  static bool _isChangelog(String path) =>
      path.toLowerCase() == changelogFile.toLowerCase();

  /// The changelog of [package] at [version] in the pub cache; null when
  /// pub never downloaded that version, or it has none.
  Future<String?> _cached(String package, String version) async {
    final cache = _pubCache;
    if (cache == null) return null;
    final folder = Directory(
      p.joinAll([cache, ..._hostedFolder, '$package-$version']),
    );
    if (!await folder.exists()) return null;
    await for (final entry in folder.list()) {
      if (entry is File && _isChangelog(p.basename(entry.path))) {
        return entry.readAsString();
      }
    }
    return null;
  }

  /// The changelog in the archive pub.dev serves for [package] at
  /// [version]; null when the archive has none.
  Future<String?> _downloaded(String package, String version) async {
    final info = await _get(
      Uri.https(_pubDev, '/api/packages/$package/versions/$version'),
    );
    final dynamic json = jsonDecode(info.body);
    final archiveUrl = json is Map<String, dynamic>
        ? json[_archiveUrlKey]
        : null;
    if (archiveUrl is! String) {
      throw FormatException('pub.dev lists no archive of $package $version');
    }
    final archive = await _get(Uri.parse(archiveUrl));
    final bytes = archive.bodyBytes;
    // Unpacking a large package takes a moment: off the UI thread
    return Isolate.run(() {
      final changelog = TarArchive.file(
        Uint8List.fromList(gzip.decode(bytes)),
        _isChangelog,
      );
      return changelog == null
          ? null
          : utf8.decode(changelog, allowMalformed: true);
    });
  }

  /// What pub.dev answers at [url].
  ///
  /// Throws an [HttpException] when it answers with an error.
  Future<http.Response> _get(Uri url) async {
    final response = await _client
        .get(url)
        .timeout(AppDuration.packageDownloadTimeout);
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('$_pubDev answered ${response.statusCode}', uri: url);
    }
    return response;
  }
}
