import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:fide/models/package_health.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/services/pub_dev.dart';
import 'package:http/http.dart' as http;

/// Reads how sound the pub.dev packages of a project are: their release
/// dates and SDK constraints from the version listing pub keeps in its
/// cache, which `flutter pub outdated` refreshes, else from pub.dev, and
/// their pub points, likes and publisher from pub.dev. Only the package's
/// name leaves the computer, as it does for pub.
class PackageHealthService {
  /// Creates the service downloading with [client], reading the pub cache
  /// at [pubCache] (the user's when null).
  PackageHealthService(http.Client client, {String? pubCache})
    : _pubDev = PubDev(client, pubCache: pubCache);

  final PubDev _pubDev;

  /// The health of each of [packages], in their order; what can't be read,
  /// such as offline, left unknown rather than failing.
  Future<List<PackageHealth>> read(
    Iterable<PubOutdatedPackage> packages,
  ) async {
    final checkedAt = DateTime.now();
    final cached = await _decodeAll({
      for (final package in packages)
        if (_pubDev.cachedListing(package.name) case final file?)
          package.name: file.path,
    });
    return Future.wait([
      for (final package in packages)
        (_listing(package.name, cached), _score(package.name)).wait.then(
          (results) => PackageHealth.fromJson(
            package,
            checkedAt: checkedAt,
            listing: results.$1,
            score: results.$2,
          ),
        ),
    ]);
  }

  /// The listing of [package]'s versions, from [cached], the listings
  /// read from the pub cache, else from pub.dev; null when neither has it.
  Future<Map<String, dynamic>?> _listing(
    String package,
    Map<String, Map<String, dynamic>> cached,
  ) async => cached[package] ?? await _api('/api/packages/$package');

  /// The listings of the files of [paths], by package, read and decoded
  /// in one background isolate, as one can weigh half a megabyte; a
  /// listing missing, or one pub was writing, left out, so pub.dev is
  /// asked instead.
  static Future<Map<String, Map<String, dynamic>>> _decodeAll(
    Map<String, String> paths,
  ) async => paths.isEmpty
      ? const {}
      : Isolate.run(
          () => {
            for (final MapEntry(key: package, value: path) in paths.entries)
              package: ?_decoded(path),
          },
        );

  /// The JSON object in the file at [path]; null when it is missing, or
  /// not one, such as while pub writes it.
  static Map<String, dynamic>? _decoded(String path) {
    final file = File(path);
    if (!file.existsSync()) return null;
    try {
      final dynamic json = jsonDecode(file.readAsStringSync());
      return json is Map<String, dynamic> ? json : null;
    } on FormatException {
      return null;
    } on FileSystemException {
      // Removed or replaced by pub since it was found
      return null;
    }
  }

  /// pub.dev's score of [package]; null when it can't be read.
  Future<Map<String, dynamic>?> _score(String package) =>
      _api('/api/packages/$package/score');

  /// What pub.dev's API answers at [path]; null when it can't be reached
  /// or answers no package, the health then left unknown.
  Future<Map<String, dynamic>?> _api(String path) async {
    try {
      return await _pubDev.api(path);
    } on IOException {
      return null;
    } on FormatException {
      return null;
    } on TimeoutException {
      return null;
    } on http.ClientException {
      return null;
    }
  }
}
