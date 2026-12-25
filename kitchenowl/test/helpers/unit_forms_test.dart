import 'package:flutter_test/flutter_test.dart';
import 'package:fraction/fraction.dart';
import 'package:kitchenowl/helpers/string_scaler.dart';
import 'package:kitchenowl/helpers/unit_forms.dart';

void main() {
  // The same cases as the server's tests/util/test_unit_forms.py
  test('the unit fits the number', () {
    const cases = {
      '2 cup': '2 cups',
      '1 cups': '1 cup',
      '1/2 cups': '1/2 cup',
      '3/2 tablespoon': '3/2 tablespoons',
      '1 1/2 cup': '1 1/2 cups',
      '1½ cup': '1½ cups',
      '½ cups': '½ cup',
      '1,5 cup': '1,5 cups',
      '1-2 cup': '1-2 cups',
      '2 cup, heaped': '2 cups, heaped',
      '2 pinch': '2 pinches',
      '8 oz': '8 oz',
      '2 Cups': '2 Cups',
      '2 cup measures': '2 cup measures',
      '1 bag of cups': '1 bag of cups',
      '2 Gouda': '2 Gouda',
      'cup': 'cup',
      '200g': '200g',
      '': '',
    };
    expect({for (final c in cases.keys) c: fitUnits(c)}, cases);
  });

  test('scaling a recipe also changes singular and plural', () {
    String scale(String s, num by) =>
        StringScaler.scale(s, by.toDouble().toFraction());
    expect(scale('1 cup', 2), '2 cups');
    expect(scale('2 cups', 0.5), '1 cup');
    expect(scale('1 cup', 0.5), '½ cup');
    expect(scale('1 1/2 cup', 1), '1½ cups');
    expect(scale('1 1/2 cups', 2), '3 cups');
    expect(scale('3/2 tablespoon', 1), '1½ tablespoons');
    expect(scale('200g', 2), '400g');
    expect(scale('', 2), '2x');
  });
}
