// KitchenOwlPlus: week calendar for the meal planner.
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/cubits/meal_plan_cubit.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/linked_recipe.dart';
import 'package:kitchenowl/models/meal_plan.dart';
import 'package:kitchenowl/models/planner.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_builder_dialog.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_plan_dialogs.dart';

/// Width from which the week is shown as 7 columns instead of a list.
const _columnsBreakpoint = 1050.0;

/// Week calendar (Sunday first) plus a "Not scheduled" tray.
///
/// Entries can be dragged onto another day or meal (long press on touch
/// screens), or moved with "Move to…" in their menu.
class SliverMealPlanWeek extends StatefulWidget {
  final MealPlanCubit cubit;
  final List<RecipePlan> plans;
  final void Function(RecipePlan plan) openRecipe;

  /// Offer one entry's ingredients for the shopping list; null without a list.
  final void Function(RecipePlan plan)? shopFor;

  const SliverMealPlanWeek({
    super.key,
    required this.cubit,
    required this.plans,
    required this.openRecipe,
    this.shopFor,
  });

  @override
  State<SliverMealPlanWeek> createState() => _SliverMealPlanWeekState();
}

class _SliverMealPlanWeekState extends State<SliverMealPlanWeek> {
  /// True while an entry is dragged: every day then shows all meal targets.
  final ValueNotifier<bool> dragging = ValueNotifier(false);

  @override
  void dispose() {
    dragging.dispose();
    super.dispose();
  }

  MealPlanCubit get cubit => widget.cubit;

  Future<void> _move(PlanEntry entry, DateTime? day, MealSlot? meal) async {
    if (dayOf(entry.day) == dayOf(day) && entry.meal == meal) return;
    final result = await cubit.move(entry, day, meal);
    if (!mounted || result == MoveResult.done) return;
    final loc = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(result == MoveResult.alreadyPlannedThatDay
          ? loc.mealPlanAlreadyPlanned
          : loc.mealPlanMoveFailed),
    ));
  }

  Future<void> _add(DateTime? day) async {
    final choice = await showAddToDaySheet(context, day);
    if (choice == null || !mounted) return;
    final (kind, meal) = choice;
    switch (kind) {
      case AddKind.recipe:
        final Recipe? recipe = await showRecipePicker(context, cubit.household);
        if (recipe == null) return;
        await cubit.addRecipe(recipe, day, meal);
      case AddKind.meal:
        final newMeal = await showMealBuilder(context, cubit.household);
        if (newMeal == null) return;
        final saved = await cubit.addMeal(newMeal, day, meal);
        if (saved || !mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(AppLocalizations.of(context)!.mealPlanSaveFailed),
        ));
      case AddKind.note:
        final res = await showNoteEditor(context, cubit.household);
        if (res == null) return;
        await cubit.addNote(title: res.$1, day: day, meal: meal, items: res.$2);
    }
  }

  Future<void> _menu(PlanEntry entry, _EntryAction action) async {
    switch (action) {
      case _EntryAction.moveTo:
        final target =
            await showMoveToDialog(context, day: entry.day, meal: entry.meal);
        if (target != null) await _move(entry, target.day, target.meal);
      case _EntryAction.shop:
        widget.shopFor?.call(switch (entry) {
          RecipePlanEntry(:final plan) => plan,
          NoteEntry(:final note) => note.toRecipePlan(),
        });
      case _EntryAction.servings:
        if (entry is! RecipePlanEntry) return;
        final current = entry.plan.displayServings ??
            entry.plan.recipe.baseYields.toDouble();
        final value = await showServingsDialog(context, current);
        if (value != null) await cubit.setServings(entry.plan, value);
      case _EntryAction.edit:
        if (entry is! NoteEntry) return;
        final res = await showNoteEditor(context, cubit.household, note: entry.note);
        if (res != null) {
          await cubit.updateNote(entry.note, title: res.$1, items: res.$2);
        }
      case _EntryAction.remove:
        switch (entry) {
          case RecipePlanEntry(:final plan):
            await cubit.removeRecipe(plan);
          case NoteEntry(:final note):
            await cubit.deleteNote(note);
        }
    }
  }

  void _open(PlanEntry entry) {
    switch (entry) {
      case RecipePlanEntry(:final plan):
        widget.openRecipe(plan);
      case NoteEntry():
        _menu(entry, _EntryAction.edit);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MealPlanCubit, MealPlanState>(
      bloc: cubit,
      builder: (context, state) => SliverLayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.crossAxisExtent >= _columnsBreakpoint;
          final today = dayOf(DateTime.now())!;
          final unscheduled = state.entriesOn(null, widget.plans);

          Widget dayView(DateTime day) => _DayView(
                day: day,
                isToday: day == today,
                isPast: day.isBefore(today),
                entries: state.entriesOn(day, widget.plans),
                dragging: dragging,
                compact: wide,
                onAdd: () => _add(day),
                onDrop: _move,
                onOpen: _open,
                onMenu: _menu,
              );

          return SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _WeekHeader(cubit: cubit, weekStart: state.weekStart),
                const SizedBox(height: 8),
                _DayView(
                  day: null,
                  isToday: false,
                  isPast: false,
                  entries: unscheduled,
                  dragging: dragging,
                  compact: false,
                  horizontal: true,
                  onAdd: () => _add(null),
                  onDrop: _move,
                  onOpen: _open,
                  onMenu: _menu,
                ),
                const SizedBox(height: 8),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final day in state.days) Expanded(child: dayView(day)),
                    ],
                  )
                else
                  for (final day in state.days) dayView(day),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _WeekHeader extends StatelessWidget {
  final MealPlanCubit cubit;
  final DateTime weekStart;

  const _WeekHeader({required this.cubit, required this.weekStart});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final end = weekStart.add(const Duration(days: 6));
    final sameMonth = weekStart.month == end.month;
    final range = sameMonth
        ? '${DateFormat.MMMd().format(weekStart)} – ${DateFormat.d().format(end)}'
        : '${DateFormat.MMMd().format(weekStart)} – ${DateFormat.MMMd().format(end)}';
    final isThisWeek = weekStart == weekStartOf(DateTime.now());

    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left_rounded),
          tooltip: loc.mealPlanPreviousWeek,
          onPressed: cubit.previousWeek,
        ),
        Expanded(
          child: Text(
            range,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (!isThisWeek)
          TextButton(
            onPressed: () => cubit.showWeek(DateTime.now()),
            child: Text(loc.mealPlanThisWeek),
          ),
        IconButton(
          icon: const Icon(Icons.chevron_right_rounded),
          tooltip: loc.mealPlanNextWeek,
          onPressed: cubit.nextWeek,
        ),
      ],
    );
  }
}

enum _EntryAction { shop, moveTo, servings, edit, remove }

/// One day (or the "Not scheduled" tray when [day] is null).
class _DayView extends StatelessWidget {
  final DateTime? day;
  final bool isToday;
  final bool isPast;
  final List<PlanEntry> entries;
  final ValueNotifier<bool> dragging;

  /// Narrow column in the 7-column layout.
  final bool compact;

  /// Lay entries out side by side (the tray).
  final bool horizontal;
  final VoidCallback onAdd;
  final Future<void> Function(PlanEntry, DateTime?, MealSlot?) onDrop;
  final void Function(PlanEntry) onOpen;
  final void Function(PlanEntry, _EntryAction) onMenu;

  const _DayView({
    required this.day,
    required this.isToday,
    required this.isPast,
    required this.entries,
    required this.dragging,
    required this.compact,
    this.horizontal = false,
    required this.onAdd,
    required this.onDrop,
    required this.onOpen,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final title = day == null
        ? loc.mealPlanUnscheduled
        : compact
            ? DateFormat.E().format(day!)
            : DateFormat.MMMEd().format(day!);

    return Card(
      margin: const EdgeInsets.all(3),
      color: isToday ? scheme.secondaryContainer : null,
      child: Opacity(
        opacity: isPast ? 0.7 : 1,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(
                          text: title,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        if (compact && day != null)
                          TextSpan(
                            text: '  ${DateFormat.d().format(day!)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ]),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_rounded),
                    visualDensity: VisualDensity.compact,
                    tooltip: loc.add,
                    onPressed: onAdd,
                  ),
                ],
              ),
              ValueListenableBuilder<bool>(
                valueListenable: dragging,
                builder: (context, isDragging, _) {
                  // Meals shown: those with entries, or all while dragging
                  // (so there's somewhere to drop).
                  final meals = <MealSlot?>[
                    null,
                    ...MealSlot.values.where(
                        (m) => isDragging || entries.any((e) => e.meal == m)),
                  ];
                  if (horizontal) {
                    return _MealZone(
                      day: day,
                      meal: null,
                      reserveSpace: true,
                      showLabel: false,
                      entries: entries,
                      horizontal: true,
                      dragging: dragging,
                      onDrop: onDrop,
                      onOpen: onOpen,
                      onMenu: onMenu,
                      emptyHint: loc.mealPlanUnscheduledHint,
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final meal in meals)
                        _MealZone(
                          day: day,
                          meal: meal,
                          // An empty "any time" area only while dragging or
                          // on an empty day (somewhere to drop).
                          reserveSpace: isDragging || entries.isEmpty,
                          showLabel: meal != null || isDragging,
                          entries: entries.where((e) => e.meal == meal).toList(),
                          dragging: dragging,
                          onDrop: onDrop,
                          onOpen: onOpen,
                          onMenu: onMenu,
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Entries of one meal on one day; also the drop target for that meal.
class _MealZone extends StatelessWidget {
  final DateTime? day;
  final MealSlot? meal;
  final bool showLabel;
  final bool reserveSpace;
  final List<PlanEntry> entries;
  final bool horizontal;
  final ValueNotifier<bool> dragging;
  final Future<void> Function(PlanEntry, DateTime?, MealSlot?) onDrop;
  final void Function(PlanEntry) onOpen;
  final void Function(PlanEntry, _EntryAction) onMenu;
  final String? emptyHint;

  const _MealZone({
    required this.day,
    required this.meal,
    required this.showLabel,
    required this.reserveSpace,
    required this.entries,
    this.horizontal = false,
    required this.dragging,
    required this.onDrop,
    required this.onOpen,
    required this.onMenu,
    this.emptyHint,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DragTarget<PlanEntry>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onDrop(details.data, day, meal),
      builder: (context, candidates, _) {
        final hovering = candidates.isNotEmpty;
        final cards = [
          for (final entry in entries)
            _DraggableEntry(
              entry: entry,
              dragging: dragging,
              width: horizontal ? 200 : null,
              onOpen: onOpen,
              onMenu: onMenu,
            ),
        ];
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          margin: const EdgeInsets.only(top: 4, right: 4),
          padding: const EdgeInsets.all(2),
          constraints: BoxConstraints(
              minHeight: entries.isEmpty && reserveSpace ? 32 : 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: hovering ? scheme.primaryContainer : null,
            border: dragging.value
                ? Border.all(color: scheme.outlineVariant)
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showLabel)
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 2, 2, 2),
                  child: Row(
                    children: [
                      Icon(mealIcon(meal), size: 14, color: scheme.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          mealName(context, meal),
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ),
              if (horizontal)
                Wrap(spacing: 4, runSpacing: 4, children: cards)
              else
                ...cards,
              if (entries.isEmpty && emptyHint != null && !dragging.value)
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: Text(emptyHint!,
                      style: Theme.of(context).textTheme.bodySmall),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _DraggableEntry extends StatelessWidget {
  final PlanEntry entry;
  final ValueNotifier<bool> dragging;
  final double? width;
  final void Function(PlanEntry) onOpen;
  final void Function(PlanEntry, _EntryAction) onMenu;

  const _DraggableEntry({
    required this.entry,
    required this.dragging,
    this.width,
    required this.onOpen,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final card = _EntryCard(entry: entry, onOpen: onOpen, onMenu: onMenu);
    final feedback = Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(width: 200, child: _EntryCard(entry: entry)),
    );
    final child = SizedBox(width: width, child: card);
    final ghost = Opacity(opacity: 0.35, child: child);

    // Mouse: drag right away. Touch: long press, so scrolling still works.
    final touch = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    void start() => dragging.value = true;
    void end() => dragging.value = false;

    return touch
        ? LongPressDraggable<PlanEntry>(
            data: entry,
            feedback: feedback,
            childWhenDragging: ghost,
            onDragStarted: start,
            onDragEnd: (_) => end(),
            onDraggableCanceled: (_, __) => end(),
            child: child,
          )
        : Draggable<PlanEntry>(
            data: entry,
            feedback: feedback,
            childWhenDragging: ghost,
            onDragStarted: start,
            onDragEnd: (_) => end(),
            onDraggableCanceled: (_, __) => end(),
            child: child,
          );
  }
}

class _EntryCard extends StatelessWidget {
  final PlanEntry entry;
  final void Function(PlanEntry)? onOpen;
  final void Function(PlanEntry, _EntryAction)? onMenu;

  const _EntryCard({required this.entry, this.onOpen, this.onMenu});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final (icon, subtitle, color) = switch (entry) {
      RecipePlanEntry(:final plan) => (
          Icons.receipt_long_rounded,
          plan.displayServings == null
              ? null
              : '${formatServings(plan.displayServings!)} ${loc.yields.toLowerCase()}',
          scheme.primaryContainer,
        ),
      NoteEntry(:final note) => (
          note.fromCalendar ? Icons.event_rounded : Icons.sticky_note_2_rounded,
          note.items.isEmpty
              ? null
              : note.items.map((i) => i.name).join(', '),
          note.fromCalendar
              ? scheme.tertiaryContainer
              : scheme.surfaceContainerHighest,
        ),
    };

    final makeFirst = switch (entry) {
      RecipePlanEntry(:final plan) => plan.recipe.makeFirst,
      NoteEntry() => const <String>[],
    };

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 2),
      color: color,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onOpen == null ? null : () => onOpen!(entry),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 0, 6),
          child: Row(
            children: [
              Icon(icon, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    if (makeFirst.isNotEmpty)
                      Text(
                        '${loc.linkedRecipesMakeFirst}: ${makeFirst.join(', ')}',
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              if (onMenu != null)
                PopupMenuButton<_EntryAction>(
                  icon: const Icon(Icons.more_vert_rounded, size: 18),
                  padding: EdgeInsets.zero,
                  tooltip: loc.more,
                  onSelected: (a) => onMenu!(entry, a),
                  itemBuilder: (context) => [
                    if (switch (entry) {
                      RecipePlanEntry(:final plan) =>
                        plan.recipe.items.isNotEmpty ||
                            plan.recipe.links.isNotEmpty,
                      NoteEntry(:final note) => note.items.isNotEmpty,
                    })
                      PopupMenuItem(
                        value: _EntryAction.shop,
                        child: Text(loc.mealPlanShop),
                      ),
                    PopupMenuItem(
                      value: _EntryAction.moveTo,
                      child: Text(loc.mealPlanMoveTo),
                    ),
                    if (entry is RecipePlanEntry)
                      PopupMenuItem(
                        value: _EntryAction.servings,
                        child: Text(loc.yields),
                      ),
                    if (entry is NoteEntry)
                      PopupMenuItem(
                        value: _EntryAction.edit,
                        child: Text(loc.edit),
                      ),
                    PopupMenuItem(
                      value: _EntryAction.remove,
                      child: Text(loc.remove),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
