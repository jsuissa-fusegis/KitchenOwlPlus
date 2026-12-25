// KitchenOwlPlus: find ingredients in recipe steps and turn them into tags
// ("@red_onion"), also when the steps word them differently.
import 'package:kitchenowl/models/item.dart';

/// Last words that don't tell which ingredient is meant: "sauce" is rarely
/// just the "hot sauce", and "cloves" isn't the "ground cloves".
const _vague = {
  ..._parts,
  'sauce', 'spray', 'mix', 'mixture', 'seasoning', 'dressing', 'paste', //
  'powder', 'water', 'filling', 'topping', 'dough', 'batter', 'juice',
};

/// Parts of an ingredient that steps often leave out: "garlic cloves".
const _parts = {
  'clove', 'cloves', 'leaf', 'leaves', 'sprig', 'sprigs', 'stalk', //
  'stalks', 'breast', 'breasts', 'thigh', 'thighs', 'floret', 'florets',
  'fillet', 'fillets', 'kernels', 'head', 'heads', 'slice', 'slices',
  'piece', 'pieces', 'cubes', 'wedges', 'flakes', 'seeds', 'halves',
};

String _tagName(String name) => name
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'''[\n.()\\/?*+,!%$#@^;:"=~{]'''), '')
    .replaceAll(' ', '_');

/// [word] with its singular or plural.
Set<String> _forms(String word) => {
  word,
  if (word.length > 3 && word.endsWith('ies'))
    '${word.substring(0, word.length - 3)}y'
  else if (RegExp(r'(o|s|x|ch|sh)es$').hasMatch(word))
    word.substring(0, word.length - 2)
  else if (word.length > 2 && RegExp(r'[^su]s$').hasMatch(word))
    word.substring(0, word.length - 1)
  else if (RegExp(r'[^aeiou]y$').hasMatch(word))
    '${word.substring(0, word.length - 1)}ies'
  else if (RegExp(r'(s|x|ch|sh)$').hasMatch(word))
    '${word}es'
  else ...[
    '${word}s',
    if (word.endsWith('o')) '${word}es',
  ],
};

Set<String> _withForms(List<String> words) => {
  for (final last in _forms(words.last))
    [...words.take(words.length - 1), last].join(' '),
};

List<String> _split(String name) => name
    .toLowerCase()
    .replaceAll(RegExp(r'\(.*?\)|,.*'), ' ')
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .toList();

/// Shorter ways to say an ingredient: "extra virgin olive oil" -> "olive oil",
/// "oil"; "garlic cloves" -> "garlic".
Set<String> _shortForms(List<String> words) {
  final result = <String>{};
  var rest = words;
  if (rest.length > 1 && _parts.contains(rest.last)) {
    rest = rest.sublist(0, rest.length - 1);
    result.addAll(_withForms(rest));
  }
  for (var i = 1; i < rest.length; i++) {
    final short = rest.sublist(i);
    if (short.length == 1 &&
        (short.single.length < 3 || _vague.contains(short.single))) {
      continue;
    }
    result.addAll(_withForms(short));
  }
  return result;
}

/// What to look for, longest first: phrase -> ingredient, and whether it's a
/// short form. A short form that fits several ingredients is left out.
List<(String, RecipeItem, bool)> _phrases(List<RecipeItem> items) {
  final full = <String, RecipeItem>{};
  final short = <String, Set<RecipeItem>>{};
  for (final item in items) {
    final words = _split(item.name);
    final name = item.name.trim().toLowerCase();
    if (name.isEmpty) continue;
    full[name] = item;
    if (words.isEmpty) continue;
    for (final phrase in _withForms(words)) {
      full.putIfAbsent(phrase, () => item);
    }
    for (final phrase in _shortForms(words)) {
      (short[phrase] ??= {}).add(item);
    }
  }
  return [
    for (final MapEntry(:key, :value) in full.entries) (key, value, false),
    for (final MapEntry(:key, :value) in short.entries)
      if (value.length == 1 && !full.containsKey(key))
        (key, value.single, true),
  ]..sort((a, b) => b.$1.length.compareTo(a.$1.length));
}

RegExp _pattern(Iterable<(String, RecipeItem, bool)> phrases) => RegExp(
  // Not in headings, not in what is already a tag
  '(?<!#.*)(?<![@\\w])(?:${phrases.map((p) {
    final text = p.$1.split(' ').map(RegExp.escape).join(r'\s+');
    // "onion powder" isn't the "red onion"
    return p.$3 ? '$text(?!\\s+(?:${_vague.join('|')})\\b)' : text;
  }).join('|')})(?!\\w)',
  caseSensitive: false,
);

/// Whether [tagIngredients] would find something in [text].
bool hasUntaggedIngredients(String text, List<RecipeItem> items) {
  final phrases = _phrases(items);
  return phrases.isNotEmpty && text.contains(_pattern(phrases));
}

/// Tags the ingredients mentioned in [text]; with [only], just those names.
String tagIngredients(
  String text,
  List<RecipeItem> items, {
  Set<String>? only,
}) {
  final phrases = _phrases(items);
  if (phrases.isEmpty) return text;
  final byPhrase = {for (final (phrase, item, _) in phrases) phrase: item};
  return text.replaceAllMapped(_pattern(phrases), (m) {
    final item = byPhrase[m[0]!.toLowerCase().replaceAll(RegExp(r'\s+'), ' ')];
    if (item == null || (only != null && !only.contains(item.name))) {
      return m[0]!;
    }
    return '@${_tagName(item.name)}';
  });
}

RegExp _tagOf(String name) => RegExp(
  '@${RegExp.escape(_tagName(name))}(\\{[^}]*\\})?'
  r'''(?=$|[ \n.()\\/?*+,!%$#@^;:"=~{])''',
  caseSensitive: false,
);

/// Whether [text] has a tag of one of the ingredients [names].
bool hasTags(String text, Iterable<String> names) =>
    names.any((name) => text.contains(_tagOf(name)));

/// Points the tags of ingredient [from] to ingredient [to], or turns them into
/// plain words when it's gone (a tag without its ingredient shows as "@name").
String retagIngredient(String text, String from, String? to) =>
    text.replaceAllMapped(
      _tagOf(from),
      (m) => to == null
          ? from.trim().toLowerCase()
          : '@${_tagName(to)}${m[1] ?? ''}',
    );
