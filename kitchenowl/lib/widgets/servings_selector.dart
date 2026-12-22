// KitchenOwlPlus: servings stepper that also offers half a serving.
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/kitchenowl.dart';

/// Servings picker: ½, 1, 2, 3, …
///
/// Stepping down from 1 selects ½ (via [setHalf]); stepping up from ½ goes
/// back to 1. Whole servings are reported through [setValue].
class ServingsSelector extends StatelessWidget {
  /// Selected whole servings (ignored while [half] is true).
  final int value;

  /// Whether ½ serving is selected.
  final bool half;

  /// The recipe's own servings; shows a reset button when different.
  final int defaultValue;
  final void Function(int) setValue;
  final VoidCallback setHalf;

  const ServingsSelector({
    super.key,
    required this.value,
    required this.half,
    required this.defaultValue,
    required this.setValue,
    required this.setHalf,
  });

  @override
  Widget build(BuildContext context) {
    final isDefault = !half && value == defaultValue;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (!isDefault)
          IconButton(
            onPressed: () => setValue(defaultValue),
            icon: const Icon(Icons.restart_alt_rounded),
            tooltip: AppLocalizations.of(context)!.reset,
          ),
        IconButton(
          onPressed: half
              ? null
              : value <= 1
                  ? setHalf
                  : () => setValue(value - 1),
          icon: const Icon(Icons.remove),
        ),
        Text(
          half ? '½' : value.toString(),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        IconButton(
          onPressed: () => setValue(half ? 1 : value + 1),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
