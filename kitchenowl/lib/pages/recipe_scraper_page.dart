import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/svg.dart';
import 'package:kitchenowl/app.dart';
import 'package:kitchenowl/cubits/household_cubit.dart';
import 'package:kitchenowl/cubits/recipe_scraper_cubit.dart';
import 'package:kitchenowl/cubits/server_info_cubit.dart';
import 'package:kitchenowl/enums/update_enum.dart';
import 'package:kitchenowl/helpers/url_launcher.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/widgets/import_link_button.dart';
import 'package:kitchenowl/services/transactions/recipe.dart';
import 'package:kitchenowl/services/transaction_handler.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/recipe_import_content.dart';
import 'package:kitchenowl/models/recipe_scrape.dart';
import 'package:kitchenowl/pages/ingredient_edit_page.dart';
import 'package:kitchenowl/pages/recipe_add_update_page.dart';
import 'package:kitchenowl/styles/color_mapper.dart';
import 'package:kitchenowl/widgets/recipe_paste_dialog.dart';
import 'package:kitchenowl/widgets/string_item_match.dart';

class RecipeScraperPage extends StatefulWidget {
  final String url;
  final Household household;

  /// KitchenOwlPlus: pasted/bookmarklet content to import instead of fetching [url].
  final RecipeImportContent? content;

  const RecipeScraperPage({
    super.key,
    required this.url,
    required this.household,
    this.content,
  });

  @override
  _RecipeScraperPageState createState() => _RecipeScraperPageState();
}

class _RecipeScraperPageState extends State<RecipeScraperPage> {
  late RecipeScraperCubit cubit;

  /// KitchenOwlPlus: household recipes, to suggest links for ingredients.
  List<Recipe> recipes = const [];

  @override
  void initState() {
    super.initState();
    cubit = RecipeScraperCubit(
      widget.household,
      widget.url,
      content: widget.content,
    );
    TransactionHandler.getInstance()
        .runTransaction(TransactionRecipeGetRecipes(household: widget.household))
        .then((r) {
      if (mounted) setState(() => recipes = r);
    });
  }

  /// KitchenOwlPlus: add an ingredient the recipe page didn't list.
  Future<void> _addIngredient() async {
    final item = await Navigator.of(context, rootNavigator: true)
        .push<RecipeItem>(MaterialPageRoute(
      builder: (context) => IngredientEditPage(household: widget.household),
    ));
    if (item != null && mounted) cubit.addItem(item);
  }

  @override
  void dispose() {
    cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => HouseholdCubit(widget.household),
      child: BlocProvider.value(
        value: cubit,
        child: BlocBuilder<RecipeScraperCubit, RecipeScraperState>(
          bloc: cubit,
          builder: (context, state) {
            if (state is! RecipeScraperLoadedState) {
              late final Widget body;
              if (state is RecipeScraperErrorState) {
                body = Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 60,
                          vertical: 25,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: 300),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: SvgPicture(
                              SvgAssetLoader(
                                "assets/illustrations/right_direction.svg",
                                colorMapper: KitchenOwlColorMapper(
                                  accentColor:
                                      Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              fit: BoxFit.scaleDown,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        AppLocalizations.of(context)!.error,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      if (!App.isDefaultServer)
                        ElevatedButton(
                          onPressed: () => openUrl(
                            context,
                            "https://github.com/TomBursch/kitchenowl/issues/new/choose",
                          ),
                          child:
                              Text(AppLocalizations.of(context)!.reportIssue),
                        )
                    ],
                  ),
                );
              } else if (state is RecipeScraperUnsupportedState) {
                body = Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 60,
                          vertical: 25,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: 300),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: SvgPicture(
                              SvgAssetLoader(
                                "assets/illustrations/under_construction.svg",
                                colorMapper: KitchenOwlColorMapper(
                                  accentColor:
                                      Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              fit: BoxFit.scaleDown,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        AppLocalizations.of(context)!.unsupportedScrapeMessage,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ],
                  ),
                );
              } else if (state is RecipeScraperBlockedState) {
                body = _ImportElsewhere(
                  icon: Icons.shield_outlined,
                  title: AppLocalizations.of(context)!.recipeBlockedBySite,
                  hint: AppLocalizations.of(context)!.recipeBlockedBySiteHint,
                  onPaste: () => _pasteInstead(context),
                );
              } else if (state is RecipeScraperUnreachableState) {
                body = _ImportElsewhere(
                  icon: Icons.cloud_off_rounded,
                  title: AppLocalizations.of(context)!.recipeSiteUnreachable,
                  hint: AppLocalizations.of(context)!.recipeSiteUnreachableHint,
                  onPaste: () => _pasteInstead(context),
                );
              } else if (state is RecipeScraperForbiddenState) {
                body = Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 60,
                          vertical: 25,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: 300),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: SvgPicture(
                              SvgAssetLoader(
                                "assets/illustrations/right_direction.svg",
                                colorMapper: KitchenOwlColorMapper(
                                  accentColor:
                                      Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              fit: BoxFit.scaleDown,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        AppLocalizations.of(context)!.privateRecipeDescription,
                        style: Theme.of(context).textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                );
              } else {
                final status =
                    state is RecipeScraperLoadingState ? state.status : null;
                body = Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      const SizedBox(height: 32),
                      Text(
                        switch (status) {
                          RecipeScrapeStatus.fetchingWebsite =>
                            AppLocalizations.of(context)!.fetchingWebsite,
                          RecipeScrapeStatus.scrapingRecipe =>
                            AppLocalizations.of(context)!.analysingWebsite,
                          RecipeScrapeStatus.detectingIngredients =>
                            AppLocalizations.of(context)!.detectingIngredients,
                          RecipeScrapeStatus.detectingIngredientsAi =>
                            AppLocalizations.of(context)!
                                .detectingIngredientsAi,
                          RecipeScrapeStatus.usingAi =>
                            AppLocalizations.of(context)!.scrapingUsingAi,
                          RecipeScrapeStatus.parsingText =>
                            AppLocalizations.of(context)!.recipeParsingText,
                          RecipeScrapeStatus.blockedBySite ||
                          RecipeScrapeStatus.siteUnreachable ||
                          RecipeScrapeStatus.aiUnavailable =>
                            AppLocalizations.of(context)!.analysingWebsite,
                          null => AppLocalizations.of(context)!.fetchingWebsite,
                        },
                        style: Theme.of(context).textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      FutureBuilder(
                        key: ValueKey(status),
                        future: Future.delayed(
                          Duration(
                            seconds: (status?.isUsingAi ?? false) ? 45 : 15,
                          ),
                        ),
                        builder: (context, snapshot) =>
                            snapshot.connectionState == ConnectionState.done
                                ? Text(
                                    AppLocalizations.of(context)!
                                        .longerThanExpected,
                                    textAlign: TextAlign.center,
                                  )
                                : const SizedBox(),
                      ),
                    ],
                  ),
                );
              }

              return Scaffold(
                appBar: AppBar(
                  title: Text(
                    Uri.tryParse(widget.url)?.host.isNotEmpty ?? false
                        ? Uri.tryParse(widget.url)!.host
                        : widget.url.isNotEmpty
                            ? widget.url
                            : AppLocalizations.of(context)!.recipePaste,
                    overflow: TextOverflow.fade,
                  ),
                ),
                body: body,
              );
            }

            return Scaffold(
              appBar: AppBar(
                title: Text(state.recipe.name),
              ),
              body: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints.expand(width: 1600),
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: Wrap(
                            children: state.items.entries.map<Widget>(
                              (entry) {
                                // KitchenOwlPlus: no recipe line to show
                                final added = state.added.contains(entry.key);
                                return StringItemMatch(
                                  household: widget.household,
                                  string: added ? '' : entry.key,
                                  item: entry.value,
                                  parsed: state.parsed[entry.key],
                                  prep: state.prepNotes[entry.key],
                                  onEdited: (item) =>
                                      cubit.setEditedItem(entry.key, item),
                                  footer: ImportLinkButton(
                                    household: widget.household,
                                    line: added
                                        ? entry.value?.name ?? ''
                                        : entry.key,
                                    link: entry.value == null
                                        ? null
                                        : state.links[entry.key],
                                    recipes: recipes,
                                    usedIds: {
                                      for (final l in state.links.entries)
                                        if (l.key != entry.key &&
                                            state.items[l.key] != null)
                                          l.value.recipe.id,
                                    },
                                    onChanged: (link) =>
                                        cubit.setLink(entry.key, link),
                                  ),
                                  itemSelected: (item) {
                                    cubit.updateItem(entry.key, item);
                                  },
                                );
                              },
                            ).toList(),
                          ),
                        ),
                      ),
                      // KitchenOwlPlus
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        sliver: SliverToBoxAdapter(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.add),
                            label: Text(
                              AppLocalizations.of(context)!.ingredientAdd,
                            ),
                            onPressed: _addIngredient,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: ElevatedButton(
                            onPressed: state.isValid()
                                ? () async {
                                    if (!cubit.hasValidRecipe()) return;
                                    final res = await Navigator.of(context)
                                        .push<UpdateEnum>(MaterialPageRoute(
                                      builder: (context) => AddUpdateRecipePage(
                                        household: widget.household,
                                        recipe: cubit.getRecipe()!,
                                        canSaveWithoutChanges: true,
                                      ),
                                    ));
                                    if (res == UpdateEnum.updated) {
                                      Navigator.of(context)
                                          .pop(UpdateEnum.updated);
                                    }
                                  }
                                : null,
                            child: Text(
                              AppLocalizations.of(context)!.next,
                            ),
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: MediaQuery.paddingOf(context).bottom,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// KitchenOwlPlus: replace this page with a paste import for the same source URL.
  Future<void> _pasteInstead(BuildContext context) async {
    final serverInfo = App.serverInfo;
    final content = await showDialog<RecipeImportContent>(
      context: context,
      builder: (context) => RecipePasteDialog(
        aiAvailable:
            serverInfo is ConnectedServerInfoState && serverInfo.llmAvailable,
        initialSourceUrl: widget.url.isNotEmpty ? widget.url : null,
      ),
    );
    if (content == null || !context.mounted) return;
    final res = await Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => RecipeScraperPage(
        url: content.sourceUrl ?? '',
        household: widget.household,
        content: content,
      ),
    ));
    if (res == UpdateEnum.updated && context.mounted) {
      Navigator.of(context).pop(UpdateEnum.updated);
    }
  }
}

/// KitchenOwlPlus: shown when the server can't get the page (bot check, no
/// connection) but the user's browser probably can.
class _ImportElsewhere extends StatelessWidget {
  final IconData icon;
  final String title;
  final String hint;
  final VoidCallback onPaste;

  const _ImportElsewhere({
    required this.icon,
    required this.title,
    required this.hint,
    required this.onPaste,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 64,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                hint,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onPaste,
                icon: const Icon(Icons.content_paste_rounded),
                label: Text(l10n.recipePaste),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
