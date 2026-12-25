import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fraction/fraction.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/linked_recipe.dart';
import 'package:kitchenowl/models/nullable.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/recipe_import_content.dart';
import 'package:kitchenowl/models/recipe_scrape.dart';
import 'package:kitchenowl/services/api/api_service.dart';

class RecipeScraperCubit extends Cubit<RecipeScraperState> {
  final String url;
  final Household household;

  /// KitchenOwlPlus: when set, import this content instead of fetching [url].
  final RecipeImportContent? content;

  RecipeScraperCubit(this.household, this.url, {this.content})
      : super(const RecipeScraperLoadingState()) {
    scrapeRecipe();
  }

  Future<void> scrapeRecipe() async {
    final api = ApiService.getInstance();
    final events = content != null
        ? api.importRecipeContentStream(household, content!)
        : api.scrapeRecipeStream(household, url);
    // The server reports a bot check / CAPTCHA as a status event before the final error.
    bool blockedBySite = false;
    bool siteUnreachable = false;
    await for (final event in events) {
      if (isClosed) return;
      switch (event) {
        case RecipeScrapeStatusEvent(status: RecipeScrapeStatus.blockedBySite):
          blockedBySite = true;
        case RecipeScrapeStatusEvent(status: RecipeScrapeStatus.siteUnreachable):
          siteUnreachable = true;
        case RecipeScrapeStatusEvent(:final status):
          emit(RecipeScraperLoadingState(status: status));
        case RecipeScrapeDoneEvent(:final scrape):
          emit(RecipeScraperLoadedState.fromScrape(scrape));
        case RecipeScrapeErrorEvent(statusCode: 400) when blockedBySite:
          emit(RecipeScraperBlockedState());
        case RecipeScrapeErrorEvent(statusCode: 400) when siteUnreachable:
          emit(RecipeScraperUnreachableState());
        case RecipeScrapeErrorEvent(statusCode: 400):
          emit(RecipeScraperUnsupportedState());
        case RecipeScrapeErrorEvent(statusCode: 403):
          emit(RecipeScraperForbiddenState());
        case RecipeScrapeErrorEvent():
          emit(RecipeScraperErrorState());
      }
    }
  }

  void updateItem(String key, RecipeItem? item) {
    final _state = state;
    if (_state is RecipeScraperLoadedState) {
      if (item == null && _state.added.contains(key)) {
        return emit(_state.withoutAdded(key));
      }
      final map = Map.of(_state.items);
      // KitchenOwlPlus: a newly picked item gets the line's text and prep too
      map[key] = item == null ? null : _state.withDetails(key, item);
      emit(_state.copyWith(items: map));
    }
  }

  /// KitchenOwlPlus: an ingredient edited as a whole. Its prep note is used as it
  /// is, so it can be cleared.
  void setEditedItem(String key, RecipeItem item) {
    final _state = state;
    if (_state is RecipeScraperLoadedState) emit(_state.withEdited(key, item));
  }

  /// KitchenOwlPlus: an ingredient the recipe page didn't list.
  void addItem(RecipeItem item) {
    final _state = state;
    if (_state is RecipeScraperLoadedState) emit(_state.withAdded(item));
  }

  /// KitchenOwlPlus: link the ingredient line [key] to the recipe that makes it.
  void setLink(String key, LinkedRecipe? link) {
    final _state = state;
    if (_state is RecipeScraperLoadedState) emit(_state.withLink(key, link));
  }

  bool hasValidRecipe() {
    return state is RecipeScraperLoadedState &&
        (state as RecipeScraperLoadedState).isValid();
  }

  Recipe? getRecipe() {
    if (!hasValidRecipe()) return null;
    return (state as RecipeScraperLoadedState).toRecipe();
  }
}

abstract class RecipeScraperState extends Equatable {
  const RecipeScraperState();

  @override
  List<Object?> get props => [];
}

class RecipeScraperLoadingState extends RecipeScraperState {
  final RecipeScrapeStatus? status;

  const RecipeScraperLoadingState({this.status});

  @override
  List<Object?> get props => [status];
}

class RecipeScraperErrorState extends RecipeScraperState {}

class RecipeScraperForbiddenState extends RecipeScraperState {}

class RecipeScraperUnsupportedState extends RecipeScraperState {}

/// KitchenOwlPlus: the website refused the server's request (bot check / CAPTCHA).
class RecipeScraperBlockedState extends RecipeScraperState {}

/// KitchenOwlPlus: the server got no answer from the website, e.g. an
/// IPv4-only site from an IPv6-only server.
class RecipeScraperUnreachableState extends RecipeScraperState {}

class RecipeScraperLoadedState extends RecipeScraperState {
  final Recipe recipe;
  final Map<String, RecipeItem?> items;

  /// KitchenOwlPlus: preparation notes keyed like [items].
  final Map<String, String> prepNotes;

  /// KitchenOwlPlus: name and amount read from each line, keyed like [items].
  final Map<String, ParsedIngredient> parsed;

  /// KitchenOwlPlus: recipes that make an ingredient, keyed like [items].
  final Map<String, LinkedRecipe> links;

  /// KitchenOwlPlus: keys of [items] the user added; they aren't recipe lines.
  final Set<String> added;

  const RecipeScraperLoadedState({
    required this.recipe,
    required this.items,
    this.prepNotes = const {},
    this.parsed = const {},
    this.links = const {},
    this.added = const {},
  });

  RecipeScraperLoadedState.fromScrape(RecipeScrape scrape)
      : recipe = scrape.recipe,
        links = const {},
        added = const {},
        prepNotes = scrape.prepNotes,
        parsed = scrape.parsed,
        items = scrape.items.map(
          (key, value) => MapEntry(
            key,
            value == null
                ? null
                // KitchenOwlPlus: attach the line and prep note right away,
                // so the ingredient page shows them during the review.
                : _withDetailsFor(
                    scrape.recipe,
                    scrape.prepNotes,
                    key,
                    value.withFactor(
                      1.toFraction(),
                      addDescriptionWhenEmpty: false,
                    ),
                  ),
          ),
        );

  /// KitchenOwlPlus: [item] with the imported line ([key]) as its original
  /// text and the parser's prep note, unless it already has them.
  RecipeItem withDetails(String key, RecipeItem item) => added.contains(key)
      ? item
      : _withDetailsFor(recipe, prepNotes, key, item);

  /// KitchenOwlPlus: with [item] as an extra ingredient after the recipe's own.
  RecipeScraperLoadedState withAdded(RecipeItem item) {
    var n = added.length + 1;
    while (items.containsKey('added $n')) n++;
    return copyWith(
      items: {...items, 'added $n': item},
      added: {...added, 'added $n'},
    );
  }

  /// KitchenOwlPlus: without the extra ingredient [key] and its link.
  RecipeScraperLoadedState withoutAdded(String key) => copyWith(
        items: Map.of(items)..remove(key),
        links: Map.of(links)..remove(key),
        added: Set.of(added)..remove(key),
      );

  static RecipeItem _withDetailsFor(Recipe recipe,
      Map<String, String> prepNotes, String key, RecipeItem item) {
    // Keys of a KitchenOwl-to-KitchenOwl copy are "name description", not
    // real lines; those items already carry their own values.
    if (recipe.source.startsWith("kitchenowl://")) return item;
    return item.copyWith(
      originalText: Nullable(item.originalText ?? key),
      prep: Nullable(item.prep ?? prepNotes[key]),
    );
  }

  /// KitchenOwlPlus: [item] replaces the one for [key], with its prep note as is.
  RecipeScraperLoadedState withEdited(String key, RecipeItem item) =>
      copyWith(items: {
        ...items,
        key: item.copyWith(
          originalText: Nullable(withDetails(key, item).originalText),
        ),
      });

  RecipeScraperLoadedState copyWith({
    Recipe? recipe,
    Map<String, RecipeItem?>? items,
    Map<String, LinkedRecipe>? links,
    Set<String>? added,
  }) =>
      RecipeScraperLoadedState(
        recipe: recipe ?? this.recipe,
        items: items ?? this.items,
        prepNotes: prepNotes,
        parsed: parsed,
        links: links ?? this.links,
        added: added ?? this.added,
      );

  /// KitchenOwlPlus: a line without a matched item gets one named after the
  /// linked recipe, since the link stands for that ingredient.
  RecipeScraperLoadedState withLink(String key, LinkedRecipe? link) {
    final newLinks = Map.of(links)..remove(key);
    if (link != null) newLinks[key] = link;
    return copyWith(
      links: newLinks,
      items: link == null || items[key] != null
          ? null
          : {
              ...items,
              key: withDetails(
                key,
                RecipeItem(
                  name: link.recipe.name,
                  description: switch (parsed[key]?.amount) {
                    final String amount when amount.isNotEmpty => amount,
                    _ => amountInLine(key, link.recipe.name),
                  },
                ),
              ),
            },
    );
  }

  bool isValid() => true;

  /// The recipe to save: matched ingredients only, one per item name.
  Recipe toRecipe() {
    // KitchenOwlPlus: items got their line and prep note when they were added.
    // Adding them again here would bring back a prep note the user cleared.
    final byName = <String, RecipeItem>{};
    for (final item in items.values.whereType<RecipeItem>()) {
      byName.update(
        item.name,
        // KitchenOwlPlus: a recipe has an ingredient once, so keep both amounts
        (first) => first.copyWith(
          description: [first.description, item.description]
              .where((d) => d.isNotEmpty)
              .join(', '),
          optional: first.optional && item.optional,
        ),
        ifAbsent: () => item,
      );
    }
    final recipeItems = byName.values.toList();

    // KitchenOwlPlus: a removed ingredient takes its link with it
    final linked = [
      for (final MapEntry(:key, value: link) in links.entries)
        if (items[key] != null)
          LinkedRecipe(
            recipe: link.recipe,
            batches: link.batches,
            itemName: items[key]!.name,
          ),
    ];

    return recipe.copyWith(
      items: recipeItems,
      linkedRecipes: linked.isEmpty ? null : linked,
    );
  }

  @override
  List<Object?> get props => [recipe, items, prepNotes, parsed, links, added];
}
