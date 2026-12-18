/// What `dart fix` was found to fix among the diagnostic codes of a
/// project: a code once checked by a dry run needs no other, as whether
/// `dart fix` has a fix depends on the code.
class DartFixCodes {
  /// Creates what is known of the [checked] codes, [fixable] those
  /// `dart fix` fixes.
  const DartFixCodes({this.checked = const {}, this.fixable = const {}});

  /// The codes a dry run has looked at.
  final Set<String> checked;

  /// The codes a dry run proposed fixes for.
  final Set<String> fixable;

  /// Which of [codes] no dry run has looked at yet.
  Set<String> uncheckedAmong(Set<String> codes) => codes.difference(checked);

  /// Which of [codes] `dart fix` fixes.
  Set<String> fixableAmong(Set<String> codes) => codes.intersection(fixable);

  /// What is known once a dry run over the diagnostics of [codes]
  /// proposed fixes for [proposed]: every one of [codes] it did not
  /// propose a fix for has none.
  DartFixCodes afterDryRun(Set<String> codes, Set<String> proposed) =>
      DartFixCodes(
        checked: {...checked, ...codes, ...proposed},
        fixable: {...fixable, ...proposed},
      );
}
