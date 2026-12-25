// KitchenOwlPlus: is a recipe still to be cooked, or only planned in the past?
import 'package:kitchenowl/models/recipe.dart';

extension PlannedAhead on Recipe {
  /// Planned for today, a later day, or without a day. Plans stay in the
  /// planner after their day, so [isPlanned] alone is also true for past ones.
  bool isPlannedAhead([DateTime? now]) {
    if (!isPlanned) return false;
    if (plannedCookingDates.isEmpty) return true;
    final n = now ?? DateTime.now();
    // Cooking dates are calendar days, stored in UTC
    final today = DateTime.utc(n.year, n.month, n.day);
    return plannedCookingDates.any((d) => !d.isBefore(today));
  }
}
