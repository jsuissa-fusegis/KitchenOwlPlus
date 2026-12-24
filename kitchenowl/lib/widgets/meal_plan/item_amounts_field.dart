// KitchenOwlPlus: items with amounts, for planner notes and meals.
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/pages/item_search_page.dart';
import 'package:material_ui/material_ui.dart';

/// Pick items and type an amount for each.
class ItemAmountsField extends StatefulWidget {
  final Household household;
  final List<ItemWithDescription> initialItems;
  final ValueChanged<List<ItemWithDescription>> onChanged;

  const ItemAmountsField({
    super.key,
    required this.household,
    this.initialItems = const [],
    required this.onChanged,
  });

  @override
  State<ItemAmountsField> createState() => _ItemAmountsFieldState();
}

class _ItemAmountsFieldState extends State<ItemAmountsField> {
  late List<ItemWithDescription> items = List.of(widget.initialItems);
  final Map<String, TextEditingController> amounts = {};

  TextEditingController _amount(ItemWithDescription item) =>
      amounts.putIfAbsent(
        item.name,
        () => TextEditingController(text: item.description),
      );

  @override
  void dispose() {
    for (final c in amounts.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _notify() => widget.onChanged([
    for (final i in items) i.copyWith(description: _amount(i).text.trim()),
  ]);

  Future<void> _pick() async {
    final picked = await Navigator.of(context, rootNavigator: true)
        .push<List<Item>>(
          MaterialPageRoute(
            builder: (context) => ItemSearchPage(
              household: widget.household,
              title: AppLocalizations.of(context)!.itemsAdd,
              selectedItems: items,
            ),
          ),
        );
    if (picked == null || !mounted) return;
    setState(() {
      items = [
        for (final i in picked)
          i is ItemWithDescription
              ? i
              : ItemWithDescription.fromItem(item: i, description: ''),
      ];
    });
    _notify();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(flex: 3, child: Text(item.name)),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _amount(item),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: loc.mealPlanItemAmount,
                    ),
                    onChanged: (_) => _notify(),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: loc.remove,
                  onPressed: () {
                    setState(() => items.remove(item));
                    _notify();
                  },
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add_shopping_cart_rounded),
            label: Text(loc.itemsAdd),
            onPressed: _pick,
          ),
        ),
      ],
    );
  }
}
