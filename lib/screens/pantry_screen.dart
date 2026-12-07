import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../data/recipes.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../services/plan_store.dart';
import '../services/shopping_list.dart';
import '../theme/health.dart';

/// Cămara: ce ai deja acasă. Se scade automat din lista de cumpărături.
/// Fiecare ingredient cunoscut poate fi „nu am”, „am o cantitate” sau
/// „am mereu” (sare, ulei...).
class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key, required this.plan});

  final PlanStore plan;

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  String _query = '';

  Future<void> _edit(Ingredient ing) async {
    final current = widget.plan.pantry[ing.name.toLowerCase()];
    final choice = await showCupertinoModalPopup<String>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(ing.name),
        message: Text(
          current == null
              ? 'Not in your pantry'
              : current.always
              ? 'You always have it'
              : 'You have ${formatAmount(current.amount, current.unit)}',
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, 'amount'),
            child: const Text('I have some…'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, 'always'),
            child: const Text('I always have it'),
          ),
          if (current != null)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(context, 'none'),
              child: const Text('I don’t have it'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    HapticFeedback.selectionClick();
    switch (choice) {
      case 'always':
        await widget.plan.setPantry(
          PantryItem(name: ing.name, amount: 0, unit: ing.unit, always: true),
        );
      case 'none':
        await widget.plan.removePantry(ing.name);
      case 'amount':
        final amount = await _askAmount(ing, current);
        if (amount != null) {
          await widget.plan.setPantry(
            PantryItem(name: ing.name, amount: amount, unit: ing.unit),
          );
        }
    }
  }

  Future<double?> _askAmount(Ingredient ing, PantryItem? current) {
    final c = TextEditingController(
      text: current == null || current.always ? '' : _num(current.amount),
    );
    return showCupertinoDialog<double>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text('How much ${ing.name.toLowerCase()}?'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: c,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            placeholder: 'Amount',
            suffix: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(ing.unit.name),
            ),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(
              context,
              double.tryParse(c.text.replaceAll(',', '.')),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    return CupertinoPageScaffold(
      backgroundColor: bg,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Pantry'),
        backgroundColor: bg.withValues(alpha: 0.85),
        border: null,
      ),
      child: SafeArea(
        child: ListenableBuilder(
          listenable: widget.plan,
          builder: (context, _) {
            final pantry = widget.plan.pantry;
            final q = _query.toLowerCase();
            final all = Recipes.catalog.values
                .where((i) => q.isEmpty || i.name.toLowerCase().contains(q))
                .toList();
            final have = all.where(
              (i) => pantry.containsKey(i.name.toLowerCase()),
            );
            return ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    'What you have at home is subtracted from your shopping '
                    'list automatically.',
                    style: TextStyle(
                      fontSize: 14,
                      color: CupertinoColors.secondaryLabel.resolveFrom(
                        context,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: CupertinoSearchTextField(
                    placeholder: 'Search ingredients',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                if (have.isNotEmpty)
                  CupertinoListSection.insetGrouped(
                    header: Text('At home (${have.length})'),
                    children: [for (final i in have) _tile(context, i, pantry)],
                  ),
                for (final aisle in Aisle.values)
                  if (all.where(
                        (i) =>
                            i.aisle == aisle &&
                            !pantry.containsKey(i.name.toLowerCase()),
                      )
                      case final items when items.isNotEmpty)
                    CupertinoListSection.insetGrouped(
                      header: Text(aisle.label),
                      children: [
                        for (final i
                            in items.toList()
                              ..sort((a, b) => a.name.compareTo(b.name)))
                          _tile(context, i, pantry),
                      ],
                    ),
                const SizedBox(height: 30),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    Ingredient i,
    Map<String, PantryItem> pantry,
  ) {
    final p = pantry[i.name.toLowerCase()];
    return CupertinoListTile(
      title: Text(i.name),
      leading: Icon(
        p == null ? CupertinoIcons.circle : CupertinoIcons.house_fill,
        color: p == null
            ? CupertinoColors.tertiaryLabel.resolveFrom(context)
            : HealthColors.teal.resolveFrom(context),
      ),
      additionalInfo: p == null
          ? null
          : Text(p.always ? 'always' : formatAmount(p.amount, p.unit)),
      trailing: const CupertinoListTileChevron(),
      onTap: () => _edit(i),
    );
  }
}
