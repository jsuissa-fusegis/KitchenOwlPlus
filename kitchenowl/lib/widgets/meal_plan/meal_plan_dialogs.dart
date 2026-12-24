// KitchenOwlPlus: dialogs for the meal plan calendar.
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/cubits/meal_plan_cubit.dart';
import 'package:kitchenowl/helpers/recipe_ingredient_search.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/meal_plan.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/services/transaction_handler.dart';
import 'package:kitchenowl/services/transactions/recipe.dart';
import 'package:kitchenowl/widgets/meal_plan/item_amounts_field.dart';

String mealName(BuildContext context, MealSlot? meal) {
  final loc = AppLocalizations.of(context)!;
  return switch (meal) {
    null => loc.mealAnyTime,
    MealSlot.breakfast => loc.mealBreakfast,
    MealSlot.lunch => loc.mealLunch,
    MealSlot.dinner => loc.mealDinner,
    MealSlot.snack => loc.mealSnack,
  };
}

IconData mealIcon(MealSlot? meal) => switch (meal) {
      null => Icons.schedule_rounded,
      MealSlot.breakfast => Icons.free_breakfast_rounded,
      MealSlot.lunch => Icons.lunch_dining_rounded,
      MealSlot.dinner => Icons.dinner_dining_rounded,
      MealSlot.snack => Icons.cookie_rounded,
    };

/// "½", "1", "2½"
String formatServings(double servings) {
  final whole = servings.floor();
  final frac = servings - whole;
  final half = (frac - 0.5).abs() < 0.01;
  if (frac < 0.01) return '$whole';
  if (half) return whole == 0 ? '½' : '$whole½';
  return NumberFormat('0.##').format(servings);
}

/// Meal choice chips: Any time + the four meals.
class MealChoiceChips extends StatelessWidget {
  final MealSlot? value;
  final ValueChanged<MealSlot?> onChanged;

  const MealChoiceChips({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final meal in <MealSlot?>[null, ...MealSlot.values])
          ChoiceChip(
            avatar: Icon(mealIcon(meal), size: 18),
            label: Text(mealName(context, meal)),
            selected: value == meal,
            // The default selected style was unreadable (white on white).
            showCheckmark: false,
            selectedColor: Theme.of(context).colorScheme.primary,
            labelStyle: value == meal
                ? TextStyle(color: Theme.of(context).colorScheme.onPrimary)
                : null,
            iconTheme: value == meal
                ? IconThemeData(color: Theme.of(context).colorScheme.onPrimary)
                : null,
            onSelected: (_) => onChanged(meal),
          ),
      ],
    );
  }
}

/// What to add to a day.
enum AddKind { recipe, meal, note }

/// Bottom sheet: pick a meal and whether to add a recipe or a note.
Future<(AddKind, MealSlot?)?> showAddToDaySheet(
  BuildContext context,
  DateTime? day,
) {
  return showKitchenOwlBottomSheet<(AddKind, MealSlot?)>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true, // as tall as needed: cut off on phones otherwise
    useRootNavigator: true, // above the phone navigation bar
    builder: (context) {
      MealSlot? meal;
      final loc = AppLocalizations.of(context)!;
      return StatefulBuilder(
        builder: (context, setState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  day == null
                      ? loc.mealPlanUnscheduled
                      : DateFormat.MMMMEEEEd().format(day),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                MealChoiceChips(
                  value: meal,
                  onChanged: (m) => setState(() => meal = m),
                ),
                const SizedBox(height: 16),
                // What each choice is for, since "meal" vs "note" isn't obvious
                for (final (kind, icon, title, hint) in [
                  (
                    AddKind.recipe,
                    Icons.receipt_long_rounded,
                    loc.mealPlanAddRecipe,
                    loc.mealPlanAddRecipeHint,
                  ),
                  (
                    AddKind.meal,
                    Icons.restaurant_rounded,
                    loc.mealPlanNewMeal,
                    loc.mealPlanAddMealHint,
                  ),
                  (
                    AddKind.note,
                    Icons.sticky_note_2_rounded,
                    loc.mealPlanAddNote,
                    loc.mealPlanAddNoteHint,
                  ),
                ])
                  Card(
                    child: ListTile(
                      leading: Icon(icon),
                      title: Text(title),
                      subtitle: Text(hint),
                      onTap: () => Navigator.of(context).pop((kind, meal)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Result of "Move to…": a day (null = not scheduled) and a meal.
typedef MoveTarget = ({DateTime? day, MealSlot? meal});

/// "Move to…": pick a day (or no day) and a meal.
Future<MoveTarget?> showMoveToDialog(
  BuildContext context, {
  required DateTime? day,
  required MealSlot? meal,
}) {
  return showDialog<MoveTarget>(
    context: context,
    builder: (context) {
      DateTime? newDay = day;
      MealSlot? newMeal = meal;
      final loc = AppLocalizations.of(context)!;
      return StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(loc.mealPlanMoveTo),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_month_rounded),
                      label: Text(newDay == null
                          ? loc.mealPlanUnscheduled
                          : DateFormat.MMMEd().format(newDay!)),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: newDay ?? DateTime.now(),
                          firstDate: DateTime(2000),
                          lastDate:
                              DateTime.now().add(const Duration(days: 730)),
                        );
                        if (picked != null) setState(() => newDay = picked);
                      },
                    ),
                    if (newDay != null)
                      TextButton(
                        onPressed: () => setState(() => newDay = null),
                        child: Text(loc.mealPlanNoDay),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                MealChoiceChips(
                  value: newMeal,
                  onChanged: (m) => setState(() => newMeal = m),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(loc.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(
                (day: dayOf(newDay), meal: newMeal),
              ),
              child: Text(loc.mealPlanMove),
            ),
          ],
        ),
      );
    },
  );
}

/// Servings for a planned recipe: ½, 1, 2, …
Future<double?> showServingsDialog(BuildContext context, double current) {
  return showDialog<double>(
    context: context,
    builder: (context) {
      double value = current;
      final loc = AppLocalizations.of(context)!;
      return StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(loc.yields),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed: value <= 0.5
                    ? null
                    : () => setState(
                        () => value = value <= 1 ? 0.5 : value.ceilToDouble() - 1),
              ),
              SizedBox(
                width: 56,
                child: Text(
                  formatServings(value),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: () => setState(
                    () => value = value < 1 ? 1 : value.floorToDouble() + 1),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(loc.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(value),
              child: Text(loc.save),
            ),
          ],
        ),
      );
    },
  );
}

/// Pick a household recipe (search by name or ingredients).
/// [where] limits the choices; [title] defaults to "add recipe to the plan".
Future<Recipe?> showRecipePicker(
  BuildContext context,
  Household household, {
  String? title,
  bool Function(Recipe)? where,
  String? initialQuery,
}) {
  return showDialog<Recipe>(
    context: context,
    builder: (context) => _RecipePickerDialog(
      household: household,
      title: title,
      where: where,
      initialQuery: initialQuery,
    ),
  );
}

class _RecipePickerDialog extends StatefulWidget {
  final Household household;
  final String? title;
  final bool Function(Recipe)? where;
  final String? initialQuery;
  const _RecipePickerDialog({
    required this.household,
    this.title,
    this.where,
    this.initialQuery,
  });

  @override
  State<_RecipePickerDialog> createState() => _RecipePickerDialogState();
}

class _RecipePickerDialogState extends State<_RecipePickerDialog> {
  List<Recipe>? recipes;
  late String query = widget.initialQuery ?? '';

  @override
  void initState() {
    super.initState();
    TransactionHandler.getInstance()
        .runTransaction(TransactionRecipeGetRecipes(household: widget.household))
        .then((r) {
      if (mounted) {
        setState(() => recipes =
            widget.where == null ? r : r.where(widget.where!).toList());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final all = recipes ?? const <Recipe>[];
    final q = query.trim().toLowerCase();
    final shown = q.isEmpty
        ? all
        : withIngredientMatches(
            q,
            all.where((r) => r.name.toLowerCase().contains(q)).toList(),
            all,
          );

    return AlertDialog(
      title: Text(widget.title ?? loc.mealPlanAddRecipe),
      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      content: SizedBox(
        width: 480,
        height: 480,
        child: Column(
          children: [
            TextFormField(
              initialValue: query,
              autofocus: true,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: loc.recipeSearchHint,
              ),
              onChanged: (s) => setState(() => query = s),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: recipes == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (context, i) => ListTile(
                        title: Text(shown[i].name),
                        subtitle: shown[i].tags.isEmpty
                            ? null
                            : Text(
                                shown[i].tags.map((t) => t.name).join(', '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                        onTap: () => Navigator.of(context).pop(shown[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(loc.cancel),
        ),
      ],
    );
  }
}

/// Create or edit a note: title and shopping items with amounts.
/// Returns (title, items) or null when cancelled.
Future<(String, List<ItemWithDescription>)?> showNoteEditor(
  BuildContext context,
  Household household, {
  PlannerNote? note,
}) {
  return showDialog<(String, List<ItemWithDescription>)>(
    context: context,
    builder: (context) => _NoteEditorDialog(household: household, note: note),
  );
}

class _NoteEditorDialog extends StatefulWidget {
  final Household household;
  final PlannerNote? note;
  const _NoteEditorDialog({required this.household, this.note});

  @override
  State<_NoteEditorDialog> createState() => _NoteEditorDialogState();
}

class _NoteEditorDialogState extends State<_NoteEditorDialog> {
  late final TextEditingController title =
      TextEditingController(text: widget.note?.title ?? '');
  late List<ItemWithDescription> items = List.of(widget.note?.items ?? []);

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final valid = title.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(widget.note == null ? loc.mealPlanAddNote : loc.mealPlanEditNote),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.note?.fromCalendar ?? false)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(loc.mealPlanFromCalendarHint,
                      style: Theme.of(context).textTheme.bodySmall),
                ),
              TextField(
                controller: title,
                autofocus: widget.note == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: loc.name,
                  hintText: loc.mealPlanNoteHint,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              ItemAmountsField(
                household: widget.household,
                initialItems: items,
                onChanged: (v) => items = v,
              ),
              Text(
                loc.mealPlanNoteItemsHint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(loc.cancel),
        ),
        FilledButton(
          onPressed: valid
              ? () => Navigator.of(context).pop((title.text.trim(), items))
              : null,
          child: Text(loc.save),
        ),
      ],
    );
  }
}

/// Calendar sync settings: the secret iCal address and "not cooking" words.
Future<void> showCalendarSyncDialog(BuildContext context, MealPlanCubit cubit) {
  return showDialog(
    context: context,
    builder: (context) => _CalendarSyncDialog(cubit: cubit),
  );
}

class _CalendarSyncDialog extends StatefulWidget {
  final MealPlanCubit cubit;
  const _CalendarSyncDialog({required this.cubit});

  @override
  State<_CalendarSyncDialog> createState() => _CalendarSyncDialogState();
}

class _CalendarSyncDialogState extends State<_CalendarSyncDialog> {
  final url = TextEditingController();
  late final keywords = TextEditingController(
      text: widget.cubit.state.calendar.keywords.join(', '));
  bool busy = false;
  String? message;

  @override
  void dispose() {
    url.dispose();
    keywords.dispose();
    super.dispose();
  }

  List<String> get _keywords =>
      keywords.text.split(',').map((k) => k.trim()).where((k) => k.isNotEmpty).toList();

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      busy = true;
      message = null;
    });
    final result = await action();
    if (!mounted) return;
    setState(() {
      busy = false;
      message = result;
    });
  }

  String _errorText(CalendarFeedError e) {
    final loc = AppLocalizations.of(context)!;
    return switch (e) {
      CalendarFeedError.invalid => loc.calendarSyncInvalid,
      CalendarFeedError.forbidden => loc.calendarSyncForbidden,
      CalendarFeedError.failed => loc.calendarSyncFailed,
    };
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final status = widget.cubit.state.calendar;
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      title: Text(loc.calendarSyncTitle),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(loc.calendarSyncExplanation, style: textTheme.bodyMedium),
              const SizedBox(height: 8),
              Text(loc.calendarSyncHowTo, style: textTheme.bodySmall),
              const SizedBox(height: 16),
              if (status.configured)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    status.lastError == null
                        ? Icons.check_circle_rounded
                        : Icons.error_rounded,
                    color: status.lastError == null
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.error,
                  ),
                  title: Text(loc.calendarSyncConfigured),
                  subtitle: Text([
                    if (status.lastSync != null)
                      '${loc.calendarSyncLastSync}: '
                          '${DateFormat.MMMd().add_jm().format(status.lastSync!)}',
                    if (status.lastError != null) status.lastError!,
                  ].join('\n')),
                ),
              TextField(
                controller: url,
                decoration: InputDecoration(
                  labelText: loc.calendarSyncAddress,
                  hintText: status.configured
                      ? loc.calendarSyncAddressReplace
                      : 'https://calendar.google.com/calendar/ical/…/basic.ics',
                  helperText: loc.calendarSyncAddressPrivacy,
                  helperMaxLines: 3,
                ),
                keyboardType: TextInputType.url,
                autocorrect: false,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: keywords,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: loc.calendarSyncKeywords,
                  helperText: loc.calendarSyncKeywordsHelp,
                  helperMaxLines: 3,
                ),
              ),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    message!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
      ),
      actions: [
        if (status.configured)
          TextButton(
            onPressed: busy
                ? null
                : () => _run(() async {
                      await widget.cubit.removeCalendar();
                      return null;
                    }),
            child: Text(loc.calendarSyncRemove),
          ),
        if (status.configured)
          TextButton(
            onPressed: busy
                ? null
                : () => _run(() async {
                      await widget.cubit.syncCalendar();
                      return widget.cubit.state.calendar.lastError;
                    }),
            child: Text(loc.calendarSyncNow),
          ),
        FilledButton(
          onPressed: busy
              ? null
              : () => _run(() async {
                    if (!status.configured && url.text.trim().isEmpty) {
                      return loc.calendarSyncInvalid;
                    }
                    final error = await widget.cubit.setCalendar(
                      url: url.text.trim().isEmpty ? null : url.text.trim(),
                      keywords: _keywords,
                    );
                    if (error != null) return _errorText(error);
                    url.clear();
                    return widget.cubit.state.calendar.lastError;
                  }),
          child: Text(loc.calendarSyncSave),
        ),
      ],
    );
  }
}
