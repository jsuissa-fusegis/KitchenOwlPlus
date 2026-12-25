// KitchenOwlPlus: buttons to fill in an amount without typing.
import 'package:kitchenowl/helpers/ingredient_amount.dart';
import 'package:material_ui/material_ui.dart';

class AmountChips extends StatelessWidget {
  final String amount;
  final ValueChanged<String> onChanged;

  const AmountChips({super.key, required this.amount, required this.onChanged});

  @override
  Widget build(BuildContext context) => Wrap(
    runSpacing: 8,
    spacing: 8,
    children: [
      for (final (label, value) in [
        ...numberSuggestions(amount),
        ...fractionSuggestions(amount),
      ])
        ActionChip(label: Text(label), onPressed: () => onChanged(value)),
      for (final unit in amountUnits)
        ActionChip(
          label: Text(unit),
          onPressed: () => onChanged(withUnit(amount, unit)),
        ),
    ],
  );
}
