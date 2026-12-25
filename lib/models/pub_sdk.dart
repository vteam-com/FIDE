import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/pubspec.dart';

/// An SDK a pubspec's `environment:` constrains, Dart first: its key
/// there, its key in pubspec.lock's `sdks`, and its name.
enum PubSdk {
  /// The Dart SDK.
  dart(Pubspec.sdkKey, 'dart', AppStrings.dart),

  /// The Flutter SDK.
  flutter(Pubspec.flutterKey, 'flutter', PackageStrings.flutter);

  const PubSdk(this.key, this.lockKey, this.label);

  /// Its key in a pubspec's `environment:`.
  final String key;

  /// Its key in pubspec.lock's `sdks`.
  final String lockKey;

  /// Its name, as the UI shows it.
  final String label;
}
