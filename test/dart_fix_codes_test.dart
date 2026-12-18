import 'package:fide/models/dart_fix_codes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DartFixCodes', () {
    test('needs a dry run only for codes none has looked at', () {
      const nothing = DartFixCodes();
      final known = nothing.afterDryRun(
        {'extraneous_modifier', 'undefined_operator'},
        {'extraneous_modifier'},
      );

      expect(nothing.uncheckedAmong({'unused_import'}), {'unused_import'});
      expect(known.uncheckedAmong({'undefined_operator'}), isEmpty);
      expect(known.uncheckedAmong({'dead_code'}), {'dead_code'});
      expect(
        known.fixableAmong({'extraneous_modifier', 'undefined_operator'}),
        {'extraneous_modifier'},
      );
    });
  });
}
