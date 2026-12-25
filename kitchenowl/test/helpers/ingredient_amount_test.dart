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

  test('number buttons keep the unit and leave fractions alone', () {
    expect(numberSuggestions('1 cup').first, ('+1', '2 cups'));
    expect(numberSuggestions('1/2 cup'), isEmpty);
    expect(numberSuggestions('½ cup'), isEmpty);
    expect(numberSuggestions(''), isNotEmpty);
  });
}
