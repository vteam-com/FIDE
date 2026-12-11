import 'package:fide/models/hand_written_l10n.dart';
import 'package:fide/services/l10n_caller_rewrite.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const moved = HandWrittenL10n(
    source: '',
    staticNames: ['supported'],
    topLevelNames: ['formatPrice'],
    extensionMembers: ['l10n'],
  );

  String? rewrite(String content) => L10nCallerRewrite.rewrite(
    content,
    stem: 'app_localizations',
    outputClass: 'AppLocalizations',
    moved: moved,
  );

  test('drops the class before a moved static and its unused import', () {
    expect(
      rewrite('''
import 'package:a/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';

final locales = AppLocalizations.supported;
final first = AppLocalizations.supported.first;
'''),
      '''
import 'package:flutter/widgets.dart';

final locales = supported;
final first = supported.first;
''',
    );
  });

  test('keeps the import while the class is still named', () {
    expect(
      rewrite('''
import 'l10n/app_localizations.dart';

String title(AppLocalizations l10n) => AppLocalizations.supported.join();
'''),
      '''
import 'l10n/app_localizations.dart';

String title(AppLocalizations l10n) => supported.join();
''',
    );
  });

  test('a use of a moved extension member or top-level name is a caller', () {
    const source = '''
import 'l10n/app_localizations.dart';

String a(dynamic context) => context.l10n.title;
String b() => formatPrice(1);
''';
    // Neither names the class any more: its import goes
    expect(rewrite(source), isNot(contains('app_localizations.dart')));
  });

  test('a file not importing the library, or using no moved code, is left', () {
    expect(
      rewrite("final supported = 'AppLocalizations.supported';\n"),
      isNull,
    );
    expect(
      rewrite('''
import 'l10n/app_localizations.dart';

// AppLocalizations.supported in a comment is no use
String title(AppLocalizations l10n) => l10n.title;
'''),
      isNull,
    );
  });
}
