import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/cubits/settings_cubit.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/recipe_scrape.dart';
import 'package:kitchenowl/pages/ingredient_edit_page.dart';
import 'package:kitchenowl/widgets/shopping_item.dart';

class StringItemMatch extends StatelessWidget {
  final Household household;
  final String string;
  final RecipeItem? item;
  final void Function(RecipeItem?) itemSelected;
  final bool optional;

  /// KitchenOwlPlus: the ingredient after editing it.
  final ValueChanged<RecipeItem> onEdited;

  /// KitchenOwlPlus: read from the line, to fill in a new ingredient.
  final ParsedIngredient? parsed;
  final String? prep;

  /// KitchenOwlPlus: extra control under the ingredient.
  final Widget? footer;

  StringItemMatch({
    super.key,
    required this.household,
    required this.itemSelected,
    required this.onEdited,
    this.parsed,
    this.prep,
    required this.string,
    this.item,
    this.footer,
  }) : optional = item?.optional ?? false;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: 1 /
          DynamicStyling.itemCrossAxisCount(
            MediaQuery.sizeOf(context).width - 32,
            context.read<SettingsCubit>().state.gridSize,
          ),
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 50,
            child: ListTile(
              title: Text(
                string,
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
              contentPadding: const EdgeInsets.only(left: 0, right: 0),
              horizontalTitleGap: 0,
              trailing: item != null
                  ? IconButton(
                      onPressed: () => itemSelected(null),
                      tooltip: AppLocalizations.of(context)!.remove,
                      icon: const Icon(Icons.close),
                    )
                  : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: AspectRatio(
              aspectRatio: 1,
              child: item != null
                  ? ShoppingItemWidget(
                      item: item!,
                      selected: true,
                      onPressed: (_) => _edit(context),
                      onLongPressed: (_) => _edit(context),
                    )
                  : Center(
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: OutlinedButton(
                          style: const ButtonStyle(
                            padding: WidgetStatePropertyAll(EdgeInsets.zero),
                          ),
                          onPressed: () => _edit(context),
                          child: const Icon(Icons.add),
                        ),
                      ),
                    ),
            ),
          ),
          if (item != null)
            Row(
              children: [
                Expanded(
                  child: Text(AppLocalizations.of(context)!.optional),
                ),
                KitchenOwlSwitch(
                  value: optional,
                  onChanged: _setOptional,
                ),
              ],
            ),
          if (item == null) const SizedBox(height: 40),
          if (footer != null) footer!,
        ],
      ),
    );
  }

  // KitchenOwlPlus: everything about the ingredient on one page (was: pick an
  // item, then long press it to edit the amount, icon, ...)
  Future<void> _edit(BuildContext context) async {
    final edited = await Navigator.of(context, rootNavigator: true)
        .push<RecipeItem>(MaterialPageRoute(
      builder: (context) => IngredientEditPage(
        household: household,
        line: string,
        item: item,
        parsed: parsed,
        prep: prep,
      ),
    ));
    if (edited != null) onEdited(edited);
  }

  void _setOptional(bool value) {
    itemSelected(item!.copyWith(optional: value));
  }
}
