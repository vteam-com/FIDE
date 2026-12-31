import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/percent_of.dart';

/// A file of a [CoverageArea]: its coverage now, and the gaps closed
/// while the user works on it, still listed so it shows what is done.
typedef CoverageOutlineFile = ({FileCoverage file, List<CoverageGap> closed});

/// A folder of `lib` in the Coverage view: the files directly in it
/// left to cover, and how covered the whole folder is.
class CoverageArea {
  /// Creates the area of [folder], holding [files], its share of lines run
  /// being that of all its files [measured].
  CoverageArea({
    required this.folder,
    required this.files,
    required List<FileCoverage> measured,
  }) : percent = percentOf(
         measured.fold(0, (sum, file) => sum + file.linesHit),
         measured.fold(0, (sum, file) => sum + file.linesFound),
       );

  /// The files left to cover, or completed since, in order.
  final List<CoverageOutlineFile> files;

  /// The folder, relative to the project, such as `lib/audio`.
  final String folder;

  /// The share of the lines the tests ran in the folder's files, those
  /// complete included, in percent.
  final int percent;

  /// The lines never run, or starting a branch never entered.
  int get linesLeft =>
      files.fold(0, (sum, row) => sum + row.file.uncoveredLines.length);
}
