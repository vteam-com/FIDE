import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/json_map.dart';
import 'package:fide/services/http_answer.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// What pub knows of the packages hosted on pub.dev: its local cache,
/// where pub downloads them and keeps their version listings, and
/// pub.dev's API. Only package names and versions leave the computer, as
/// they do for pub.
class PubDev {
  /// Creates access to pub.dev through [_client], reading the pub cache
  /// at [pubCache] (the user's, as [defaultPubCache] finds it, when null).
  PubDev(this._client, {String? pubCache})
    : _pubCache = pubCache ?? defaultPubCache(Platform.environment);

  final http.Client _client;

  /// The pub cache folder; null when it can't be found.
  final String? _pubCache;

  /// The host of the packages, their archives and the API.
  static const String host = 'pub.dev';

  /// The pub cache folder of packages hosted on pub.dev.
  static const List<String> _hostedFolder = ['hosted', host];

  /// The folder, within [_hostedFolder], where pub keeps each package's
  /// version listing as pub.dev's API served it.
  static const String _listingFolder = '.cache';

  /// The suffix of a version listing's file name, after the package's.
  static const String _listingSuffix = '-versions.json';

  /// The environment variable naming the pub cache, when moved.
  static const String _pubCacheVariable = 'PUB_CACHE';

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

  /// The folder pub unpacks [package] at [version] in; null when the pub
  /// cache can't be found. It may not exist.
  Directory? cachedPackage(String package, String version) =>
      _cached('$package-$version');

  /// The pub cache folder this reads; null when it can't be found.
  String? get pubCache => _pubCache;

  /// The file of the listing of [package]'s versions pub keeps in the pub
  /// cache at [pubCache], as pub.dev's API serves it at
  /// `/api/packages/<package>`; null when [pubCache] is. It may not
  /// exist.
  static File? listingIn(String? pubCache, String package) {
    final path = _cachedIn(
      pubCache,
      p.join(_listingFolder, '$package$_listingSuffix'),
    );
    return path == null ? null : File(path.path);
  }

  /// The listing of [package]'s versions pub keeps in the pub cache at
  /// [pubCache] ([listingIn]), decoded; null when it is missing or not
  /// JSON, such as while pub writes it. Synchronous, for an isolate.
  static Map<String, dynamic>? readListingIn(
    String? pubCache,
    String package,
  ) => switch (listingIn(pubCache, package)) {
    final file? => switch (ProjectConfigReader.readOrNullSync(file.path)) {
      final text? => jsonMapOf(text),
      null => null,
    },
    null => null,
  };

  /// [relative], within the pub cache's folder of pub.dev packages; null
  /// when the pub cache can't be found.
  Directory? _cached(String relative) => _cachedIn(_pubCache, relative);

  /// [relative], within the folder of pub.dev packages of the pub cache at
  /// [pubCache]; null when [pubCache] is.
  static Directory? _cachedIn(String? pubCache, String relative) =>
      pubCache == null
      ? null
      : Directory(p.joinAll([pubCache, ..._hostedFolder, relative]));

  /// The path of [package]'s version listing in pub.dev's API:
  /// `/api/packages/<package>`.
  static String listingPath(String package) => '/api/packages/$package';

  /// The path of [package]'s score in pub.dev's API.
  static String scorePath(String package) => '${listingPath(package)}/score';

  /// The path of [package]'s release of [version] in pub.dev's API.
  static String versionPath(String package, String version) =>
      '${listingPath(package)}/versions/$version';

  /// The JSON object pub.dev's API answers at [path], such as
  /// [scorePath]'s.
  ///
  /// Throws an [HttpException] when pub.dev can't be reached or answers
  /// with an error, a [FormatException] when it answers no JSON object.
  Future<Map<String, dynamic>> api(String path) async {
    final response = await get(Uri.https(host, path));
    return jsonObjectOf(response.body);
  }

  /// What pub.dev answers at [url].
  ///
  /// Throws an [HttpException] when it answers with an error.
  Future<http.Response> get(Uri url) async {
    final response = await _client
        .get(url)
        .timeout(AppDuration.packageDownloadTimeout);
    response.checkSucceeded(url);
    return response;
  }
}
