import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/ingredient_tagging.dart';
import 'package:kitchenowl/models/item.dart';

void main() {
  String tag(String text, List<String> names, {Set<String>? only}) =>
      tagIngredients(text, [
        for (final n in names) RecipeItem(name: n),
      ], only: only);

  test('finds the exact name, its singular and plural', () {
    expect(tag('Dice the Red Onion.', ['Red onion']), 'Dice the @red_onion.');
    expect(tag('Dice the red onions.', ['Red onion']), 'Dice the @red_onion.');
    expect(tag('Add a tomato', ['Tomatoes']), 'Add a @tomatoes');
    expect(tag('Wash the berries', ['Berry']), 'Wash the @berry');
    expect(tag('Mash potatoes', ['Potato']), 'Mash @potato');
  });

  test('finds shorter wordings', () {
    expect(tag('Fry the onions', ['Red onion']), 'Fry the @red_onion');
    expect(
      tag('Heat the oil', ['Extra virgin olive oil']),
      'Heat the @extra_virgin_olive_oil',
    );
    expect(
      tag('Mince the garlic', ['Garlic cloves']),
      'Mince the @garlic_cloves',
    );
    expect(tag('Add tomatoes', ['Tomatoes (canned)']), 'Add @tomatoes_canned');
  });

  test('leaves unclear mentions alone', () {
    // Which onion?
    expect(tag('Add onion', ['Red onion', 'Green onion']), 'Add onion');
    // The plain ingredient wins over the longer one
    expect(tag('Add salt', ['Salt', 'Sea salt']), 'Add @salt');
    expect(tag('Pour the sauce', ['Hot sauce']), 'Pour the sauce');
    expect(tag('Add onion powder', ['Red onion']), 'Add onion powder');
    expect(tag('Season', ['Sea salt']), 'Season');
  });

  test('skips tags, headings and other ingredients when asked', () {
    expect(
      tag('# Onion soup\nAdd @red_onion{1} and onion', ['Red onion']),
      '# Onion soup\nAdd @red_onion{1} and @red_onion',
    );
    expect(
      tag('Fry onion and garlic', ['Onion', 'Garlic'], only: {'Garlic'}),
      'Fry onion and @garlic',
    );
    expect(tag('Anything', []), 'Anything');
  });

  test('tags follow a renamed ingredient or become words', () {
    const text = 'Fry @onion{1 cup}, then @onion. Not @onion_powder.';
    expect(
      retagIngredient(text, 'Onion', 'Red onion'),
      'Fry @red_onion{1 cup}, then @red_onion. Not @onion_powder.',
    );
    expect(
      retagIngredient(text, 'Onion', null),
      'Fry onion, then onion. Not @onion_powder.',
    );
    expect(hasTags(text, ['Onion']), isTrue);
    expect(hasTags(text, ['Garlic']), isFalse);
  });
}
