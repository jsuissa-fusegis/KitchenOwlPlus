// KitchenOwlPlus: find recipes by their ingredients.
import 'package:kitchenowl/models/recipe.dart';

/// Rough singular form so "mushrooms" finds "Mushroom" and "tomatoes" finds
/// "Tomato". Matching is "contains", so a shorter stem is fine.
String _stem(String term) {
  if (term.length > 4 && term.endsWith('ies')) {
    return '${term.substring(0, term.length - 3)}y';
  }
  if (term.length > 4 && term.endsWith('es')) {
    return term.substring(0, term.length - 2);
  }
  if (term.length > 3 && term.endsWith('s')) {
    return term.substring(0, term.length - 1);
  }
  return term;
}

/// Search terms from a query: comma-separated, each at least 2 characters.
List<String> ingredientTerms(String query) => query
    .split(',')
    .map((t) => _stem(t.trim().toLowerCase()))
    .where((t) => t.length >= 2)
    .toList();

/// Recipes that contain an ingredient matching every comma-separated term
/// of [query] ("mushroom, garlic" = both), sorted by name.
List<Recipe> recipesWithIngredients(String query, Iterable<Recipe> recipes) {
  final terms = ingredientTerms(query);
  if (terms.isEmpty) return const [];
  return recipes
      .where((recipe) {
        // Both forms, so "berry" also finds "Berries".
        final names = recipe.items
            .map((i) => i.name.toLowerCase())
            .expand((n) => [n, _stem(n)])
            .toList();
        return terms.every((t) => names.any((n) => n.contains(t)));
      })
      .toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

/// Name matches first (as given), then ingredient matches not already listed.
List<Recipe> withIngredientMatches(
  String query,
  List<Recipe> nameMatches,
  Iterable<Recipe> allRecipes,
) {
  // A comma means an ingredient list, where fuzzy name matches are noise.
  final byName = query.contains(',') ? <Recipe>[] : nameMatches;
  final seen = byName.map((r) => r.id ?? r.name).toSet();
  return [
    ...byName,
    for (final r in recipesWithIngredients(query, allRecipes))
      if (seen.add(r.id ?? r.name)) r,
  ];
}
