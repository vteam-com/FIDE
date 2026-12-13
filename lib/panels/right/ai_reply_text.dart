import 'package:fide/models/code_references.dart';
import 'package:fide/providers/code_references_provider.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/widgets/markdown_text.dart';
import 'package:fide/widgets/open_url.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// An AI reply as Markdown, each code span naming a place of the project
/// (a file, a declaration) a link opening it in the editor once the reply
/// is complete.
class AiReplyText extends ConsumerWidget {
  /// Creates the view of [reply], its code spans linked when [linksCode].
  const AiReplyText({super.key, required this.reply, this.linksCode = true});

  /// The reply's Markdown.
  final String reply;

  /// Whether its code spans link to their places; false while it streams
  /// in, as each new piece would look them up again.
  final bool linksCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final references = linksCode
        ? ref.watch(codeReferencesProvider(reply)).value ?? CodeReferences.none
        : CodeReferences.none;
    return MarkdownText(
      data: references.linked(reply),
      color: Theme.of(context).colorScheme.onSurface,
      onTapLink: (href) {
        if (references.placeOf(href) case final place?) {
          openFileAtLine(ref.read, place.path, place.line);
        } else {
          openUrl(context, href);
        }
      },
    );
  }
}
