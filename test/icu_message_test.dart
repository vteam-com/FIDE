import 'package:fide/models/icu_message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a plain message is one text, rebuilt as given', () {
    final message = IcuMessage.parse('Delete {name}? ');
    expect(_described(message), [': Delete {name}?']);
    expect(message.withTexts(['Supprimer {name} ?']), 'Supprimer {name} ? ');
  });

  test('a plural sends only its case texts, keeping its structure', () {
    const source =
        '{count, plural, =1{1 artwork at this spot} '
        'other{{count} artworks at this spot}}';
    final message = IcuMessage.parse(source);
    expect(_described(message), [
      '=1: 1 artwork at this spot',
      'other: {count} artworks at this spot',
    ]);
    expect(
      message.withTexts([
        '1 obra de arte neste local',
        '{count} obras de arte neste local',
      ]),
      '{count, plural, =1{1 obra de arte neste local} '
      'other{{count} obras de arte neste local}}',
    );
    expect(
      message.withTexts([for (final text in message.texts) text.text]),
      source,
    );
  });

  test('reads text around a choice and nested choices', () {
    const source =
        'Found {count, plural, =0{none} other{{gender, select, '
        'female{# of hers} other{# of theirs}}}} today';
    final message = IcuMessage.parse(source);
    expect(_described(message), [
      ': Found',
      '=0: none',
      'other.female: # of hers',
      'other.other: # of theirs',
      ': today',
    ]);
    expect(
      message.withTexts([for (final text in message.texts) text.text]),
      source,
    );
  });

  test('a message it cannot read is one text', () {
    const source = '{count, plural, =1{one}';
    expect(_described(IcuMessage.parse(source)), [': {count, plural, =1{one}']);
  });
}

/// Each text of [message] as `cases: text`, as records holding a list
/// compare it by identity.
List<String> _described(IcuMessage message) => [
  for (final text in message.texts) '${text.cases.join('.')}: ${text.text}',
];
