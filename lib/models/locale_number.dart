import 'dart:async';

import 'package:intl/intl.dart';

/// The locale numbers are shown in: its grouping and decimal separators
/// (1,234,567.5 in the US, 1.234.567,5 in Germany), with at most two
/// decimals.
class NumberLocale {
  /// Locale used when intl lacks the requested one, and until `main`
  /// sets the host's.
  static const String _fallbackLocale = 'en';

  /// Most decimals shown, like fCheck's CLI (`-9.01%`).
  static const int _maxFractionDigits = 2;

  /// English separators.
  static final NumberLocale fallback = NumberLocale(_fallbackLocale);

  final NumberFormat _format;

  final NumberFormat _compact;

  /// Formats with the separators of [localeName], such as the host's
  /// `en_US`; the default locale when intl lacks it.
  factory NumberLocale(String localeName) {
    final locale =
        Intl.verifiedLocale(
          localeName,
          NumberFormat.localeExists,
          onFailure: (_) => Intl.defaultLocale ?? _fallbackLocale,
        ) ??
        _fallbackLocale;
    return NumberLocale._(
      NumberFormat.decimalPattern(locale)
        ..maximumFractionDigits = _maxFractionDigits,
      NumberFormat.compact(locale: locale),
    );
  }

  NumberLocale._(this._format, this._compact);

  /// [value] with this locale's separators.
  String format(num value) => _format.format(value);

  /// [value] in short, as this locale abbreviates large numbers, such as
  /// `4.1M` in English.
  String formatCompact(num value) => _compact.format(value);
}

/// Formats numbers with the [NumberLocale] of the user's system, which
/// `main` sets once with [useHostLocale]; a test formats in another one
/// within [runWithLocale], changing nothing global.
extension LocaleNumber on num {
  /// The zone value naming the locale of [runWithLocale].
  static final Object _zoneKey = Object();

  /// The host's locale, set once by `main`; null until then.
  static NumberLocale? _host;

  /// The locale numbers are shown in: the one [runWithLocale] runs with,
  /// else the host's, else [NumberLocale.fallback].
  static NumberLocale get locale =>
      Zone.current[_zoneKey] as NumberLocale? ?? _host ?? NumberLocale.fallback;

  /// Shows numbers in [hostLocale], the host's, from now on; called once,
  /// by `main`. Throws a [StateError] when it was set already.
  static void useHostLocale(NumberLocale hostLocale) {
    if (_host != null) throw StateError('The host locale is set already');
    _host = hostLocale;
  }

  /// Runs [body] showing numbers in [numberLocale], for tests.
  static R runWithLocale<R>(NumberLocale numberLocale, R Function() body) =>
      runZoned(body, zoneValues: {_zoneKey: numberLocale});

  /// This number with the user's locale separators.
  String get localized => locale.format(this);

  /// This number in short, such as `4.1M`, in the user's locale.
  String get compact => locale.formatCompact(this);

  /// This number, a percent, rounded to a whole and [localized], then
  /// `%`: `42%`; a share of one is multiplied by `AppMetric.percent`
  /// first.
  String get percent => '${round().localized}%';

  /// This number [localized], then [noun], plural unless the number is
  /// one: `1 issue`, `1,204 issues`; the plural is [noun] with an `s`
  /// unless [plural] spells it (`classes`).
  String count(String noun, {String? plural}) =>
      '$localized ${choose(noun, plural ?? '${noun}s')}';

  /// [one] when this number is one, else [other]: the word agreeing with
  /// it, such as `is` or `are`.
  String choose(String one, String other) => this == 1 ? one : other;
}
