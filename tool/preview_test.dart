// ignore_for_file: invalid_use_of_visible_for_testing_member
// Capturi ale ecranelor, pentru verificare vizuală:
//   flutter test tool/preview_test.dart --update-goldens
import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarcini/main.dart';
import 'package:sarcini/widgets/glass.dart';
import 'package:sarcini/models/day.dart';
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
      const AppSettings(
        userName: 'Ana',
        onboarded: true,
        theme: ThemePreference.dark,
      ),
    );
    final real = DateTime.now();
    final morning = DateTime(real.year, real.month, real.day, 10);
    final plan = PlanStore(clock: () => morning);
    final journey = JourneyStore(
      tasks: tasks,
      plan: plan,
      settings: settings,
      clock: () => morning,
    );
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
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
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(GlassTabBar),
        matching: find.text('Meals'),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('preview/meals_empty.png'),
    );
    await tester.runAsync(() => plan.generateWeek(settings.value));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('preview/meals_plan.png'),
    );
    await tester.tap(find.bySemanticsLabel('Mark eaten').first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('preview/meals_eaten.png'),
    );
    await tester.fling(find.text('Swap').first, const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('preview/meals_tomorrow.png'),
    );
    await tester.fling(find.text('Swap').first, const Offset(300, 0), 1200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recipes'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.bySemanticsLabel(RegExp(r'^Remove ')).first);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('preview/meals_recipes.png'),
    );
  });

  /// Pagina Progress: fără date și cu trei săptămâni de date de probă.
  Future<void> pumpProgress(
    WidgetTester tester, {
    required bool seeded,
    bool light = false,
  }) async {
    final real = DateTime.now();
    final evening = DateTime(real.year, real.month, real.day, 20);
    final logs = <String, Object>{};
    if (seeded) {
      for (var k = 1; k <= 20; k++) {
        if (k % 6 == 3) continue; // câteva zile goale
        final d = addDays(evening, -k);
        final meals = k % 4 == 0 ? 2 : 3;
        logs[dayKey(d)] = {
          'td': (k % 3) + 1,
          'tt': 3,
          'me': meals,
          'mp': 3,
          'pe': 55 + (k * 7) % 45,
          'ke': 1500 + (k * 137) % 700,
          'ci': k % 5 != 0,
          'mood': 1 + (k * 3) % 5,
          'energy': 1 + k % 3,
          'note': '',
        };
      }
    }
    SharedPreferences.setMockInitialValues({
      'journey_v1': jsonEncode({
        'logs': logs,
        'unlocked': seeded
            ? {
                'hello': addDays(evening, -20).toIso8601String(),
                'warmingUp': addDays(evening, -17).toIso8601String(),
              }
            : {},
      }),
    });
    final tasks = TaskStore(notifier: FakeNotifier());
    final settings = SettingsStore(
      AppSettings(
        userName: 'Ana',
        onboarded: true,
        theme: light ? ThemePreference.light : ThemePreference.dark,
      ),
    );
    final plan = PlanStore(clock: () => evening);
    final journey = JourneyStore(
      tasks: tasks,
      plan: plan,
      settings: settings,
      clock: () => evening,
    );
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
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
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(GlassTabBar),
        matching: find.text('Progress'),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final seeded in [false, true]) {
    final name = seeded ? 'progress' : 'progress_empty';
    testWidgets(name, (tester) async {
      await pumpProgress(tester, seeded: seeded);
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('preview/$name.png'),
      );
      // a doua jumătate a paginii
      await tester.drag(
        find.byType(CustomScrollView).last,
        const Offset(0, -700),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('preview/${name}_2.png'),
      );
      await tester.drag(
        find.byType(CustomScrollView).last,
        const Offset(0, -700),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('preview/${name}_3.png'),
      );
    });
  }

  testWidgets('progress_interact', (tester) async {
    await pumpProgress(tester, seeded: true);
    await tester.tap(find.bySemanticsLabel(RegExp(r'balance \d+$')).at(2));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('preview/progress_day.png'),
    );
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('preview/progress_month.png'),
    );
  });

  testWidgets('progress_light', (tester) async {
    await pumpProgress(tester, seeded: true, light: true);
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('preview/progress_light.png'),
    );
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('preview/progress_light_2.png'),
    );
  });

  testWidgets('tasks_light', (tester) async {
    await pumpProgress(tester, seeded: false, light: true);
    await tester.tap(
      find.descendant(
        of: find.byType(GlassTabBar),
        matching: find.text('Tasks'),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('preview/tasks_light.png'),
    );
  });

  testWidgets('splash', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(
      CupertinoApp(home: SplashScreen(next: (_) => const SizedBox())),
    );
    await tester.pump(const Duration(milliseconds: 1500));
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('preview/splash.png'),
    );
  });
}
