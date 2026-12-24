import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/shoppinglist.dart';

void main() {
  const milk = ShoppinglistItem(id: 1, name: 'Milk');
  const eggs = ShoppinglistItem(id: 2, name: 'Eggs');
  const list = ShoppingList(
    id: 1,
    name: 'Groceries',
    items: [milk, eggs],
    recentItems: [
      ItemWithDescription(id: 2, name: 'Eggs'),
      ItemWithDescription(id: 3, name: 'Tea'),
    ],
  );

  test('cleared items become recent items, without duplicates', () {
    final cleared = list.withItemsRemoved(list.items);
    expect(cleared.items, isEmpty);
    expect(cleared.recentItems.map((e) => e.name), ['Milk', 'Eggs', 'Tea']);
  });

  test('an item added after the clear was asked for stays', () {
    expect(list.withItemsRemoved([milk]).items, [eggs]);
  });
}
