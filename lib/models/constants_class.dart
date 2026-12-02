import 'package:fide/constants/data_keys.dart';

/// A class of the project holding hardcoded strings named once as
/// `static const String` fields, as Make String Constants and Share
/// Strings write it.
enum ConstantsClass {
  /// Strings the code compares or looks up, never translated.
  dataKeys(
    'DataKeys',
    'constants/data_keys.dart',
    'Identifiers the app uses as data, such as Firestore collection and\n'
        '/// field names: named once here and never translated.',
    'data id',
  ),

  /// Text users read, in a project that doesn't localize: named once
  /// here, it is also where localizing would start.
  appStrings(
    'AppStrings',
    'constants/app_strings.dart',
    'Text the app shows, written once here: the app is not localized,\n'
        '/// so its text is named in one place instead.',
    DataKeys.text,
  );

  const ConstantsClass(this.name, this.fileInLib, this.doc, this.fieldNoun);

  /// The class's documentation, after its first `///`.
  final String doc;

  /// What each field holds, in its documentation, such as `data id`.
  final String fieldNoun;

  /// The file declaring the class, relative to `lib`.
  final String fileInLib;

  /// The class's name.
  final String name;
}
