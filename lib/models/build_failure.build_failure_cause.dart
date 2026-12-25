part of 'build_failure.dart';

/// A cause of a failed build that no code change fixes and code knows,
/// read from the build's error lines ([BuildFailure.cause]), with the fix
/// code runs for it on a platform ([fixesOn]), offered in place of the
/// AI's Fix Build. Declared in the order they are looked for: the first
/// one found is the cause, as one can hide another.
enum BuildFailureCause {
  /// Xcode has no Apple account signed in, so automatic signing can't
  /// make or renew a provisioning profile; the fix opens the platform's
  /// project in Xcode, where the user adds the account.
  xcodeAccountMissing(
    RunStrings.openInXcode,
    RunStrings.xcodeAccountMissingReason,
    _isAccountMissing,
  ),

  /// The provisioning profile Xcode's automatic signing made doesn't hold
  /// the certificate or the capabilities the app signs with, as after the
  /// signing certificate was renewed; Flutter's macOS build never lets
  /// Xcode renew it (iOS builds do, `-allowProvisioningUpdates`), so the
  /// fix builds the app once with xcodebuild allowing it.
  signingProfileOutdated(
    RunStrings.updateSigning,
    RunStrings.signingProfileOutdatedReason,
    _isProfileOutdated,
  ),

  /// The copy of the CocoaPods specs on the computer is too old to hold
  /// the versions a plugin needs; the fix installs the pods updating it
  /// first (`pod install --repo-update`).
  podSpecsOutdated(
    RunStrings.updatePods,
    RunStrings.podSpecsOutdatedReason,
    _isPodSpecsOutdated,
  );

  const BuildFailureCause(this.fixLabel, this.reason, this._isIn);

  /// The label of the button running the fix.
  final String fixLabel;

  /// What failed and why no code change fixes it, in a sentence.
  final String reason;

  /// Whether an error line tells this cause.
  final bool Function(String line) _isIn;

  /// The first cause, in declaration order, an error line of [lines]
  /// tells; null when none does.
  static BuildFailureCause? of(List<String> lines) {
    for (final cause in values) {
      if (lines.any(cause._isIn)) return cause;
    }
    return null;
  }

  /// The outcome of its fix once it succeeded: what to do next.
  String get succeeded => switch (this) {
    xcodeAccountMissing => RunStrings.openedInXcode,
    signingProfileOutdated ||
    podSpecsOutdated => RunStrings.buildFixSucceeded(fixLabel),
  };

  /// Whether code fixes this cause on [platform]: those of Xcode on iOS
  /// and macOS, the outdated profile on macOS alone, as iOS builds
  /// already let Xcode renew it.
  bool fixesOn(FlutterPlatform platform) => switch (this) {
    xcodeAccountMissing || podSpecsOutdated =>
      platform == FlutterPlatform.ios || platform == FlutterPlatform.macos,
    signingProfileOutdated => platform == FlutterPlatform.macos,
  };

  /// Whether [line] says Xcode has no account to sign with: `No Accounts:
  /// Add a new account in Accounts settings.`, `No Account for Team "…"`.
  static bool _isAccountMissing(String line) =>
      line.contains('No Accounts:') || line.contains('No Account for Team');

  /// Whether [line] says the provisioning profile doesn't fit the signing:
  /// `Provisioning profile "…" doesn't include signing certificate "…"`,
  /// `… doesn't support the Sign In with Apple capability`, `No profiles
  /// for 'com.example.app' were found`.
  static bool _isProfileOutdated(String line) =>
      line.contains("No profiles for '") ||
      (line.contains('rovisioning profile') &&
          (line.contains("doesn't include") ||
              line.contains("doesn't support") ||
              line.contains('has expired')));

  /// Whether [line] says the CocoaPods specs are too old: `CocoaPods's
  /// specs repository is too out-of-date to satisfy dependencies.`
  static bool _isPodSpecsOutdated(String line) =>
      line.contains('specs repository is too out-of-date');
}
