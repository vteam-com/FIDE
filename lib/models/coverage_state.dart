/// How a file's coverage in the last report reads today.
enum CoverageState {
  /// The report measured the file as it is now.
  measured,

  /// The file changed after the report measured it: its counts are the
  /// old code's and its lines may have moved.
  stale,

  /// The report doesn't hold the file: no test run loaded it.
  notMeasured,
}
