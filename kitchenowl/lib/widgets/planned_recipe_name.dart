// KitchenOwlPlus: a recipe's name, with a calendar icon if it's planned ahead.
import 'package:kitchenowl/helpers/planned_ahead.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:material_ui/material_ui.dart';

class PlannedRecipeName extends StatelessWidget {
  final Recipe recipe;
  final int? maxLines;
  final TextStyle? style;

  const PlannedRecipeName({
    super.key,
    required this.recipe,
    this.maxLines,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    final name = Text(
      recipe.name,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: style,
    );
    if (!recipe.isPlannedAhead()) return name;
    return Row(
      children: [
        Flexible(child: name),
        const SizedBox(width: 8),
        Tooltip(
          message: AppLocalizations.of(context)!.recipePlanned,
          child: Icon(
            Icons.event_rounded,
            size: 18,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      ],
    );
  }
}
