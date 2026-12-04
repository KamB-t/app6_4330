import 'package:flutter_test/flutter_test.dart';
import 'package:project6/services/instruction_format.dart';

void main() {
  test('Paragraphs become numbered steps', () {
    final out = formatInstructions(
        'Preheat the oven to 180C.\r\n\r\nMix the flour and eggs.\r\n'
        'Bake for 20 minutes.\r\nLet it cool before serving.');

    expect(out,
        '1. Preheat the oven to 180C.\n\n2. Mix the flour and eggs.\n\n'
        '3. Bake for 20 minutes.\n\n4. Let it cool before serving.');
  });

  test('"STEP 1" headings and old numbers are removed', () {
    final out = formatInstructions(
        'STEP 1\r\nBoil the pasta.\r\nSTEP 2\r\nDrain it well.');

    expect(out, '1. Boil the pasta.\n\n2. Drain it well.');
    expect(formatInstructions('1. Mix it.\n2) Bake it for twenty minutes.'),
        '1. Mix it.\n\n2. Bake it for twenty minutes.');
  });

  test('One long paragraph is split into sentence steps', () {
    final out = formatInstructions(
        'Heat the oil in a pan. Add the onion and cook for 5 minutes. '
        'Stir in the garlic. Serve.');

    expect(out,
        '1. Heat the oil in a pan.\n\n2. Add the onion and cook for 5 minutes.'
        '\n\n3. Stir in the garlic. Serve.');
  });

  test('Decimals are not split into sentences', () {
    final out = formatInstructions(
        'Add 1.5 cups of water and stir well until smooth. Cook.');

    expect(out, 'Add 1.5 cups of water and stir well until smooth. Cook.');
  });

  test('One step stays plain, empty stays empty', () {
    expect(formatInstructions('Cook it.'), 'Cook it.');
    expect(formatInstructions('  \r\n '), '');
  });

  test('Formatting already formatted text changes nothing', () {
    final once = formatInstructions(
        'STEP 1\nChop the onions finely.\nSTEP 2\nFry them in butter slowly.');

    expect(formatInstructions(once), once);
  });
}
