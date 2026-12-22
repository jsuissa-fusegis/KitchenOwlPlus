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
import 'package:kitchenowl/models/recipe_import_content.dart';
import 'package:kitchenowl/models/recipe_scrape.dart';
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

  @override
  void initState() {
    super.initState();
    cubit = RecipeScraperCubit(
      widget.household,
      widget.url,
      content: widget.content,
    );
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
                body = _BlockedBySite(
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
                            children: state.items.entries.map(
                              (entry) {
                                return StringItemMatch(
                                  household: widget.household,
                                  string: entry.key,
                                  item: entry.value,
                                  itemSelected: (item) {
                                    cubit.updateItem(entry.key, item);
                                  },
                                );
                              },
                            ).toList(),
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

/// KitchenOwlPlus: shown when the website refused the server's request (bot check).
class _BlockedBySite extends StatelessWidget {
  final VoidCallback onPaste;

  const _BlockedBySite({required this.onPaste});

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
                Icons.shield_outlined,
                size: 64,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.recipeBlockedBySite,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.recipeBlockedBySiteHint,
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
