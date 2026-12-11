import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/arb_message.dart';
import 'package:fide/models/source_location.dart';

/// A hardcoded string FIDE can rewrite in place, as a localized lookup or
/// a named constant: where it is, its ARB message, and its role.
class HardcodedString {
  /// Creates the string at [site], on 1-based [line] of the file at [path].
  HardcodedString({required String path, required int line, required this.site})
    : location = SourceLocation(path, line),
      message = ArbMessage.fromSite(site);

  /// 1-based line of the string.
  int get line => location.line;

  /// Where the string is: the file, by absolute path, and the line.
  final SourceLocation location;

  /// The string as an ARB message.
  final ArbMessage message;

  /// Absolute path of the file.
  String get path => location.path;

  /// Where fCheck found the string.
  final fcheck.HardcodedStringSite site;

  /// What the string is for, judged by fCheck from how the code uses it.
  fcheck.HardcodedStringRole get role => site.role;

  /// The use that decided [role], such as `photoType → Text(…)`.
  String get evidence => site.roleEvidence;

  /// The same string found again, such as by another fix's plan.
  @override
  bool operator ==(Object other) =>
      other is HardcodedString &&
      other.path == path &&
      other.site.offset == site.offset;

  @override
  int get hashCode => Object.hash(path, site.offset);
}
