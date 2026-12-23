import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarcini/companion/orb.dart';
import 'package:sarcini/data/foods.dart';
import 'package:sarcini/data/recipes.dart';
import 'package:sarcini/main.dart';
import 'package:sarcini/widgets/glass.dart';
import 'package:sarcini/screens/progress_screen.dart';
import 'package:sarcini/models/allergen.dart';
import 'package:sarcini/models/diet.dart';
import 'package:sarcini/models/journey.dart';
import 'package:sarcini/models/nutrition.dart';
import 'package:sarcini/models/settings.dart';
import 'package:sarcini/screens/breathe_screen.dart';
import 'package:sarcini/screens/diet_setup_screen.dart';
import 'package:sarcini/screens/meals_screen.dart';
import 'package:sarcini/screens/settings_screen.dart';
import 'package:sarcini/screens/today_screen.dart';
import 'package:sarcini/services/journey_store.dart';
import 'package:sarcini/services/my_kitchen.dart';
import 'package:sarcini/services/plan_store.dart';
import 'package:sarcini/services/settings_store.dart';
import 'package:sarcini/services/task_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_test.dart' show FakeNotifier, loadFonts;

void main() {
  late TaskStore tasks;
  late SettingsStore settings;
  late PlanStore plan;
  late JourneyStore journey;

  setUpAll(loadFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MyKitchen.load();
    tasks = TaskStore(notifier: FakeNotifier());
    settings = SettingsStore(
      const AppSettings(userName: 'Ana', onboarded: true),
    );
    // Ora fixă (10:00 azi): replicile asistentului depind de oră.
    final real = DateTime.now();
    final morning = DateTime(real.year, real.month, real.day, 10);
    plan = PlanStore(clock: () => morning);
    journey = JourneyStore(
      tasks: tasks,
      plan: plan,
      settings: settings,
      clock: () => morning,
    );
  });

  Future<void> pumpApp(WidgetTester tester, {bool motion = false}) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    if (!motion) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }
    await tester.pumpWidget(
      SarciniApp(
        store: tasks,
        settings: settings,
        plan: plan,
        journey: journey,
        showSplash: false,
      ),
    );
    await tester.runAsync(() async {
      await plan.load();
      await journey.load();
      await tasks.load();
    });
    if (motion) {
      await tester.pump(const Duration(seconds: 1));
    } else {
      await tester.pumpAndSettle();
    }
  }

  Finder tab(String label) =>
      find.descendant(of: find.byType(GlassTabBar), matching: find.text(label));

  Finder scrollOf(Finder screen) =>
      find.descendant(of: screen, matching: find.byType(Scrollable)).first;

  Future<void> tapAsync(WidgetTester tester, Finder f) async {
    await tester.runAsync(() async {
      await tester.tap(f);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
  }

  testWidgets('check-in: asistentul reacționează, apoi ziua contează', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Daily check-in'), findsOneWidget);
    expect(
      find.textContaining('Good morning, Ana. How are you feeling today?'),
      findsWidgets,
    );

    await tester.tap(find.text('Good'));
    await tester.pumpAndSettle();
    expect(find.text('Good to hear. Let’s keep that momentum.'), findsWidgets);
    final orb = tester.widget<PresenceOrb>(find.byType(PresenceOrb).first);
    expect(orb.mood.name, 'happy');

    await tester.tap(find.text('High'));
    await tester.pumpAndSettle();
    await tapAsync(tester, find.text('Save check-in'));

    expect(journey.today.checkedIn, isTrue);
    expect(journey.today.mood, 4);
    expect(journey.today.energy, 3);
    expect(find.text('Checked in · Good'), findsOneWidget);
    expect(find.text('Current streak: 1 day · best: 1'), findsOneWidget);
    // scorul zilei apare în sferă
    expect(find.text('BALANCE'), findsOneWidget);
    expect(journey.unlocked.keys, contains(Achievement.hello));
  });

  testWidgets('generare plan → calendar → schimbare masă → cumpărături', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(tab('Meals'));
    await tester.pumpAndSettle();
    expect(find.text('YOUR DAILY TARGET'), findsOneWidget);

    // Configurarea: post intermitent, 2 mese + gustare, proteine, calorii.
    await tester.tap(find.text('Generate diet plan'));
    await tester.pumpAndSettle();
    expect(find.text('Meals per day'), findsOneWidget);
    await tester.tap(find.byType(CupertinoSwitch).first);
    await tester.pumpAndSettle();
    expect(find.text('First meal + second meal + snack'), findsOneWidget);
    expect(find.text('Breakfast only'), findsNothing);
    await tester.tap(find.byType(CupertinoSwitch).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Breakfast + lunch + snack + dinner'));
    await tester.pumpAndSettle();
    final setup = scrollOf(find.byType(DietSetupScreen));
    await tester.scrollUntilVisible(
      find.text('120–130 g'),
      250,
      scrollable: setup,
    );
    await tester.drag(setup, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('120–130 g'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byType(CupertinoTextField),
      250,
      scrollable: setup,
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField), '900');
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter a value between'), findsOneWidget);
    await tester.enterText(find.byType(CupertinoTextField), '2200');
    await tester.pumpAndSettle();
    await tapAsync(tester, find.text('Generate diet plan'));

    // Prima dată: ce nu-ți place și alergiile, apoi planul.
    expect(find.text('What don’t you like?'), findsOneWidget);
    await tester.tap(find.text('Fish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Banana chia oatmeal'));
    await tester.pumpAndSettle();
    await tapAsync(tester, find.text('Create my plan'));
    expect(Recipes.allergens, {Allergen.fish});
    expect(Recipes.isHidden('coach-banana-chia-oatmeal'), isTrue);

    expect(settings.value.calorieTarget, 2200);
    expect(settings.value.proteinGoal, 120);
    expect(settings.value.diet.structure.slots, hasLength(4));
    expect(plan.plannedMeals(), 28);
    // Planul: ziua de azi, cu ținta și mesele ei.
    expect(find.text('Target 2,200 kcal'), findsOneWidget);

    // Schimbi prânzul de azi cu altă opțiune.
    final today = DateTime.now();
    final before = plan.mealsOn(today).values.map((m) => m.recipeId).toSet();
    await tester.tap(find.text('Swap').at(1));
    await tester.pumpAndSettle();
    expect(find.textContaining('Best fit for your day'), findsOneWidget);
    final other = find.descendant(
      of: find.byType(ListView).last,
      matching: find.text('Best fit'),
    );
    await tapAsync(tester, other.first);
    final after = plan.mealsOn(today);
    expect(after, hasLength(4));
    expect(after.values.map((m) => m.recipeId).toSet(), isNot(before));

    await tester.tap(find.bySemanticsLabel('Mark eaten').first);
    await tester.pumpAndSettle();
    expect(plan.menuOn(today).where((m) => m.$2.eaten), hasLength(1));

    await tester.tap(find.textContaining('Shopping ('));
    await tester.pumpAndSettle();
    expect(find.text('VEGETABLES'), findsOneWidget);
    final first = plan.shoppingList().toBuy.first;
    await tester.ensureVisible(find.text(first.name).first);
    await tapAsync(tester, find.text(first.name).first);
    expect(plan.bought, contains(first.key));
    await tester.scrollUntilVisible(
      find.text('SPICES · OPTIONAL'),
      300,
      scrollable: scrollOf(find.byType(MealsScreen)),
    );
    expect(find.text('SPICES · OPTIONAL'), findsOneWidget);

    // Today arată mesele de azi, cu numele și caloriile.
    await tester.tap(tab('Today'));
    await tester.pumpAndSettle();
    final meal = plan.menuOn(DateTime.now()).last.$3.name;
    await tester.scrollUntilVisible(
      find.text(meal),
      200,
      scrollable: scrollOf(find.byType(TodayScreen)),
    );
    expect(find.text(meal), findsOneWidget);
  });

  testWidgets('setări: caloriile și proteinele schimbă porțiile', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await plan.load();
      await plan.generateWeek(const AppSettings(calorieTarget: 2000));
    });
    await pumpApp(tester);
    await tester.tap(tab('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('2,000 kcal'), findsOneWidget);
    expect(find.text('Average adult · add body details'), findsOneWidget);

    await tester.tap(find.text('Calories per day'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField), '2600');
    await tapAsync(tester, find.text('Save'));
    expect(settings.value.calories, 2600);
    final kcal = plan
        .menuOn(DateTime.now())
        .fold(0, (a, m) => a + m.$2.kcalOf(m.$3));
    expect((kcal - 2600).abs(), lessThan(2600 * 0.1));

    await tester.tap(find.text('Body details'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Add your age, height and weight'), findsOne);
    await tester.tap(find.text('Very active'));
    await tester.pumpAndSettle();
    expect(settings.value.body.activity.name, 'active');
  });

  testWidgets('setări: tema întunecată se aplică imediat', (tester) async {
    await pumpApp(tester);
    await tester.tap(tab('Settings'));
    await tester.pumpAndSettle();
    await tester.drag(
      scrollOf(find.byType(SettingsScreen)),
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Dark'));
    await tester.pumpAndSettle();
    await tapAsync(tester, find.text('Dark'));
    expect(settings.value.theme, ThemePreference.dark);
    final ctx = tester.element(find.text('Theme'));
    expect(CupertinoTheme.brightnessOf(ctx), Brightness.dark);

    await tapAsync(tester, find.text('Light'));
    expect(
      CupertinoTheme.brightnessOf(tester.element(find.text('Theme'))),
      Brightness.light,
    );
  });

  testWidgets('Progress: zi aleasă, luna, mâncare și insigne', (tester) async {
    await pumpApp(tester);
    await tester.tap(tab('Progress'));
    await tester.pumpAndSettle();

    // o zi din săptămână: titlul devine ziua, a doua atingere revine
    final todayBar = find.bySemanticsLabel(RegExp(r', no balance$')).last;
    await tester.tap(todayBar);
    await tester.pumpAndSettle();
    expect(find.text('Your week starts here'), findsNothing);
    await tester.tap(todayBar);
    await tester.pumpAndSettle();
    expect(find.text('Your week starts here'), findsOneWidget);

    // luna: calendarul
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.text('Active days'), findsOneWidget);
    expect(find.bySemanticsLabel('Previous month'), findsOneWidget);
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('Your week starts here'), findsOneWidget);

    // mâncare: comutatorul Calories / Protein există
    await scrollProgressTo(tester, find.text('Calories'));
    await tester.tap(find.text('Protein').last);
    await tester.pumpAndSettle();

    // o insignă își deschide detaliile
    await scrollProgressTo(tester, find.text('MILESTONES'));
    await tester.tap(find.bySemanticsLabel(RegExp(r'^First check-in')));
    await tester.pumpAndSettle();
    expect(find.text('Complete your first daily check-in.'), findsWidgets);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('recenzia săptămânală: pagini, focus, insignă', (tester) async {
    await pumpApp(tester);
    await tester.tap(tab('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Week'), findsOneWidget);
    expect(find.text('Your week starts here'), findsOneWidget);

    await scrollProgressTo(tester, find.text('Weekly review'));
    await tester.tap(find.text('Weekly review'));
    await tester.pumpAndSettle();
    expect(find.text('Your week\nin review'), findsOneWidget);
    for (var i = 0; i < 7; i++) {
      await tester.tapAt(const Offset(350, 400));
      await tester.pumpAndSettle();
    }
    expect(find.text('Next week’s focus'), findsOneWidget);
    await tester.tap(find.text('Sleep'));
    await tester.pumpAndSettle();
    await tapAsync(tester, find.text('Save & finish'));

    expect(settings.value.focus, WeeklyFocus.sleep);
    expect(journey.unlocked.keys, contains(Achievement.reflective));
    expect(find.text('Next week’s focus'), findsNothing);
  });

  testWidgets('cu animații: toate ecranele se desenează fără erori', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await plan.load();
      await plan.generateWeek(const AppSettings());
    });
    await pumpApp(tester, motion: true);
    // atinge sfera (sfatul următor) și lasă animațiile să ruleze
    await tester.tap(find.byType(PresenceOrb).first);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Great'));
    await tester.pump(const Duration(seconds: 2));
    for (final t in ['Tasks', 'Meals', 'Progress', 'Settings', 'Today']) {
      await tester.tap(tab(t));
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    // Recenzia cu avansare automată
    await tester.tap(tab('Progress'));
    await tester.pump(const Duration(seconds: 1));
    await scrollProgressTo(tester, find.text('Weekly review'));
    await tester.tap(find.text('Weekly review'));
    // 7 pagini × 6,5 s, avansare automată
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('Next week’s focus'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('respirația ghidată: 4 cicluri, apoi final', (tester) async {
    await pumpApp(tester);
    // ținut apăsat pe sferă deschide respirația
    await tester.longPress(find.byType(PresenceOrb).first);
    await tester.pumpAndSettle();
    expect(find.byType(BreatheScreen), findsOneWidget);
    expect(find.text('Slow down for a minute'), findsOneWidget);

    await tester.tap(find.text('Begin'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Breathe in'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Hold'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Breathe out'), findsOneWidget);
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(find.text('Well done'), findsOneWidget);
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.byType(BreatheScreen), findsNothing);
  });
  testWidgets('rețeta mea: ingrediente → calorii calculate → în alternative', (
    tester,
  ) async {
    Foods.setCustom(const []);
    Recipes.setCustom(const []);
    addTearDown(() {
      Foods.setCustom(const []);
      Recipes.setCustom(const []);
    });
    await pumpApp(tester);
    await tester.tap(tab('Meals'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recipes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add your own recipe'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField).first, 'Ciorba mea');
    await tester.tap(find.text('Lunch'));
    await tester.pumpAndSettle();

    // Salvarea fără ingrediente arată ce lipsește.
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Add at least one ingredient.'), findsOneWidget);

    await tester.tap(find.text('Add ingredient'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoSearchTextField), 'chicken');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chicken breast'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(CupertinoAlertDialog),
        matching: find.byType(CupertinoTextField),
      ),
      '400',
    );
    await tester.pumpAndSettle();
    expect(find.text('480 kcal · 90 g protein'), findsOneWidget);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    // Oala întreagă e pentru 2 porții: valorile sunt pe porție.
    await tester.ensureVisible(find.text('Makes'));
    await tester.tap(find.bySemanticsLabel('More Makes'));
    await tester.pumpAndSettle();
    expect(find.text('240'), findsOneWidget);
    expect(find.text('45 g'), findsOneWidget);

    await tapAsync(tester, find.text('Save'));
    expect(find.text('Ciorba mea'), findsOneWidget);
    final mine = Recipes.custom.single;
    expect(mine.kcal, 240);
    expect(mine.ingredients.single.amount, 200);
    expect(mine.slots, {MealSlot.lunch});
  });
  testWidgets('rețete: căutare, eliminare, butonul de restaurare', (
    tester,
  ) async {
    Recipes.setHidden(const {});
    addTearDown(() => Recipes.setHidden(const {}));
    await pumpApp(tester);
    await tester.tap(tab('Meals'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recipes'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('${Recipes.available.length} recipes'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(CupertinoSearchTextField), 'shaksh');
    await tester.pumpAndSettle();
    expect(find.text('Shakshuka'), findsOneWidget);
    expect(find.textContaining('1 recipe'), findsOneWidget);

    // Elimini rețeta: dispare și apare butonul din colț.
    await tapAsync(tester, find.bySemanticsLabel('Remove Shakshuka'));
    expect(Recipes.isHidden('shakshuka'), isTrue);
    expect(find.text('Shakshuka'), findsNothing);
    expect(find.text('Removed (1)'), findsOneWidget);
    expect(find.bySemanticsLabel('Restore Shakshuka'), findsOneWidget);
    // Nu mai intră în plan.
    expect(
      Recipes.forSlot(MealSlot.breakfast).map((r) => r.id),
      isNot(contains('shakshuka')),
    );

    await tapAsync(tester, find.bySemanticsLabel('Restore Shakshuka'));
    expect(Recipes.isHidden('shakshuka'), isFalse);
    expect(find.text('Shakshuka'), findsOneWidget);
    expect(find.text('Removed (1)'), findsNothing);

    // Din lista „Removed”.
    await tapAsync(tester, find.bySemanticsLabel('Remove Shakshuka'));
    await tester.tap(find.text('Removed (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Removed recipes'), findsOneWidget);
    await tapAsync(tester, find.text('Restore'));
    expect(Recipes.hidden, isEmpty);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Previzualizare → adaugi în plan.
    await tester.tap(find.text('Shakshuka'));
    await tester.pumpAndSettle();
    expect(find.text('INGREDIENTS'), findsOneWidget);
    await tester.tap(find.text('Add to plan'));
    await tester.pumpAndSettle();
    Finder inSheet(String text) => find.descendant(
      of: find.byType(CupertinoActionSheet),
      matching: find.text(text),
    );
    await tester.tap(inSheet('Tomorrow'));
    await tester.pumpAndSettle();
    await tapAsync(tester, inSheet('Dinner'));
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    expect(plan.mealsOn(tomorrow)[MealSlot.dinner]?.recipeId, 'shakshuka');
  });
}

/// Derulează pagina Progress până când [target] e pe ecran.
Future<void> scrollProgressTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    250,
    scrollable: find
        .descendant(
          of: find.byType(ProgressScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}
