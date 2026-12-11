import 'package:fide/models/open_project.dart';

/// Defines the mutable project state surface used by `ProjectService`.
abstract class ProjectStateSink {
  /// Sets the open project, its path and tree at once; null closes it.
  void setOpenProject(OpenProject? project);

  /// Signals that the current project tree was updated in place.
  void bumpProjectTreeRevision();

  /// Clears the currently selected file.
  void clearSelectedFile();
}
