import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:kitchenowl/app.dart';
import 'package:kitchenowl/cubits/household_cubit.dart';
import 'package:kitchenowl/cubits/planner_cubit.dart';
import 'package:kitchenowl/cubits/shoppinglist_cubit.dart';
import 'package:kitchenowl/enums/update_enum.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/planner.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/pages/item_selection_page.dart';
import 'package:kitchenowl/pages/recipe_list_display_page.dart';
import 'package:kitchenowl/services/transaction_handler.dart';
import 'package:kitchenowl/services/transactions/planner.dart';
import 'package:kitchenowl/widgets/sliver_recipe_carousel.dart';
import 'package:kitchenowl/cubits/meal_plan_cubit.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_plan_dialogs.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_plan_week.dart';
import 'package:tuple/tuple.dart';

String formatDateAsWeekday(
  BuildContext context,
  DateTime date, {
  String default_format = 'EEEE',
}) {
  DateTime today = DateTime.now();
  DateTime tomorrow = today.add(Duration(days: 1));
  DateTime yesterday = today.subtract(Duration(days: 1));

  // Check if the date is today or tomorrow
  if (date.year == today.year &&
      date.month == today.month &&
      date.day == today.day) {
    return AppLocalizations.of(context)!.today;
  } else if (date.year == tomorrow.year &&
      date.month == tomorrow.month &&
      date.day == tomorrow.day) {
    return AppLocalizations.of(context)!.tomorrow;
  } else if (date.year == yesterday.year &&
      date.month == yesterday.month &&
      date.day == yesterday.day) {
    return AppLocalizations.of(context)!.yesterday;
  } else {
    // Return the weekday name
    return DateFormat(default_format).format(date);
  }
}

int daysBetween(DateTime from, DateTime to) {
  // otherwise it's rounded
  from = DateTime(from.year, from.month, from.day);
  to = DateTime(to.year, to.month, to.day);
  return (to.difference(from).inHours / 24).round();
}

class PlannerPage extends StatefulWidget {
  const PlannerPage({super.key});

  @override
  _PlannerPageState createState() => _PlannerPageState();
}

class _PlannerPageState extends State<PlannerPage> {
  final TextEditingController searchController = TextEditingController();
  final ScrollController suggestedRecipesScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
  }

  // KitchenOwlPlus: notes, visible week and calendar sync
  MealPlanCubit? _mealPlan;

  @override
  void dispose() {
    searchController.dispose();
    _mealPlan?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = BlocProvider.of<PlannerCubit>(context);
    final household = BlocProvider.of<HouseholdCubit>(context).state.household;
    final mealPlan = _mealPlan ??= MealPlanCubit(household, cubit);

    return SafeArea(
      bottom: false,
      child: Scrollbar(
        child: RefreshIndicator(
          onRefresh: mealPlan.refreshAll,
          child: BlocBuilder<PlannerCubit, PlannerCubitState>(
            bloc: cubit,
            builder: (context, state) {
              if (state is! LoadedPlannerCubitState) {
                return CustomScrollView(
                  primary: true,
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      sliver: SliverToBoxAdapter(
                        child: Container(
                          height: 80,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            AppLocalizations.of(context)!.plannerTitle,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                      ),
                    ),
                    const SliverItemGridList(
                      isLoading: true,
                    ),
                  ],
                );
              }

              return CustomScrollView(
                primary: true,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: Container(
                        height: 80,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                AppLocalizations.of(context)!.plannerTitle,
                                style:
                                    Theme.of(context).textTheme.headlineSmall,
                              ),
                            ),
                            // KitchenOwlPlus: calendar sync settings
                            if (!App.isOffline)
                              IconButton(
                                tooltip: AppLocalizations.of(context)!
                                    .calendarSyncTitle,
                                onPressed: () =>
                                    showCalendarSyncDialog(context, mealPlan),
                                icon: const Icon(Icons.event_repeat_rounded),
                              ),
                            // KitchenOwlPlus: also listens to the household and
                            // notes, which can load after the recipe plans
                            BlocBuilder<HouseholdCubit, HouseholdState>(
                              builder: (context, householdState) =>
                                  BlocBuilder<MealPlanCubit, MealPlanState>(
                                bloc: mealPlan,
                                builder: (context, mealState) =>
                                    householdState.household
                                                    .defaultShoppingList ==
                                                null ||
                                            (state.recipePlans.isEmpty &&
                                                !mealState.notes.any((n) =>
                                                    n.items.isNotEmpty))
                                        ? const SizedBox()
                                        : IconButton(
                                            tooltip:
                                                AppLocalizations.of(context)!
                                                    .mealPlanShop,
                                            onPressed: () =>
                                                _openItemSelectionPage(
                                              context,
                                              cubit,
                                              _allPlans(cubit, mealPlan),
                                            ),
                                            icon: const Icon(
                                              Icons.add_shopping_cart_rounded,
                                            ),
                                          ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // KitchenOwlPlus: week calendar with meal slots, notes,
                  // drag and drop (replaces the list of planned recipes)
                  SliverMealPlanWeek(
                    cubit: mealPlan,
                    plans: state.recipePlans,
                    shopFor: (plan) =>
                        _openItemSelectionPage(context, cubit, [plan]),
                    openRecipe: (plan) => _openRecipePage(
                      context,
                      cubit,
                      plan.recipe,
                      plan.yields,
                      plan.servings != null && plan.servings! < 1,
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  if (state.recentRecipes.isNotEmpty)
                    SliverRecipeCarousel(
                      recipes: state.recentRecipes,
                      title: "${AppLocalizations.of(context)!.recipesRecent}:",
                      onLongPressed: (r) => cubit.add(r),
                      onAddToDate: (r) =>
                          _addRecipeToSpecificDay(context, cubit, r),
                      onPressed: (r) => _openRecipePage(
                        context,
                        cubit,
                        r,
                      ),
                      showMore: () =>
                          Navigator.of(context, rootNavigator: true).push(
                        MaterialPageRoute(
                          builder: (context) => RecipeListDisplayPage(
                            title: AppLocalizations.of(context)!.recipesRecent,
                            household: cubit.household,
                            recipes: state.recentRecipes,
                            moreRecipes: (page) =>
                                TransactionHandler.getInstance().runTransaction(
                              TransactionPlannerGetRecentPlannedRecipes(
                                household: cubit.household,
                                page: page,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (state.suggestedRecipes.isNotEmpty)
                    SliverRecipeCarousel(
                      //padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      recipes: state.suggestedRecipes,
                      scrollController: suggestedRecipesScrollController,
                      title:
                          "${AppLocalizations.of(context)!.recipesSuggested}:",
                      actions: [
                        LoadingIconButton(
                          onPressed: () async {
                            await cubit.refreshSuggestions();
                            suggestedRecipesScrollController.animateTo(
                              0,
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeIn,
                            );
                          },
                          icon: const Icon(Icons.shuffle_rounded),
                          tooltip: AppLocalizations.of(context)!.refresh,
                        ),
                      ],
                      onLongPressed: (r) => cubit.add(r),
                      onAddToDate: (r) => _addRecipeToSpecificDay(
                        context,
                        cubit,
                        r,
                      ),
                      onPressed: (r) => _openRecipePage(
                        context,
                        cubit,
                        r,
                      ),
                      showMore: () =>
                          Navigator.of(context, rootNavigator: true).push(
                        MaterialPageRoute(
                          builder: (context) => RecipeListDisplayPage(
                            title:
                                AppLocalizations.of(context)!.recipesSuggested,
                            household: cubit.household,
                            recipes: state.suggestedRecipes,
                            actions: (oCubit, controller) => [
                              LoadingIconButton(
                                onPressed: () async {
                                  await cubit.refreshSuggestions();
                                  await oCubit.refresh();
                                  controller.animateTo(
                                    0,
                                    duration: const Duration(milliseconds: 400),
                                    curve: Curves.easeIn,
                                  );
                                },
                                icon: const Icon(Icons.shuffle_rounded),
                                tooltip: AppLocalizations.of(context)!.refresh,
                              ),
                            ],
                            moreRecipes: (page) =>
                                TransactionHandler.getInstance().runTransaction(
                              TransactionPlannerGetSuggestedRecipes(
                                household: cubit.household,
                                page: page,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (!App.isOffline)
                    SliverPadding(
                      padding: const EdgeInsets.all(16),
                      sliver: SliverToBoxAdapter(
                        child: ElevatedButton.icon(
                          onPressed: () => context.push(
                            "/household/${cubit.household.id}/recipes/discover",
                            extra: cubit.household,
                          ),
                          icon: const Icon(Icons.auto_awesome_rounded),
                          label: Text(
                              AppLocalizations.of(context)!.recipesDiscover),
                        ),
                      ),
                    ),
                  const SliverSafeArea(
                    top: false,
                    sliver: SliverToBoxAdapter(
                      child: SizedBox.shrink(),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _openRecipePage(
    BuildContext context,
    PlannerCubit cubit,
    Recipe recipe, [
    int? yields,
    bool halfServing = false,
  ]) async {
    final household = BlocProvider.of<HouseholdCubit>(context).state.household;
    final res = await context.push<UpdateEnum>(
      Uri(
        path: "/household/${household.id}/recipes/details/${recipe.id}",
        queryParameters: {
          "updateOnPlanningEdit": true.toString(),
          if (yields != null) "selectedYields": yields.toString(),
          if (halfServing) "halfServing": "true",
        },
      ).toString(),
      extra: Tuple2<Household, Recipe>(household, recipe),
    );
    if (res == UpdateEnum.updated || res == UpdateEnum.deleted) {
      cubit.refresh();
    }
  }

  List<RecipePlan> _allPlans(PlannerCubit cubit, MealPlanCubit mealPlan) => [
        ...(cubit.state as LoadedPlannerCubitState).recipePlans,
        // KitchenOwlPlus: notes with items ("Bagel": bagels, cream cheese)
        for (final note in mealPlan.state.notes)
          if (note.items.isNotEmpty) note.toRecipePlan(),
      ];

  Future<void> _openItemSelectionPage(
    BuildContext context,
    PlannerCubit cubit,
    List<RecipePlan> plans,
  ) async {
    await Navigator.of(context, rootNavigator: true)
        .push<(ShoppingList?, List<RecipeItem>)>(
      MaterialPageRoute(
        builder: (ctx) => ItemSelectionPage(
          selectText: AppLocalizations.of(ctx)!.addNumberIngredients,
          plans: plans,
          title: AppLocalizations.of(ctx)!.addItemTitle,
          shoppingLists: BlocProvider.of<ShoppinglistCubit>(context)
              .state
              .shoppinglists
              .values
              .toList(),
          handleResult: (list, res) async {
            list ??= BlocProvider.of<HouseholdCubit>(context)
                .state
                .household
                .defaultShoppingList;
            if (res.isNotEmpty && list != null) {
              await cubit.addItemsToList(
                list,
                res,
              );
            }

            return (list, res);
          },
        ),
      ),
    );
  }

  Future<void> _addRecipeToSpecificDay(
    BuildContext context,
    PlannerCubit cubit,
    Recipe recipe,
  ) async {
    final DateTime? cookingDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 400)),
    );
    if (cookingDate != null) {
      await cubit.add(
        recipe,
        cookingDate.millisecondsSinceEpoch > 0
            ? DateTime.utc(cookingDate.year, cookingDate.month, cookingDate.day)
            : null,
      );
    }
  }
}
