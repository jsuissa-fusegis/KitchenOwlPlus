// KitchenOwlPlus: category icon (leading emoji) handling.
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/widgets/category_name_dialog.dart';

void main() {
  test("splits a leading emoji from the name", () {
    expect(splitCategoryName("❄️ Freezer"), ("❄️", "Freezer"));
    expect(splitCategoryName("🍞 Baked goods"), ("🍞", "Baked goods"));
  });

  test("names without an icon are kept whole", () {
    expect(splitCategoryName("Freezer"), (null, "Freezer"));
    expect(splitCategoryName("7 Eleven snacks"), (null, "7 Eleven snacks"));
    expect(splitCategoryName("  Spices  "), (null, "Spices"));
  });

  test("joins icon and name", () {
    expect(joinCategoryName("🥦", " Produce "), "🥦 Produce");
    expect(joinCategoryName(null, "Produce"), "Produce");
    expect(joinCategoryName("", "Produce"), "Produce");
  });

  test("round trip", () {
    final (emoji, name) = splitCategoryName("🧀 Cheese counter");
    expect(joinCategoryName(emoji, name), "🧀 Cheese counter");
  });
}
