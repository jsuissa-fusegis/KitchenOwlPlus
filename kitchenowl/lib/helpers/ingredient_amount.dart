// KitchenOwlPlus: quick amounts and units for an ingredient or shopping item.
import 'package:kitchenowl/helpers/item_description_parser.dart';
import 'package:kitchenowl/helpers/unit_forms.dart';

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

/// Label and resulting amount of the number buttons. None for fractions: adding
/// to the first digit would turn "1/2" into "2/2".
List<(String, String)> numberSuggestions(String amount) =>
    _fraction.hasMatch(amount)
    ? const []
    : [
        for (final (label, value) in ItemDescriptionParser.getSuggestions(
          amount,
        ))
          (label, fitUnits(value)),
      ];
