// KitchenOwlPlus: suggest tags from a recipe's name and ingredients.
//
// Free and offline: keyword rules, no AI. Suggestions are only offered, never
// applied automatically, so a wrong guess costs one ignored chip.

final _meat = RegExp(
    r'\b(beef|steak|veal|pork|bacon|ham|prosciutto|pancetta|chorizo|salami|'
    r'pepperoni|sausages?|lamb|mutton|goat meat|venison|ground meat|mince(d)? meat|'
    r'meatballs?|lard|gelatine?)\b');
final _poultry =
    RegExp(r'\b(chicken|turkey|duck|goose|quail|cornish hen|poultry)\b');
final _seafood = RegExp(
    r'\b(fish|salmon|tuna|cod|halibut|tilapia|trout|sardines?|anchov(y|ies)|'
    r'mackerel|haddock|snapper|shrimps?|prawns?|crab|lobster|scallops?|'
    r'clams?|mussels?|oysters?|squid|calamari|octopus|seafood|bonito)\b');
// Animal-derived non-meat ingredients that still rule out vegetarian.
final _nonVegetarianOther =
    RegExp(r'\b(worcestershire|fish sauce|oyster sauce|dashi)\b');
final _dairyEggHoney = RegExp(
    r'\b(milk|butter|buttermilk|cheese|parmesan|parmigiano|pecorino|'
    r'mozzarella|ricotta|feta|cheddar|cream|creme fraiche|sour cream|yogh?urt|'
    r'ghee|whey|eggs?|egg yolks?|egg whites?|honey|mayonnaise|mayo)\b');
// Plant-based words that make a "dairy" match not dairy ("coconut milk").
final _plantQualifier = RegExp(
    r'\b(vegan|plant[- ]based|dairy[- ]free|coconut|almond|oat|soy|cashew|rice|'
    r'hemp|peanut|nut|cocoa|cacao|shea|apple|tartar|butternut|butter beans?|'
    r'eggplant|egg ?plant|non[- ]dairy|vegetable)\b');
final _tofu = RegExp(r'\b(tofu|tempeh|seitan|edamame)\b');
final _legumes = RegExp(
    r'\b(beans?|lentils?|chickpeas?|garbanzos?|black-eyed peas|split peas)\b');

final _pasta = RegExp(
    r'\b(pasta|spaghetti|penne|linguine|fettuccine|tagliatelle|pappardelle|'
    r'lasagn[ae]|macaroni|mac and cheese|rigatoni|fusilli|farfalle|orzo|'
    r'ravioli|tortellini|gnocchi|orecchiette|bucatini|ziti|noodles?|ramen|udon|soba)\b');
final _soup = RegExp(
    r'\b(soup|stew|chili|chilli|chowder|bisque|broth|bouillon|minestrone|'
    r'gazpacho|ramen|pho|dal|dahl|potage|consomme|gumbo)\b');
final _salad = RegExp(r'\b(salad|slaw|coleslaw)\b');
final _appetizer = RegExp(
    r'\b(appetizers?|starters?|dip|hummus|guacamole|salsa|bruschetta|crostini|'
    r'bites|canapes?|spring rolls?|summer rolls?|deviled eggs|tapenade|'
    r'antipasto|crudites|nachos|sliders|stuffed mushrooms)\b');
final _side = RegExp(
    r'\b(side|side dish|mashed|roasted (potatoes|vegetables|veggies|carrots)|'
    r'fries|pilaf|gratin|coleslaw|cornbread|rolls|garlic bread|rice)\b');
final _dessert = RegExp(
    r'\b(cake|cookies?|brownies?|pie|tart|pudding|ice cream|cupcakes?|'
    r'muffins?|cheesecake|mousse|fudge|dessert|crumble|cobbler|sorbet)\b');

final _brothOrStock = RegExp(r'\b(broth|stock|bouillon|consomme)\b');

String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

bool _isAnimalDairy(String ingredient) =>
    _dairyEggHoney.hasMatch(ingredient) && !_plantQualifier.hasMatch(ingredient);

/// Suggested tag names for a recipe, most useful first:
/// diet (Vegan / Vegetarian), main protein, then dish type
/// (Pasta, Soup, Salad, Appetizer, Side dish, Main dish).
///
/// [ingredients] has one string per ingredient: its name, ideally joined
/// with the original line ("butter | 1 tbsp vegan butter") so qualifiers
/// like "vegan" are seen.
/// [existingTags] are tags the recipe already has; those are left out
/// (case-insensitive).
List<String> suggestTags({
  required String name,
  required Iterable<String> ingredients,
  Iterable<String> existingTags = const [],
}) {
  final title = _norm(name);
  final items = ingredients.map(_norm).where((s) => s.isNotEmpty).toList();
  if (items.isEmpty && title.isEmpty) return const [];
  // Broth/stock rules out vegetarian but isn't the dish's main protein.
  final proteinItems =
      items.where((i) => !_brothOrStock.hasMatch(i)).toList();
  bool anyItem(RegExp r) => proteinItems.any(r.hasMatch);

  final out = <String>[];

  final meat = anyItem(_meat);
  final poultry = anyItem(_poultry);
  final seafood = anyItem(_seafood);
  // Only judge diet when we know the ingredients.
  if (items.isNotEmpty) {
    bool anyAtAll(RegExp r) => items.any(r.hasMatch);
    final vegetarian = !anyAtAll(_meat) &&
        !anyAtAll(_poultry) &&
        !anyAtAll(_seafood) &&
        !anyAtAll(_nonVegetarianOther);
    if (vegetarian && !items.any(_isAnimalDairy)) out.add('Vegan');
    // Vegan recipes are vegetarian too, so a "Vegetarian" filter finds them.
    if (vegetarian) out.add('Vegetarian');
  }

  // Main protein
  if (meat) {
    if (anyItem(RegExp(r'\b(beef|steak|veal)\b'))) out.add('Beef');
    if (anyItem(RegExp(
        r'\b(pork|bacon|ham|prosciutto|pancetta|chorizo|salami|pepperoni)\b'))) {
      out.add('Pork');
    }
    if (anyItem(RegExp(r'\b(lamb|mutton)\b'))) out.add('Lamb');
  }
  if (poultry) out.add('Poultry');
  if (seafood) out.add('Seafood');
  if (anyItem(_tofu)) out.add('Tofu');
  final hasLegumes = proteinItems.any(
      (i) => _legumes.hasMatch(i) && !RegExp(r'\b(green beans?|vanilla bean|coffee beans?)\b').hasMatch(i));
  if (hasLegumes) out.add('Beans & legumes');

  // Dish type: mostly from the title, which is more reliable than ingredients.
  final dessert = _dessert.hasMatch(title);
  final pasta = _pasta.hasMatch(title) || (!dessert && anyItem(_pasta));
  final soup = _soup.hasMatch(title);
  final salad = _salad.hasMatch(title);
  final appetizer = _appetizer.hasMatch(title);
  final side = _side.hasMatch(title) && !soup && !salad;
  if (pasta) out.add('Pasta');
  if (soup) out.add('Soup');
  if (salad) out.add('Salad');
  if (appetizer) out.add('Appetizer');
  if (side) out.add('Side dish');
  final hasMainProtein = meat || poultry || seafood || anyItem(_tofu) || hasLegumes;
  if (!dessert && !salad && !appetizer && !side && (pasta || hasMainProtein)) {
    out.add('Main dish');
  }

  final existing = existingTags.map((t) => t.toLowerCase()).toSet();
  return out.where((t) => !existing.contains(t.toLowerCase())).toList();
}
