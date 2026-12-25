// KitchenOwlPlus: name, icon, amount and prep of an imported ingredient in one place.
import 'dart:async';

import 'package:collection/collection.dart';
import 'package:kitchenowl/helpers/item_name.dart';
import 'package:kitchenowl/item_icons.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/recipe_scrape.dart';
import 'package:kitchenowl/pages/icon_selection_page.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/widgets/amount_chips.dart';
import 'package:kitchenowl/widgets/recipe_item_details_editor.dart';
import 'package:material_ui/material_ui.dart';

/// Where [IngredientEditPage] finds and saves the household's ingredients.
class IngredientStore {
  final Household household;
  const IngredientStore(this.household);

  Future<List<Item>> search(String name) async =>
      await ApiService.getInstance().searchItem(household, name) ?? const [];

  Future<Item?> create(Item item) =>
      ApiService.getInstance().createItem(household, item);

  Future<bool> update(Item item) => ApiService.getInstance().updateItem(item);
}

/// Edits the ingredient for one imported [line] and pops with the result.
///
/// The name decides which household ingredient is used: an existing one, or a
/// new one that is saved right away so it can be picked again later. The icon
/// belongs to that ingredient; amount, prep and optional to this recipe.
class IngredientEditPage extends StatefulWidget {
  final Household household;

  /// The recipe line; empty for an ingredient the user adds.
  final String line;

  /// The ingredient chosen so far; null to start from [parsed].
  final RecipeItem? item;
  final ParsedIngredient? parsed;
  final String? prep;
  final IngredientStore? store;

  /// Shows a button to remove the ingredient from its recipe.
  final VoidCallback? onRemove;

  const IngredientEditPage({
    super.key,
    required this.household,
    this.line = '',
    this.item,
    this.parsed,
    this.prep,
    this.store,
    this.onRemove,
  });

  @override
  State<IngredientEditPage> createState() => _IngredientEditPageState();
}

class _IngredientEditPageState extends State<IngredientEditPage> {
  late final store = widget.store ?? IngredientStore(widget.household);
  late final TextEditingController nameController;
  late final TextEditingController amountController;
  late final TextEditingController prepController;
  late bool optional = widget.item?.optional ?? false;

  List<Item> results = const [];

  /// The household ingredient with the entered name; null for a new one.
  Item? match;

  /// Set once the user picked (or removed) an icon.
  Nullable<String>? pickedIcon;

  Timer? _debounce;
  int _searches = 0;

  String get name => nameController.text.trim();
  String? get icon => pickedIcon != null ? pickedIcon!.value : match?.icon;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    var start = item?.name ?? widget.parsed?.name ?? '';
    if (start.isEmpty) start = widget.line;
    nameController = TextEditingController(
      text: start.isEmpty ? '' : start[0].toUpperCase() + start.substring(1),
    );
    amountController = TextEditingController(
      text: item?.description ?? widget.parsed?.amount ?? '',
    );
    prepController = TextEditingController(
      text: item != null ? item.prep ?? '' : widget.prep ?? '',
    );
    if (item?.id != null) match = item!.toItem();
    // An ingredient that isn't saved yet can already have an icon
    if (item != null && item.id == null && item.icon != null) {
      pickedIcon = Nullable(item.icon);
    }
    _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    nameController.dispose();
    amountController.dispose();
    prepController.dispose();
    super.dispose();
  }

  bool _isNamed(Item item) =>
      normalizeItemName(item.name) == normalizeItemName(name);

  void _onNameChanged(String _) {
    setState(() {
      match = results.firstWhereOrNull(_isNamed);
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _search);
  }

  Future<void> _search() async {
    final search = ++_searches;
    final found = name.isEmpty ? const <Item>[] : await store.search(name);
    if (!mounted || search != _searches) return; // outdated
    setState(() {
      results = found;
      match =
          found.firstWhereOrNull(_isNamed) ??
          (match != null && _isNamed(match!) ? match : null);
    });
  }

  void _use(Item item) {
    _debounce?.cancel();
    _searches++; // drop a search still running for the old name
    setState(() {
      nameController.text = item.name;
      match = item;
      pickedIcon = null;
    });
  }

  Future<void> _pickIcon() async {
    final picked = await Navigator.of(context).push<Nullable<String?>>(
      MaterialPageRoute(
        builder: (context) => IconSelectionPage(oldIcon: icon, name: name),
      ),
    );
    if (picked != null && mounted) {
      setState(() => pickedIcon = Nullable(picked.value));
    }
  }

  void _setAmount(String amount) => setState(() {
    amountController.value = TextEditingValue(
      text: amount,
      selection: TextSelection.collapsed(offset: amount.length),
    );
  });

  Future<void> _save() async {
    // The name may have changed since the last search finished
    _debounce?.cancel();
    if (match == null) await _search();
    if (!mounted) return;

    Item? saved = match;
    if (saved == null) {
      saved = await store.create(Item(name: name, icon: icon));
    } else if (icon != saved.icon) {
      saved = saved.copyWith(icon: Nullable(icon));
      if (!await store.update(saved)) saved = null;
    }
    if (!mounted) return;
    if (saved == null) {
      showSnackbar(
        context: context,
        content: Text(AppLocalizations.of(context)!.ingredientSaveFailed),
      );
      return;
    }
    final prep = prepController.text.trim();
    Navigator.of(context).pop(
      RecipeItem.fromItem(
        item: saved.runtimeType == Item ? saved : Item.fromItem(item: saved),
        description: amountController.text.trim(),
        optional: optional,
      ).copyWith(
        originalText: Nullable(widget.item?.originalText),
        prep: Nullable(prep.isEmpty ? null : prep),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
    );
    final iconData = ItemIcons.get(Item(name: name, icon: icon));
    final others = results
        .where((e) => match == null || e.id != match!.id)
        .take(6);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.line.isNotEmpty
              ? widget.line
              : widget.item?.name ?? loc.ingredientAdd,
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: nameController,
                            autofocus: name.isEmpty,
                            onChanged: _onNameChanged,
                            maxLength: 128,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              border: border,
                              labelText: loc.name,
                              counterText: '',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        IconButton.filledTonal(
                          onPressed: _pickIcon,
                          tooltip: loc.ingredientChooseIcon,
                          iconSize: 32,
                          icon: Icon(
                            iconData ?? Icons.add_photo_alternate_outlined,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      match != null
                          ? loc.ingredientExisting(match!.name)
                          : name.isEmpty
                          ? ''
                          : loc.ingredientNew,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (others.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final item in others)
                              ActionChip(
                                avatar: ItemIcons.get(item) != null
                                    ? Icon(ItemIcons.get(item))
                                    : null,
                                label: Text(item.name),
                                onPressed: () => _use(item),
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: amountController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        border: border,
                        labelText: loc.mealPlanItemAmount,
                      ),
                    ),
                    const SizedBox(height: 8),
                    AmountChips(
                      amount: amountController.text,
                      onChanged: _setAmount,
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
              RecipeItemDetailsEditor(
                originalText: widget.line,
                prepController: prepController,
                onPrepChanged: (_) {},
              ),
              SwitchListTile(
                title: Text(loc.optional),
                value: optional,
                onChanged: (v) => setState(() => optional = v),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: LoadingFilledButton(
                  onPressed: name.isEmpty ? null : _save,
                  child: Text(loc.save),
                ),
              ),
              if (widget.onRemove != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(loc.ingredientRemove),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onRemove!();
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
