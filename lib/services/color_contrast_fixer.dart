import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/color_contrast_report.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/source_writer.dart';

/// Writes the fixes the color contrast analyzer found for the colors below
/// WCAG 2 level AA ([ColorContrastCheck.fix]), each file once, checked to
/// compile.
class ColorContrastFixer {
  /// Creates the fixer writing through [_writer].
  const ColorContrastFixer(this._writer);

  final SourceWriter _writer;

  /// Applies the fixes of [findings]; returns the absolute paths of the
  /// files changed. Throws, saying what breaks, when a file would no
  /// longer compile, writing none.
  Future<List<String>> apply(Iterable<ColorContrastCheck> findings) async {
    final edits = <String, List<TextEdit>>{};
    for (final finding in findings) {
      (edits[finding.path] ??= []).addAll(finding.fix);
    }
    final contents = {
      for (final MapEntry(key: path, value: fixes) in edits.entries)
        path: TextEdit.applyAll(
          await const FileContentReader().readToEdit(path),
          fixes,
        ),
    };
    final checked = await _writer.checked(
      contents,
      QualityStrings.fixingColorContrast,
    );
    await _writer.write(checked);
    return checked.keys.toList();
  }
}
