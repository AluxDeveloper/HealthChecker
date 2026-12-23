import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../data/foods.dart';
import '../models/food.dart';
import '../models/nutrition.dart';
import '../services/my_kitchen.dart';
import '../services/shopping_list.dart';
import '../theme/health.dart';
import '../widgets/sheets.dart';
import '../widgets/glass.dart';

/// 12.5 → „12.5”, 12.0 → „12”.
String numText(double v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(1);
}

double? _parse(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

/// „per 100 g · 165 kcal · 31 g protein” sau „1 pc (50 g) · 72 kcal …”.
String foodSummary(Food f) {
  if (f.unit == Unit.pcs) {
    final n = f.nutrientsOf(1, Unit.pcs);
    return '1 pc (${numText(f.pieceGrams ?? 0)} g) · ${n.kcal.round()} kcal'
        ' · ${numText(n.protein)} g protein';
  }
  return 'per 100 ${f.unit.name} · ${f.kcal.round()} kcal'
      ' · ${numText(f.protein)} g protein';
}

class _DecimalFormatter extends TextInputFormatter {
  _DecimalFormatter(this.maxWhole);

  final int maxWhole;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final ok = RegExp('^\\d{0,$maxWhole}([.,]\\d?)?\$').hasMatch(newValue.text);
    return ok ? newValue : oldValue;
  }
}

// ── Alegerea unui aliment ──────────────────────────────────────────

/// Lista de alimente cu căutare. Se poate crea și un produs nou.
Future<Food?> pickFood(BuildContext context) {
  return showCupertinoModalPopup<Food>(
    context: context,
    builder: (_) => const _FoodPicker(),
  );
}

class _FoodPicker extends StatefulWidget {
  const _FoodPicker();

  @override
  State<_FoodPicker> createState() => _FoodPickerState();
}

class _FoodPickerState extends State<_FoodPicker> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final food = await openFoodEditor(context, initialName: _query.text.trim());
    if (food != null && mounted) Navigator.pop(context, food);
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final accent = HealthColors.crimson.resolveFrom(context);
    final q = _query.text.trim().toLowerCase();
    bool match(Food f) => q.isEmpty || f.name.toLowerCase().contains(q);
    final mine = Foods.custom.where(match).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final listed = Foods.builtIn.where(match).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final exact = Foods.find(q) != null;

    Widget tile(Food f) => CupertinoListTile(
      title: Text(f.name),
      subtitle: Text(foodSummary(f)),
      trailing: Icon(CupertinoIcons.add_circled, color: accent),
      onTap: () => Navigator.pop(context, f),
    );

    return Container(
      height: MediaQuery.sizeOf(context).height * 0.85,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add ingredient',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: CupertinoColors.label.resolveFrom(context),
                      ),
                    ),
                  ),
                  CupertinoButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: CupertinoSearchTextField(
                controller: _query,
                placeholder: 'Search foods',
                onChanged: (_) => setState(() {}),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 20),
                children: [
                  CupertinoListSection.insetGrouped(
                    children: [
                      CupertinoListTile(
                        leading: Icon(CupertinoIcons.plus, color: accent),
                        title: Text(
                          q.isEmpty || exact
                              ? 'Create your own product'
                              : 'Create “${_query.text.trim()}”',
                          style: TextStyle(color: accent),
                        ),
                        subtitle: const Text('Enter the values from the label'),
                        onTap: _create,
                      ),
                    ],
                  ),
                  if (mine.isNotEmpty)
                    CupertinoListSection.insetGrouped(
                      header: const Text('My products'),
                      children: [for (final f in mine) tile(f)],
                    ),
                  if (listed.isNotEmpty)
                    CupertinoListSection.insetGrouped(
                      header: const Text('Foods'),
                      children: [for (final f in listed) tile(f)],
                    ),
                  if (mine.isEmpty && listed.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(30),
                      child: Text(
                        'Nothing found. Create it as your own product.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, color: secondary),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Cantitatea ─────────────────────────────────────────────────────

/// Rezultatul dialogului de cantitate: o cantitate nouă sau „scoate”.
sealed class AmountResult {
  const AmountResult();
}

class AmountSet extends AmountResult {
  const AmountSet(this.amount);
  final double amount;
}

class AmountRemoved extends AmountResult {
  const AmountRemoved();
}

/// Cere cantitatea unui ingredient și arată caloriile pe loc.
Future<AmountResult?> askAmount(
  BuildContext context,
  Food food, {
  double? initial,
  bool canRemove = false,
}) {
  final c = TextEditingController(text: numText(initial ?? food.defaultAmount));
  c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);
  final unit = switch (food.unit) {
    Unit.pcs => 'pcs',
    Unit.ml => 'ml',
    Unit.g => 'g',
  };
  return showCupertinoDialog<AmountResult>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final v = _parse(c.text);
        final valid = v != null && v > 0 && v <= 5000;
        final n = valid ? food.nutrientsOf(v, food.unit) : null;
        void submit() {
          if (valid) Navigator.pop(context, AmountSet(v));
        }

        return CupertinoAlertDialog(
          title: Text(food.name),
          content: Column(
            children: [
              const SizedBox(height: 10),
              CupertinoTextField(
                controller: c,
                autofocus: true,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [_DecimalFormatter(4)],
                suffix: Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(unit),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => submit(),
              ),
              const SizedBox(height: 8),
              Text(
                n == null
                    ? 'Enter an amount'
                    : '${n.kcal.round()} kcal · ${numText(n.protein)} g protein',
              ),
            ],
          ),
          actions: [
            if (canRemove)
              CupertinoDialogAction(
                isDestructiveAction: true,
                onPressed: () => Navigator.pop(context, const AmountRemoved()),
                child: const Text('Remove'),
              ),
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: valid ? submit : null,
              child: Text(canRemove ? 'Save' : 'Add'),
            ),
          ],
        );
      },
    ),
  ).whenComplete(c.dispose);
}

// ── Produs propriu ─────────────────────────────────────────────────

/// Creează sau modifică un produs propriu (valorile de pe etichetă).
Future<Food?> openFoodEditor(
  BuildContext context, {
  Food? existing,
  String initialName = '',
}) {
  return Navigator.of(context, rootNavigator: true).push(
    CupertinoPageRoute<Food>(
      fullscreenDialog: true,
      builder: (_) =>
          FoodEditorScreen(existing: existing, initialName: initialName),
    ),
  );
}

class FoodEditorScreen extends StatefulWidget {
  const FoodEditorScreen({super.key, this.existing, this.initialName = ''});

  final Food? existing;
  final String initialName;

  @override
  State<FoodEditorScreen> createState() => _FoodEditorScreenState();
}

class _FoodEditorScreenState extends State<FoodEditorScreen> {
  late final Food? _e = widget.existing;
  late final _name = TextEditingController(
    text: _e?.name ?? widget.initialName,
  );
  late final _kcal = TextEditingController(text: _num(_e?.kcal));
  late final _protein = TextEditingController(text: _num(_e?.protein));
  late final _carbs = TextEditingController(text: _num(_e?.carbs));
  late final _fat = TextEditingController(text: _num(_e?.fat));
  late final _piece = TextEditingController(text: _num(_e?.pieceGrams));
  late Unit _unit = _e?.unit ?? Unit.g;
  late Aisle _aisle = _e?.aisle ?? Aisle.pantry;
  bool _tried = false;
  bool _busy = false;

  static String _num(double? v) => v == null ? '' : numText(v);

  @override
  void dispose() {
    for (final c in [_name, _kcal, _protein, _carbs, _fat, _piece]) {
      c.dispose();
    }
    super.dispose();
  }

  double _macro(TextEditingController c) => _parse(c.text) ?? 0;

  double get _macroKcal =>
      Food.kcalFromMacros(_macro(_protein), _macro(_carbs), _macro(_fat));

  double get _kcalValue =>
      _kcal.text.trim().isEmpty ? _macroKcal : (_parse(_kcal.text) ?? -1);

  String get _per => _unit == Unit.ml ? '100 ml' : '100 g';

  /// Prima problemă din formular, sau `null` dacă se poate salva.
  String? get _problem {
    final name = MyKitchen.foodNameProblem(_name.text, editing: _e?.name);
    if (name != null) return name;
    for (final (label, c) in [
      ('Protein', _protein),
      ('Carbs', _carbs),
      ('Fat', _fat),
    ]) {
      final v = c.text.trim().isEmpty ? 0 : _parse(c.text);
      if (v == null || v < 0 || v > 100) {
        return '$label must be between 0 and 100 g.';
      }
    }
    if (_macro(_protein) + _macro(_carbs) + _macro(_fat) > 100) {
      return 'Protein, carbs and fat add up to more than $_per.';
    }
    final kcal = _kcalValue;
    if (kcal < 0 || kcal > 900) {
      return 'Calories must be between 0 and 900 per $_per.';
    }
    if (_unit == Unit.pcs) {
      final p = _parse(_piece.text);
      if (p == null || p <= 0 || p > 5000) {
        return 'Enter how much one piece weighs.';
      }
    }
    return null;
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_problem != null || _busy) return;
    _busy = true;
    final food = Food(
      _name.text.trim(),
      _unit,
      _aisle,
      kcal: (_kcalValue * 10).round() / 10,
      protein: _macro(_protein),
      carbs: _macro(_carbs),
      fat: _macro(_fat),
      pieceGrams: _unit == Unit.pcs ? _parse(_piece.text) : null,
      custom: true,
    );
    await MyKitchen.saveFood(food, previousName: _e?.name);
    if (mounted) Navigator.pop(context, Foods.find(food.name) ?? food);
  }

  Future<void> _delete() async {
    final e = _e;
    if (e == null) return;
    final used = MyKitchen.recipesUsing(e.name);
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text('Delete “${e.name}”?'),
        content: Text(
          used.isEmpty
              ? 'It is removed from your products.'
              : 'It is used in ${used.length} of your recipes. They keep it '
                    'as an ingredient, but without nutrition values.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!(ok ?? false)) return;
    await MyKitchen.deleteFood(e.name);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickAisle() async {
    final a = await showCupertinoModalPopup<Aisle>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Shopping list section'),
        actions: [
          for (final a in Aisle.values)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, a),
              child: Text(a.label),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (a != null) setState(() => _aisle = a);
  }

  Widget _numberRow(
    String label,
    TextEditingController c, {
    required String unit,
    String? placeholder,
  }) {
    return CupertinoListTile(
      title: Text(label),
      trailing: SizedBox(
        width: 130,
        child: CupertinoTextField(
          controller: c,
          textAlign: TextAlign.right,
          placeholder: placeholder ?? '0',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [_DecimalFormatter(4)],
          decoration: null,
          suffix: Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              unit,
              style: TextStyle(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
              ),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final problem = _tried ? _problem : null;
    final footer = TextStyle(fontSize: 13, color: secondary);
    return CupertinoPageScaffold(
      backgroundColor: bg,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: bg.withValues(alpha: 0.9),
        border: null,
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        middle: Text(_e == null ? 'New product' : 'Edit product'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _save,
          child: const Text(
            'Save',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            CupertinoListSection.insetGrouped(
              header: const Text('Product'),
              children: [
                CupertinoTextField(
                  controller: _name,
                  placeholder: 'Name, e.g. Protein bar',
                  autofocus: _e == null && widget.initialName.isEmpty,
                  maxLength: MyKitchen.maxNameLength,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: null,
                  padding: const EdgeInsets.all(14),
                  onChanged: (_) => setState(() {}),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: GlassSegmentedControl<Unit>(
                      groupValue: _unit,
                      onValueChanged: (u) =>
                          setState(() => _unit = u ?? Unit.g),
                      children: const {
                        Unit.g: Text('Grams'),
                        Unit.ml: Text('Millilitres'),
                        Unit.pcs: Text('Pieces'),
                      },
                    ),
                  ),
                ),
                if (_unit == Unit.pcs)
                  _numberRow('One piece weighs', _piece, unit: 'g'),
                CupertinoListTile(
                  title: const Text('Shopping list section'),
                  additionalInfo: Text(_aisle.label),
                  trailing: const CupertinoListTileChevron(),
                  onTap: _pickAisle,
                ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              header: Text('Nutrition per $_per'),
              footer: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Copy the values from the label. Leave calories empty and '
                  'they are calculated from protein, carbs and fat.',
                  style: footer,
                ),
              ),
              children: [
                _numberRow(
                  'Calories',
                  _kcal,
                  unit: 'kcal',
                  placeholder: numText(_macroKcal),
                ),
                _numberRow('Protein', _protein, unit: 'g'),
                _numberRow('Carbs', _carbs, unit: 'g'),
                _numberRow('Fat', _fat, unit: 'g'),
              ],
            ),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 10),
                child: Text(
                  problem,
                  style: TextStyle(
                    fontSize: 14,
                    color: CupertinoColors.systemRed.resolveFrom(context),
                  ),
                ),
              ),
            if (_e != null)
              CupertinoListSection.insetGrouped(
                children: [
                  CupertinoListTile(
                    title: Text(
                      'Delete product',
                      style: TextStyle(
                        color: CupertinoColors.systemRed.resolveFrom(context),
                      ),
                    ),
                    onTap: _delete,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Cantitatea și caloriile unui ingredient, pentru liste.
String ingredientLine(Ingredient i) {
  final n = Foods.ofIngredient(i);
  final amount = formatIngredient(i.amount, i.unit);
  return n == null ? amount : '$amount · ${n.kcal.round()} kcal';
}
