// KitchenOwlPlus: singular or plural of kitchen units, to fit the number.
// Keep in step with the server's `app/util/unit_forms.py`.

const _glyphs = {
  '¼': 1 / 4,
  '½': 1 / 2,
  '¾': 3 / 4,
  '⅐': 1 / 7,
  '⅑': 1 / 9,
  '⅒': 1 / 10,
  '⅓': 1 / 3,
  '⅔': 2 / 3,
  '⅕': 1 / 5,
  '⅖': 2 / 5,
  '⅗': 3 / 5,
  '⅘': 4 / 5,
  '⅙': 1 / 6,
  '⅚': 5 / 6,
  '⅛': 1 / 8,
  '⅜': 3 / 8,
  '⅝': 5 / 8,
  '⅞': 7 / 8,
};
const _glyphClass = '¼½¾⅐⅑⅒⅓⅔⅕⅖⅗⅘⅙⅚⅛⅜⅝⅞';

/// Spelling -> (singular, plural). Abbreviations have no plural.
final Map<String, (String, String)> _forms = () {
  final forms = <String, (String, String)>{};
  void add(String singular, String plural, [List<String> aliases = const []]) {
    for (final spelling in [singular, plural, ...aliases]) {
      forms[spelling] = (singular, plural);
    }
  }

  for (final word
      in ('teaspoon tablespoon cup ounce pound pint quart gallon clove can jar '
              'package packet slice stick head stalk sprig bag bottle piece '
              'handful')
          .split(' ')) {
    add(word, '${word}s');
  }
  for (final word in ['pinch', 'dash', 'bunch', 'box']) {
    add(word, '${word}es');
  }
  add('tsp', 'tsp', ['tsps']);
  add('tbsp', 'tbsp', ['tbsps', 'tbs']);
  add('oz', 'oz', ['ozs']);
  add('lb', 'lb', ['lbs']);
  add('fluid ounce', 'fluid ounces');
  return forms;
}();

final _mixed = RegExp(
  '(?<![\\d./,])(\\d+)(?:\\s+(\\d+)/(\\d+)(?![\\d/])|\\s*([$_glyphClass]))',
);
final _amount = RegExp(
  '(?<![\\w./])(?<!\\d,)'
  '(\\d+\\s+\\d+/\\d+|\\d+/\\d+|\\d*\\s*[$_glyphClass]|\\d+(?:[.,]\\d+)*)'
  '(\\s*)([a-z]+(?: [a-z]+)?)(?=\\.?\\s*(?:,|\$))',
  caseSensitive: false,
);

/// Writes "1 1/2" and "1½" as "1.5", so they are read as one number.
String joinMixedNumbers(String text) => text.replaceAllMapped(_mixed, (m) {
  final double part;
  if (m[4] != null) {
    part = _glyphs[m[4]]!;
  } else {
    final numerator = int.parse(m[2]!), denominator = int.parse(m[3]!);
    if (numerator == 0 || numerator >= denominator) return m[0]!;
    part = numerator / denominator;
  }
  return (int.parse(m[1]!) + part).toString();
});

double _value(String text) {
  final number = joinMixedNumbers(text).trim();
  final glyph = _glyphs[number];
  if (glyph != null) return glyph;
  if (number.contains('/')) {
    final [numerator, denominator] = number
        .split(RegExp(r'\s+'))
        .last
        .split('/');
    return int.parse(numerator) / int.parse(denominator);
  }
  return double.tryParse(
        number
            .replaceAll(RegExp(r'(?<=[1-9]),(?=\d{3}\b)'), '')
            .replaceAll(',', '.'),
      ) ??
      0;
}

/// Fixes each amount's unit: "2 cup, 1 cloves" -> "2 cups, 1 clove". Only units
/// that end an amount are touched, never names or free text.
String fitUnits(String description) =>
    description.replaceAllMapped(_amount, (m) {
      final form = _forms[m[3]!.toLowerCase()];
      if (form == null) return m[0]!;
      final fitting = _value(m[1]!) > 1 ? form.$2 : form.$1;
      return m[3]!.toLowerCase() == fitting ? m[0]! : '${m[1]}${m[2]}$fitting';
    });
