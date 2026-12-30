import 'package:fide/models/name_spelling.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a slip is a letter missing, added, changed or swapped, or a case', () {
    for (final (written, name) in [
      ('pirce', 'price'),
      ('prce', 'price'),
      ('pricee', 'price'),
      ('prise', 'price'),
      ('Price', 'price'),
      // Two of them in a long name
      ('descirptoin', 'description'),
    ]) {
      expect(
        NameSpelling.isSlipOf(written, name),
        isTrue,
        reason: '$written is $name',
      );
    }
  });

  test('another name is no slip, nor a short one, nor the name itself', () {
    for (final (written, name) in [
      ('price', 'price'),
      ('total', 'title'),
      // A missing import's prefix, a letter away from any variable
      ('p', 't'),
      ('sum', 'num'),
      ('prcie2', 'price'),
      ('descirptoins', 'description'),
    ]) {
      expect(
        NameSpelling.isSlipOf(written, name),
        isFalse,
        reason: '$written is not $name',
      );
    }
  });
}
