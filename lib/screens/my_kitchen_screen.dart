import 'package:cupertino_ui/cupertino_ui.dart';

import '../data/foods.dart';
import '../data/recipes.dart';
import '../models/nutrition.dart';
import '../services/plan_store.dart';
import '../theme/health.dart';
import '../widgets/flair.dart';
import 'food_picker.dart';
import 'recipe_editor_screen.dart';
import '../widgets/glass.dart';

/// Rețetele și produsele tale.
Future<void> openMyKitchen(BuildContext context, {PlanStore? plan}) {
  return Navigator.of(
    context,
    rootNavigator: true,
  ).push(CupertinoPageRoute<void>(builder: (_) => MyKitchenScreen(plan: plan)));
}

enum _Tab { recipes, products }

class MyKitchenScreen extends StatefulWidget {
  const MyKitchenScreen({super.key, this.plan});

  final PlanStore? plan;

  @override
  State<MyKitchenScreen> createState() => _MyKitchenScreenState();
}

class _MyKitchenScreenState extends State<MyKitchenScreen> {
  _Tab _tab = _Tab.recipes;

  Future<void> _new() async {
    if (_tab == _Tab.recipes) {
      await openRecipeEditor(context, plan: widget.plan);
    } else {
      await openFoodEditor(context);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    return CupertinoPageScaffold(
      backgroundColor: bg,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: bg.withValues(alpha: 0.9),
        border: null,
        middle: const Text('My recipes & products'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _new,
          child: Icon(
            CupertinoIcons.add,
            semanticLabel: _tab == _Tab.recipes ? 'New recipe' : 'New product',
          ),
        ),
      ),
      child: SafeArea(
        child: ValueListenableBuilder<int>(
          valueListenable: Recipes.revision,
          builder: (context, _, _) => ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: GlassSegmentedControl<_Tab>(
                  groupValue: _tab,
                  onValueChanged: (t) =>
                      setState(() => _tab = t ?? _Tab.recipes),
                  children: {
                    _Tab.recipes: Text('Recipes (${Recipes.custom.length})'),
                    _Tab.products: Text('Products (${Foods.custom.length})'),
                  },
                ),
              ),
              if (_tab == _Tab.recipes) ..._recipes(context),
              if (_tab == _Tab.products) ..._products(context),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _recipes(BuildContext context) {
    final list = [...Recipes.custom]..sort((a, b) => a.name.compareTo(b.name));
    if (list.isEmpty) {
      return [
        _Empty(
          title: 'Your own recipes',
          text:
              'Add the dishes you cook. Pick the ingredients and amounts, and '
              'calories, protein, carbs and fat are calculated for you. '
              'They can then be planned like any other meal.',
          button: 'New recipe',
          onTap: _new,
        ),
      ];
    }
    return [
      CupertinoListSection.insetGrouped(
        children: [
          for (final r in list)
            CupertinoListTile(
              leading: RecipeMark(recipe: r, size: 32),
              leadingSize: 32,
              title: Text(r.name),
              subtitle: Text(
                '${r.kcal} kcal · ${r.protein} g protein · '
                '${r.slots.map((s) => s.label).join(', ')}',
              ),
              trailing: const CupertinoListTileChevron(),
              onTap: () async {
                await openRecipeEditor(context, existing: r, plan: widget.plan);
                if (mounted) setState(() {});
              },
            ),
        ],
      ),
    ];
  }

  List<Widget> _products(BuildContext context) {
    final list = [...Foods.custom]..sort((a, b) => a.name.compareTo(b.name));
    if (list.isEmpty) {
      return [
        _Empty(
          title: 'Your own products',
          text:
              'Something you buy that is not in the list, like a protein bar '
              'or your favourite bread? Copy the values from the label once '
              'and use it in any recipe.',
          button: 'New product',
          onTap: _new,
        ),
      ];
    }
    return [
      CupertinoListSection.insetGrouped(
        children: [
          for (final f in list)
            CupertinoListTile(
              title: Text(f.name),
              subtitle: Text(foodSummary(f)),
              trailing: const CupertinoListTileChevron(),
              onTap: () async {
                await openFoodEditor(context, existing: f);
                if (mounted) setState(() {});
              },
            ),
        ],
      ),
    ];
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.title,
    required this.text,
    required this.button,
    required this.onTap,
  });

  final String title;
  final String text;
  final String button;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 48, 28, 0),
      child: Column(
        children: [
          Icon(
            CupertinoIcons.book,
            size: 44,
            color: HealthColors.crimson.resolveFrom(context),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: CupertinoColors.label.resolveFrom(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.35, color: secondary),
          ),
          const SizedBox(height: 18),
          CupertinoButton.filled(onPressed: onTap, child: Text(button)),
        ],
      ),
    );
  }
}
