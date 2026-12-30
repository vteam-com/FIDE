import 'package:fide/providers/project_settable.dart';
import 'package:fide/providers/settable.dart';

/// The file selected in the Architecture view, which the Info tab
/// describes; null for none. Forgotten when the project changes.
final architectureSelectionProvider = projectSettable<String?>(null);

/// A file the Architecture view is asked to glide to, opening the folders
/// holding it; it clears it once shown.
final architectureRevealProvider = settableProvider<String?>(
  (_ /*ref*/) => null,
);
