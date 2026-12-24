// KitchenOwlPlus: "Prep" list on the recipe page.
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/widgets/chef_knife_icon.dart';

/// One prep line, e.g. "garlic, 3 cloves: minced" (or "garlic: minced"
/// without an amount). Null when the ingredient has no prep note.
///
/// Uses the parser's words as-is rather than rewriting them into commands
/// ("Mince the garlic"), which would go wrong on unusual phrasings.
String? prepLine(RecipeItem item) {
  final prep = item.prep?.trim() ?? '';
  if (prep.isEmpty) return null;
  final amount = item.description.trim();
  return amount.isEmpty ? '${item.name}: $prep' : '${item.name}, $amount: $prep';
}

/// Lists every ingredient that has a prep note, using the (scaled) amounts
/// from [items]. Renders nothing when no ingredient has one.
class SliverRecipePrepList extends StatelessWidget {
  final List<RecipeItem> items;

  const SliverRecipePrepList({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final lines = items.map(prepLine).nonNulls.toList();
    if (lines.isEmpty) return const SliverToBoxAdapter();

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
          Text(
            '${AppLocalizations.of(context)!.recipePrep}:',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(right: 8, top: 2),
                    child: ChefKnifeIcon(size: 18),
                  ),
                  Expanded(child: SelectableText(line)),
                ],
              ),
            ),
        ]),
      ),
    );
  }
}
