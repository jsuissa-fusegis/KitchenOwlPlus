import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/ingredient_amount.dart';

void main() {
  test('a unit is added to the number, or to 1', () {
    expect(withUnit('', 'cup'), '1 cup');
    expect(withUnit('2', 'teaspoon'), '2 teaspoons');
    expect(withUnit('1/2', 'cup'), '1/2 cup');
    expect(withUnit('1 ½ ', 'cup'), '1 ½ cups');
  });

  test('a unit that is already there is replaced, a note after it kept', () {
    expect(withUnit('2 cups', 'oz'), '2 oz');
    expect(withUnit('2 tbsp, heaped', 'teaspoon'), '2 teaspoons, heaped');
    expect(withUnit('200g', 'cup'), '200 cups');
    expect(withUnit('cup', 'oz'), '1 oz');
  });

  test('number buttons keep the unit and add to the whole number', () {
    expect(numberSuggestions('1 cup').first, ('+1', '2 cups'));
    expect(numberSuggestions('1/2 cup').first, ('+1', '1 1/2 cups'));
    expect(numberSuggestions('1 ½ cups').first, ('+1', '2 ½ cups'));
    expect(numberSuggestions('3/2 cups'), isEmpty);
    expect(numberSuggestions('1.5 cups'), isEmpty);
    expect(numberSuggestions(''), isNotEmpty);
  });

  test('a fraction is added to a whole number, or replaces a fraction', () {
    String? half(String amount) => Map.fromEntries(
      fractionSuggestions(amount).map((e) => MapEntry(e.$1, e.$2)),
    )['1/2'];
    expect(half(''), '1/2');
    expect(half('cup'), '1/2 cup');
    expect(half('1 cup'), '1 1/2 cups');
    expect(half('12'), '12 1/2');
    expect(half('1/4 cup'), '1/2 cup');
    expect(half('1 1/4 cups'), '1 1/2 cups');
    expect(half('1½ cups'), '1 1/2 cups');
    expect(half('3/2 tablespoons'), '1 1/2 tablespoons');
    expect(half('2 cups, heaped'), '2 1/2 cups, heaped');
    for (final no in ['200g', '5 ml', '1.5 cups', '1-2 cups']) {
      expect(half(no), isNull, reason: no);
    }
  });
}
