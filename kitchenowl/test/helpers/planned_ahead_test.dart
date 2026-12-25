import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/planned_ahead.dart';
import 'package:kitchenowl/models/recipe.dart';

void main() {
  final now = DateTime(2026, 12, 25, 22, 30);
  bool ahead(List<DateTime> days, {bool planned = true}) => Recipe(
    isPlanned: planned,
    plannedCookingDates: days.toSet(),
  ).isPlannedAhead(now);

  test('today, later and undated count, past days do not', () {
    expect(ahead([DateTime.utc(2026, 12, 25)]), isTrue);
    expect(ahead([DateTime.utc(2027, 1, 2)]), isTrue);
    expect(ahead([]), isTrue);
    expect(ahead([DateTime.utc(2026, 12, 24)]), isFalse);
    expect(
      ahead([DateTime.utc(2026, 12, 24), DateTime.utc(2026, 12, 26)]),
      isTrue,
    );
    expect(ahead([], planned: false), isFalse);
  });
}
