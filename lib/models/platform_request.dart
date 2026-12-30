import 'package:fide/models/flutter_platform.dart';

/// A platform the user asked to add or remove in so many words, such as
/// "Add web support to this app", which code does without asking the model
/// (`PromptIntent.plainPlatformRequest`).
class PlatformRequest {
  /// Creates the request to add [platform] to the app when [adds], else to
  /// remove it.
  const PlatformRequest(this.platform, {required this.adds});

  /// The platform added or removed.
  final FlutterPlatform platform;

  /// Whether [platform] is added, not removed.
  final bool adds;

  @override
  bool operator ==(Object other) =>
      other is PlatformRequest &&
      other.platform == platform &&
      other.adds == adds;

  @override
  int get hashCode => Object.hash(platform, adds);

  @override
  String toString() => '${adds ? 'add' : 'remove'} ${platform.name}';
}
