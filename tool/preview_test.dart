// ignore_for_file: invalid_use_of_visible_for_testing_member
// Capturi ale ecranelor, pentru verificare vizuală:
//   flutter test tool/preview_test.dart --update-goldens
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarcini/main.dart';
import 'package:sarcini/models/settings.dart';
import 'package:sarcini/screens/splash_screen.dart';
import 'package:sarcini/services/journey_store.dart';
import 'package:sarcini/services/plan_store.dart';
import 'package:sarcini/services/settings_store.dart';
import 'package:sarcini/services/task_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/app_test.dart' show FakeNotifier, loadFonts;

void main() {
  setUpAll(loadFonts);

  testWidgets('meals', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final tasks = TaskStore(notifier: FakeNotifier());
    final settings = SettingsStore(
      const AppSettings(userName: 'Ana', onboarded: true, theme: ThemePreference.dark),
    );
    final real = DateTime.now();
    final morning = DateTime(real.year, real.month, real.day, 10);
    final plan = PlanStore(clock: () => morning);
    final journey = JourneyStore(
      tasks: tasks, plan: plan, settings: settings, clock: () => morning);
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pumpWidget(SarciniApp(
      store: tasks, settings: settings, plan: plan, journey: journey,
      showSplash: false));
    await tester.runAsync(() async {
      await plan.load();
      await journey.load();
      await tasks.load();
    });
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(CupertinoTabBar), matching: find.text('Meals')));
    await tester.pumpAndSettle();
    await expectLater(find.byType(CupertinoApp), matchesGoldenFile('preview/meals_empty.png'));
    await tester.runAsync(() => plan.generateWeek(settings.value));
    await tester.pumpAndSettle();
    await expectLater(find.byType(CupertinoApp), matchesGoldenFile('preview/meals_plan.png'));
    await tester.tap(find.text('Recipes'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.bySemanticsLabel('Remove Avocado toast with egg'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(CupertinoApp), matchesGoldenFile('preview/meals_recipes.png'));
  });

  testWidgets('splash', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(CupertinoApp(
        home: SplashScreen(next: (_) => const SizedBox())));
    await tester.pump(const Duration(milliseconds: 1500));
    await expectLater(find.byType(CupertinoApp), matchesGoldenFile('preview/splash.png'));
  });
}
