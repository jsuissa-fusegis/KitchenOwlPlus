// KitchenOwlPlus: quick amounts and units for an ingredient or shopping item.
import 'package:kitchenowl/helpers/item_description_parser.dart';
import 'package:kitchenowl/helpers/unit_forms.dart';
import 'package:kitchenowl/models/item.dart';

/// Units offered as buttons. The amount gets the plural if its number needs it.
const amountUnits = ['teaspoon', 'tablespoon', 'cup', 'oz'];

final _number = RegExp(r'^\s*[\d¼½¾⅓⅔⅛⅜⅝⅞][\d\s./,¼½¾⅓⅔⅛⅜⅝⅞]*');
final _knownUnit = RegExp(
  r'^(teaspoons?|tsps?|tablespoons?|tbsps?|cups?|oz|ounces?)\b\.?',
  caseSensitive: false,
);
final _fraction = RegExp(r'/|[¼½¾⅓⅔⅛⅜⅝⅞]|\d[.,]\d');

/// [amount] in [unit]: "" -> "1 cup", "2" -> "2 cups", "2 teaspoons, heaped" ->
/// "2 cups, heaped". An unknown unit ("200g") is replaced as well.
String withUnit(String amount, String unit) {
  final number = _number.firstMatch(amount)?.group(0) ?? '';
  final rest = amount.substring(number.length);
  final known = _knownUnit.firstMatch(rest);
  final note = known == null ? '' : rest.substring(known.end);
  return fitUnits('${number.trim().isEmpty ? '1' : number.trim()} $unit$note');
}

/// Fractions offered as buttons.
const amountFractions = ['1/4', '1/3', '1/2', '2/3', '3/4'];

const _glyphs = '¼½¾⅓⅔⅛⅜⅝⅞';

/// Whole number, fraction and the rest: "1 1/2 cups" -> 1, "1/2", "cups".
final _parts = RegExp(
  '^\\s*(?:(\\d+)(?![\\d/.,])\\s*)?(\\d+/\\d+|[$_glyphs])?\\s*(.*)\$',
  dotAll: true,
);

String _join(int whole, String? fraction, String rest) => fitUnits(
  [
    if (whole > 0) '$whole',
    if (fraction != null) fraction,
    if (rest.isNotEmpty) rest,
  ].join(' ').replaceFirst(' ,', ','),
);

/// Label and resulting amount of the fraction buttons: "1/2" makes "1 cup" to
/// "1 1/2 cups", and "1 1/4 cups" too. None for ranges, decimals and grams.
List<(String, String)> fractionSuggestions(String amount) {
  final [whole, fraction, rest!] = _parts.firstMatch(amount)!.groups([1, 2, 3]);
  if (RegExp(r'^([\d.–-]|(k?g|m?l)\b)', caseSensitive: false).hasMatch(rest)) {
    return const [];
  }
  var n = int.parse(whole ?? '0');
  if (fraction != null && fraction.contains('/')) {
    // "3/2" is 1 1/2
    final [a, b] = fraction.split('/').map(int.parse).toList();
    if (b > 0) n += a ~/ b;
  }
  return [for (final f in amountFractions) (f, _join(n, f, rest))];
}

/// Label and resulting amount of the number buttons.
List<(String, String)> numberSuggestions(String amount) {
  if (!_fraction.hasMatch(amount)) {
    return [
      for (final (label, value) in ItemDescriptionParser.getSuggestions(amount))
        (label, fitUnits(value)),
    ];
  }
  // Add to the whole number: "1/2 cup" -> "1 1/2 cups"
  final [whole, fraction, rest!] = _parts.firstMatch(amount)!.groups([1, 2, 3]);
  if (fraction == null) return const [];
  if (fraction.contains('/')) {
    final [a, b] = fraction.split('/').map(int.parse).toList();
    if (a >= b) return const []; // "3/2"
  }
  return [
    for (final n in [1, 2])
      ('+$n', _join(int.parse(whole ?? '0') + n, fraction, rest)),
  ];
}

/// One entry for an ingredient that is in a recipe twice: a recipe can have it
/// only once, so [first] gets both amounts.
RecipeItem combineIngredient(RecipeItem first, RecipeItem other) =>
    first.copyWith(
      description: [
        first.description,
        other.description,
      ].where((d) => d.isNotEmpty).join(', '),
      optional: first.optional && other.optional,
    );
