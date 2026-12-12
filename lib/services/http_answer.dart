import 'dart:io';

import 'package:http/http.dart' as http;

/// Tells a server's answer that is no success from one that is.
extension HttpAnswer on http.BaseResponse {
  /// Throws an [HttpException] naming [url]'s host and the status, with
  /// its reason when given, when this answer to [url] is no success.
  void checkSucceeded(Uri url) {
    if (statusCode == HttpStatus.ok) return;
    throw HttpException(
      '${url.host} answered $statusCode ${reasonPhrase ?? ''}'.trim(),
      uri: url,
    );
  }
}
