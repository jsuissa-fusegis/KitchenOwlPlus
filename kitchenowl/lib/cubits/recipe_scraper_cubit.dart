import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fraction/fraction.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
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
    await for (final event in events) {
      if (isClosed) return;
      switch (event) {
        case RecipeScrapeStatusEvent(status: RecipeScrapeStatus.blockedBySite):
          blockedBySite = true;
        case RecipeScrapeStatusEvent(:final status):
          emit(RecipeScraperLoadingState(status: status));
        case RecipeScrapeDoneEvent(:final scrape):
          emit(RecipeScraperLoadedState.fromScrape(scrape));
        case RecipeScrapeErrorEvent(statusCode: 400) when blockedBySite:
          emit(RecipeScraperBlockedState());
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
      final map = Map.of(_state.items);
      // KitchenOwlPlus: a newly picked item gets the line's text and prep too
      map[key] = item == null ? null : _state.withDetails(key, item);
      emit(_state.copyWith(items: map));
    }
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

class RecipeScraperLoadedState extends RecipeScraperState {
  final Recipe recipe;
  final Map<String, RecipeItem?> items;

  /// KitchenOwlPlus: preparation notes keyed like [items].
  final Map<String, String> prepNotes;

  const RecipeScraperLoadedState({
    required this.recipe,
    required this.items,
    this.prepNotes = const {},
  });

  RecipeScraperLoadedState.fromScrape(RecipeScrape scrape)
      : recipe = scrape.recipe,
        prepNotes = scrape.prepNotes,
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
  RecipeItem withDetails(String key, RecipeItem item) =>
      _withDetailsFor(recipe, prepNotes, key, item);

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

  RecipeScraperLoadedState copyWith({
    Recipe? recipe,
    Map<String, RecipeItem?>? items,
  }) =>
      RecipeScraperLoadedState(
        recipe: recipe ?? this.recipe,
        items: items ?? this.items,
        prepNotes: prepNotes,
      );

  bool isValid() => true;

  /// The recipe to save: matched ingredients only, one per item name.
  Recipe toRecipe() {
    // KitchenOwlPlus: keep each ingredient's imported line and prep note.
    final recipeItems = items.entries
        .where((e) => e.value != null)
        .map((e) => withDetails(e.key, e.value!))
        .fold<List<RecipeItem>>(
      [],
      (l, e) => l.map((o) => o.name).contains(e.name) ? l : l + [e],
    ).toList();

    return recipe.copyWith(items: recipeItems);
  }

  @override
  List<Object?> get props => [recipe, items, prepNotes];
}
