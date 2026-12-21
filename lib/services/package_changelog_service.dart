import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/changelog.dart';
import 'package:fide/services/pub_dev.dart';
import 'package:fide/services/tar_archive.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// Reads what a pub.dev package's releases changed: the `CHANGELOG.md` of
/// one of its versions, from the local pub cache when pub downloaded that
/// version, else from its archive on pub.dev, as `pub get` downloads it.
/// Only the package's name and version leave the computer, as they do for
/// pub.
class PackageChangelogService {
  /// Creates the service downloading with [client], reading the pub cache
  /// at [pubCache] (the user's when null).
  PackageChangelogService(http.Client client, {String? pubCache})
    : _pubDev = PubDev(client, pubCache: pubCache);

  final PubDev _pubDev;

  /// The changelog's file name, as packages write it.
  static const String changelogFile = 'CHANGELOG.md';

  /// JSON key of a version's archive address in pub.dev's API.
  static const String _archiveUrlKey = 'archive_url';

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

  /// Whether [path], in a package, is its changelog, in any letter case.
  static bool _isChangelog(String path) =>
      path.toLowerCase() == changelogFile.toLowerCase();

  /// The changelog of [package] at [version] in the pub cache; null when
  /// pub never downloaded that version, or it has none.
  Future<String?> _cached(String package, String version) async {
    final folder = _pubDev.cachedPackage(package, version);
    if (folder == null || !await folder.exists()) return null;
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
    final info = await _pubDev.api('/api/packages/$package/versions/$version');
    final archiveUrl = info[_archiveUrlKey];
    if (archiveUrl is! String) {
      throw FormatException(
        PackageStrings.pubDevListsNoArchiveOf(package, version),
      );
    }
    final archive = await _pubDev.get(Uri.parse(archiveUrl));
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
}
