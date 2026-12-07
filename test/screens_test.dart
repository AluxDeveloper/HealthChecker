import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarcini/companion/orb.dart';
import 'package:sarcini/main.dart';
import 'package:sarcini/models/journey.dart';
import 'package:sarcini/models/settings.dart';
import 'package:sarcini/screens/breathe_screen.dart';
import 'package:sarcini/screens/meals_screen.dart';
import 'package:sarcini/screens/today_screen.dart';
import 'package:sarcini/services/journey_store.dart';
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

  setUp(() {
    SharedPreferences.setMockInitialValues({});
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

  Finder tab(String label) => find.descendant(
    of: find.byType(CupertinoTabBar),
    matching: find.text(label),
  );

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

  testWidgets('auto-plan → lista de cumpărături pe raioane', (tester) async {
    await pumpApp(tester);
    await tester.tap(tab('Meals'));
    await tester.pumpAndSettle();
    expect(find.text('Add breakfast'), findsOneWidget);

    await tapAsync(tester, find.text('Auto-plan 7 days'));
    expect(plan.plannedMeals(), 21);
    expect(find.text('Add breakfast'), findsNothing);

    await tester.tap(find.textContaining('Shopping list ('));
    await tester.pumpAndSettle();
    expect(find.text('VEGETABLES'), findsOneWidget);

    final first = plan.shoppingList().toBuy.first;
    await tester.ensureVisible(find.text(first.name).first);
    await tapAsync(tester, find.text(first.name).first);
    expect(plan.bought, contains(first.key));
    await tester.scrollUntilVisible(
      find.text('Done shopping · put it in the pantry'),
      300,
      scrollable: scrollOf(find.byType(MealsScreen)),
    );
    expect(find.text('Done shopping · put it in the pantry'), findsOneWidget);

    // Today arată mesele de azi
    await tester.tap(tab('Today'));
    await tester.pumpAndSettle();
    final meal = plan.menuOn(DateTime.now()).first.$3.name;
    await tester.scrollUntilVisible(
      find.text(meal),
      200,
      scrollable: scrollOf(find.byType(TodayScreen)),
    );
    expect(find.text(meal), findsOneWidget);
  });

  testWidgets('setări: tema întunecată se aplică imediat', (tester) async {
    await pumpApp(tester);
    await tester.tap(tab('Settings'));
    await tester.pumpAndSettle();
    await tapAsync(tester, find.text('Dark'));
    expect(settings.value.theme, ThemePreference.dark);
    final ctx = tester.element(find.text('Your name'));
    expect(CupertinoTheme.brightnessOf(ctx), Brightness.dark);

    await tapAsync(tester, find.text('Light'));
    expect(
      CupertinoTheme.brightnessOf(tester.element(find.text('Your name'))),
      Brightness.light,
    );
  });

  testWidgets('recenzia săptămânală: pagini, focus, insignă', (tester) async {
    await pumpApp(tester);
    await tester.tap(tab('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Balance score'), findsOneWidget);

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
      await plan.autoPlan();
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
}
