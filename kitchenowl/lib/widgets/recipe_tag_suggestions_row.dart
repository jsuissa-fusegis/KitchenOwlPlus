// KitchenOwlPlus: suggested tags under the recipe editor's tag list.
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/cubits/recipe_add_update_cubit.dart';
import 'package:kitchenowl/helpers/recipe_tag_suggestions.dart';
import 'package:kitchenowl/kitchenowl.dart';

/// Chips for tags suggested from the recipe's name and ingredients. Tapping
/// one applies it, reusing an existing household tag with the same name
/// (any case) or creating it. Hidden when there is nothing to suggest.
class RecipeTagSuggestionsRow extends StatelessWidget {
  final AddUpdateRecipeCubit cubit;

  const RecipeTagSuggestionsRow({super.key, required this.cubit});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AddUpdateRecipeCubit, AddUpdateRecipeState>(
      bloc: cubit,
      buildWhen: (previous, current) =>
          previous.name != current.name ||
          !listEquals(previous.items, current.items) ||
          !setEquals(previous.selectedTags, current.selectedTags),
      builder: (context, state) {
        final suggestions = suggestTags(
          name: state.name,
          ingredients: state.items
              .where((i) => !i.optional)
              .map((i) => [i.name, i.originalText ?? ''].join(' | ')),
          existingTags: state.selectedTags.map((t) => t.name),
        );
        if (suggestions.isEmpty) return const SizedBox();

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Wrap(
            spacing: 5,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${AppLocalizations.of(context)!.suggestedTags}:',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              for (final name in suggestions)
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 18),
                  label: Text(name),
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    final existing = state.tags.firstWhereOrNull(
                        (t) => t.name.toLowerCase() == name.toLowerCase());
                    if (existing != null) {
                      cubit.selectTag(existing, true);
                    } else {
                      cubit.addTag(name);
                    }
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}
