import 'package:fide/models/generated_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tells the files a tool writes', () {
    for (final path in [
      'coverage/lcov.info',
      'coverage/cc.txt',
      'pubspec.lock',
      'ios/Podfile.lock',
      'lib/models/user.g.dart',
      'lib/l10n/app_localizations_en.dart',
      'lib/generated/intl/messages_all.dart',
      'fcheck_files.svg',
      'fcheck.mmd',
    ]) {
      expect(GeneratedFiles.isWrittenByTool(path), isTrue, reason: path);
    }
  });

  test('tells the files written by hand', () {
    for (final path in [
      'lib/coverage/report.dart',
      'pubspec.yaml',
      'test/widgets/cashflow_test.dart',
      'assets/logo.svg',
    ]) {
      expect(GeneratedFiles.isWrittenByTool(path), isFalse, reason: path);
    }
  });
}
