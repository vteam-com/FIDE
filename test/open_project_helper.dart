import 'package:fide/models/open_project.dart';
import 'package:fide/models/project_node.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// The project at [path] with only its root folder read.
OpenProject openFolder(String path) => OpenProject(
  path: path,
  root: ProjectNode(
    name: p.basename(path),
    path: path,
    type: ProjectNodeType.directory,
  ),
);

/// Opens the project at [path] in [container], with only its root folder
/// read; closes the open one when [path] is null.
void openProjectAt(ProviderContainer container, String? path) => container
    .read(openProjectProvider.notifier)
    .open(path == null ? null : openFolder(path));
