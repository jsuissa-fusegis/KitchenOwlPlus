import 'package:equatable/equatable.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/recipe.dart';

enum RecipeScrapeStatus {
  fetchingWebsite,
  scrapingRecipe,
  detectingIngredients,
  detectingIngredientsAi,
  usingAi,
  // KitchenOwlPlus
  blockedBySite,
  siteUnreachable,
  parsingText,
  aiUnavailable;

  bool get isUsingAi =>
      this == RecipeScrapeStatus.usingAi ||
      this == RecipeScrapeStatus.detectingIngredientsAi;

  static RecipeScrapeStatus? fromString(String? value) => switch (value) {
        'fetching_website' => RecipeScrapeStatus.fetchingWebsite,
        'scraping_recipe' => RecipeScrapeStatus.scrapingRecipe,
        'detecting_ingredients' => RecipeScrapeStatus.detectingIngredients,
        'detecting_ingredients_ai' => RecipeScrapeStatus.detectingIngredientsAi,
        'using_ai' => RecipeScrapeStatus.usingAi,
        'blocked_by_site' => RecipeScrapeStatus.blockedBySite,
        'site_unreachable' => RecipeScrapeStatus.siteUnreachable,
        'parsing_text' => RecipeScrapeStatus.parsingText,
        'ai_unavailable' => RecipeScrapeStatus.aiUnavailable,
        _ => null,
      };
}

sealed class RecipeScrapeEvent extends Equatable {
  const RecipeScrapeEvent();

  @override
  List<Object?> get props => [];
}

class RecipeScrapeStatusEvent extends RecipeScrapeEvent {
  final RecipeScrapeStatus status;

  const RecipeScrapeStatusEvent(this.status);

  @override
  List<Object?> get props => [status];
}

class RecipeScrapeDoneEvent extends RecipeScrapeEvent {
  final RecipeScrape scrape;

  const RecipeScrapeDoneEvent(this.scrape);

  @override
  List<Object?> get props => [scrape];
}

class RecipeScrapeErrorEvent extends RecipeScrapeEvent {
  final int statusCode;
  final String? message;

  const RecipeScrapeErrorEvent(this.statusCode, [this.message]);

  @override
  List<Object?> get props => [statusCode, message];
}

/// KitchenOwlPlus: what the server read from an ingredient line; empty if unknown.
typedef ParsedIngredient = ({String name, String amount});

class RecipeScrape extends Equatable {
  final Recipe recipe;
  final Map<String, RecipeItem?> items;

  /// KitchenOwlPlus: preparation notes ("minced") keyed like [items].
  final Map<String, String> prepNotes;

  /// KitchenOwlPlus: name and amount read from each line, keyed like [items].
  final Map<String, ParsedIngredient> parsed;

  const RecipeScrape({
    required this.recipe,
    required this.items,
    this.prepNotes = const {},
    this.parsed = const {},
  });

  factory RecipeScrape.fromJson(Map<String, dynamic> map) => RecipeScrape(
        recipe: Recipe.fromJson(map['recipe']),
        items: (map['items'] as Map<String, dynamic>).map<String, RecipeItem?>(
          (key, value) =>
              MapEntry(key, value != null ? RecipeItem.fromJson(value) : null),
        ),
        prepNotes: {
          for (final MapEntry(:key, :value)
              in ((map['ingredient_details'] as Map<String, dynamic>?) ?? {})
                  .entries)
            if (value is Map && value['prep'] is String) key: value['prep'],
        },
        parsed: {
          for (final MapEntry(:key, :value)
              in ((map['ingredient_details'] as Map<String, dynamic>?) ?? {})
                  .entries)
            if (value is Map)
              key: (
                name: value['name'] is String ? value['name'] : '',
                amount: value['amount'] is String ? value['amount'] : '',
              ),
        },
      );

  @override
  List<Object?> get props => [recipe, items, prepNotes, parsed];
}
