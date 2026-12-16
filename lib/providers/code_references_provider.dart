import 'package:fide/models/code_references.dart';
import 'package:fide/providers/keep_while_open.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/code_reference_resolver.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the places of the open project that an AI reply, by its
/// text, names in its code spans, which the AI panel makes links opening
/// them; none while no project is open.
///
/// Kept while the project is open, so a reply scrolled out of view and
/// back, or shown again on another tab, is never resolved twice; resolved
/// again once a save may have moved what it names.
final codeReferencesProvider = FutureProvider.autoDispose
    .family<CodeReferences, String>((ref, reply) async {
      final root = ref.watch(openProjectPath);
      if (root == null) return CodeReferences.none;
      ref.watch(savedFilesRevisionProvider);
      keepWhileOpen(ref, root);
      return CodeReferenceResolver(ref.watch(projectFileStoreProvider(root)))
          .resolve(reply);
    });
