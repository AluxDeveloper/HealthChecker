import 'package:flutter_test/flutter_test.dart';
import 'package:sarcini/companion/brain.dart';
import 'package:sarcini/data/recipes.dart';
import 'package:sarcini/models/day.dart';
import 'package:sarcini/models/journey.dart';
import 'package:sarcini/models/meal_plan.dart';
import 'package:sarcini/models/nutrition.dart';
import 'package:sarcini/models/settings.dart';
import 'package:sarcini/models/task.dart';
import 'package:sarcini/services/journey_store.dart';
import 'package:sarcini/services/nudges.dart';
import 'package:sarcini/services/plan_store.dart';
import 'package:sarcini/services/settings_store.dart';
import 'package:sarcini/services/shopping_list.dart';
import 'package:sarcini/services/task_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_test.dart' show FakeNotifier;

/// Miercuri, 2 decembrie 2026, ora 10:00.
final now = DateTime(2026, 12, 2, 10);

class RecordingEngagement implements EngagementNotifier {
  List<Nudge> last = [];
  int calls = 0;

  @override
  Future<void> replaceEngagement(List<Nudge> nudges) async {
    last = nudges;
    calls++;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('lista de cumpărături', () {
    test('adună, înmulțește cu porțiile, grupează și scade cămara', () {
      final plan = {
        dayKey(now): {
          // 3 ouă / porție × 2 porții = 6
          MealSlot.breakfast: const PlannedMeal(
            recipeId: 'veggie-omelette',
            servings: 2,
          ),
          // 2 ouă
          MealSlot.snack: const PlannedMeal(recipeId: 'boiled-eggs'),
          // mâncată: nu mai intră în listă
          MealSlot.dinner: const PlannedMeal(
            recipeId: 'salmon-broccoli',
            eaten: true,
          ),
        },
        dayKey(addDays(now, 1)): {
          MealSlot.lunch: const PlannedMeal(recipeId: 'chicken-quinoa'),
        },
        // în afara intervalului de 2 zile
        dayKey(addDays(now, 5)): {
          MealSlot.lunch: const PlannedMeal(recipeId: 'tuna-wrap'),
        },
      };

      final list = ShoppingList.build(
        plan: plan,
        recipes: Recipes.byId,
        from: now,
        days: 2,
        pantry: {
          'tomatoes': const PantryItem(
            name: 'Tomatoes',
            amount: 1,
            unit: Unit.pcs,
          ),
          'olive oil': const PantryItem(
            name: 'Olive oil',
            amount: 0,
            unit: Unit.ml,
            always: true,
          ),
        },
      );

      ShoppingLine line(String name) =>
          [...list.toBuy, ...list.atHome].firstWhere((l) => l.name == name);

      expect(list.mealCount, 3);
      expect(line('Eggs').needed, 8);
      expect(line('Eggs').usedIn, hasLength(2));
      // roșii: 2 (omletă ×2) + 1 (ouă) + 1 (quinoa) = 4, am 1 → 3
      expect(line('Tomatoes').needed, 4);
      expect(line('Tomatoes').toBuy, 3);
      expect(line('Tomatoes').partlyCovered, isTrue);
      // ulei „mereu acasă”
      expect(list.atHome.map((l) => l.name), contains('Olive oil'));
      // somonul (mâncat) și wrap-ul (ziua 6) nu apar
      expect(list.toBuy.where((l) => l.name == 'Salmon fillet'), isEmpty);
      expect(list.toBuy.where((l) => l.name == 'Tuna (canned)'), isEmpty);
      // lămâia: 0,5 bucăți → se cumpără una întreagă
      expect(line('Lemon').toBuy, 1);
      // ordinea raioanelor urmează enum-ul
      final aisles = list.sections.map((s) => s.aisle.index).toList();
      expect(aisles, [...aisles]..sort());
      expect(list.toText(), contains('\nDairy & eggs\n'));
    });

    test('formatarea cantităților', () {
      expect(formatAmount(450, Unit.g), '450 g');
      expect(formatAmount(1250, Unit.g), '1.3 kg');
      expect(formatAmount(12, Unit.ml), '15 ml');
      expect(formatAmount(1500, Unit.ml), '1.5 L');
      expect(formatAmount(1, Unit.pcs), '1 pc');
      expect(formatAmount(3, Unit.pcs), '3 pcs');
      expect(formatAmount(0.25, Unit.pcs), '1 pc');
    });
  });

  group('planul de mese', () {
    test('auto-plan umple golurile fără repetări și persistă', () async {
      final plan = PlanStore(clock: () => now);
      await plan.load();
      await plan.setMeal(
        now,
        MealSlot.breakfast,
        const PlannedMeal(recipeId: 'avocado-toast'),
      );
      final added = await plan.autoPlan(servings: 2);
      expect(added, 20); // 7 zile × 3 mese − cea aleasă deja
      expect(plan.mealsOn(now)[MealSlot.breakfast]!.recipeId, 'avocado-toast');
      for (var i = 1; i < 7; i++) {
        for (final slot in [
          MealSlot.breakfast,
          MealSlot.lunch,
          MealSlot.dinner,
        ]) {
          final a = plan.mealsOn(addDays(now, i - 1))[slot]!.recipeId;
          final b = plan.mealsOn(addDays(now, i))[slot]!.recipeId;
          expect(a, isNot(b), reason: 'aceeași rețetă două zile la rând');
        }
      }
      expect(plan.shoppingList().isEmpty, isFalse);

      final reloaded = PlanStore(clock: () => now);
      await reloaded.load();
      expect(reloaded.plannedMeals(), 21);
      expect(reloaded.mealsOn(addDays(now, 3))[MealSlot.dinner]!.servings, 2);
    });

    test('focusul pe proteine alege rețete bogate în proteine', () async {
      final plan = PlanStore(clock: () => now);
      await plan.load();
      await plan.autoPlan(focus: WeeklyFocus.protein);
      for (var i = 0; i < 7; i++) {
        for (final (_, _, r) in plan.menuOn(addDays(now, i))) {
          expect(r.highProtein, isTrue, reason: r.name);
        }
      }
    });

    test('„am deja” și „gata cumpărăturile” mută în cămară', () async {
      final plan = PlanStore(clock: () => now);
      await plan.load();
      await plan.setMeal(
        now,
        MealSlot.lunch,
        const PlannedMeal(recipeId: 'tuna-wrap'),
      );
      final tuna = plan.shoppingList().toBuy.firstWhere(
        (l) => l.name == 'Tuna (canned)',
      );
      await plan.markAtHome(tuna);
      expect(
        plan.shoppingList().toBuy.where((l) => l.name == 'Tuna (canned)'),
        isEmpty,
      );

      for (final l in plan.shoppingList().toBuy) {
        await plan.toggleBought(l.key);
      }
      expect(plan.shoppingComplete, isTrue);
      await plan.moveBoughtToPantry();
      expect(plan.shoppingList().isEmpty, isTrue);
      expect(plan.bought, isEmpty);
    });
  });

  group('serii și recenzie', () {
    Map<String, DayLog> logs(Map<int, DayLog> byOffset) => {
      for (final e in byOffset.entries) dayKey(addDays(now, e.key)): e.value,
    };
    const active = DayLog(checkedIn: true, mood: 4);

    test('seria numără zilele consecutive, azi poate lipsi încă', () {
      expect(
        JourneyMath.streak(logs({0: active, -1: active, -2: active}), now),
        3,
      );
      expect(JourneyMath.streak(logs({-1: active, -2: active}), now), 2);
      expect(JourneyMath.streak(logs({0: active, -2: active}), now), 1);
      expect(JourneyMath.streak(logs({-2: active}), now), 0);
      expect(
        JourneyMath.bestStreak(
          logs({-9: active, -8: active, -7: active, -1: active}),
        ),
        3,
      );
    });

    test('zilele ratate (utilizator nou = 0)', () {
      expect(JourneyMath.missedDays({}, now), 0);
      expect(JourneyMath.missedDays(logs({-1: active}), now), 0);
      expect(JourneyMath.missedDays(logs({-3: active}), now), 2);
    });

    test('nivelul crește cu XP', () {
      expect(JourneyMath.level(0), 1);
      expect(JourneyMath.level(60), 2);
      expect(JourneyMath.level(5000), JourneyMath.levelXp.length);
      expect(JourneyMath.levelProgress(105), closeTo(0.5, 0.01));
    });

    test('recenzia găsește ce a mers și ce ajustăm', () {
      final week = WeekSummary.compute(
        logs({
          0: const DayLog(
            checkedIn: true,
            mood: 5,
            tasksDone: 3,
            tasksTotal: 3,
          ),
          -1: const DayLog(
            checkedIn: true,
            mood: 4,
            mealsEaten: 3,
            mealsPlanned: 3,
            proteinEaten: 95,
          ),
          -2: const DayLog(
            checkedIn: true,
            mood: 2,
            tasksDone: 0,
            tasksTotal: 4,
          ),
          -3: const DayLog(
            checkedIn: true,
            mood: 2,
            mealsEaten: 1,
            mealsPlanned: 3,
            proteinEaten: 30,
          ),
        }),
        now,
      );
      expect(week.activeDays, 4);
      expect(week.perfectDays, 2);
      expect(
        weekdayNames[week.days[week.bestDayIndex!].weekday - 1],
        'Wednesday',
      );
      expect(week.wins.join(' '), contains('perfect days'));
      expect(week.adjustments.join(' '), contains('quiet days'));
      final m = week.moodVsPlan!;
      expect(m.onPlan, greaterThan(m.offPlan));
      expect(week.insight, contains('The plan works for you'));
    });
  });

  group('notificări personalizate', () {
    List<(MealSlot, PlannedMeal, Recipe)> menu(DateTime _) => [
      (
        MealSlot.breakfast,
        const PlannedMeal(recipeId: 'overnight-oats'),
        Recipes.byId['overnight-oats']!,
      ),
      (
        MealSlot.dinner,
        const PlannedMeal(recipeId: 'salmon-broccoli'),
        Recipes.byId['salmon-broccoli']!,
      ),
    ];

    test('check-in, proteine, gătit și recenzie, doar în viitor', () {
      final nudges = NudgePlanner.plan(
        now: now,
        settings: const AppSettings(
          userName: 'Ana',
          checkInHour: 9,
          reviewWeekday: DateTime.sunday,
        ),
        logs: {},
        streak: 4,
        menuOn: menu,
      );
      expect(nudges.every((n) => n.when.isAfter(now)), isTrue);
      expect(nudges.every((n) => n.id >= NudgePlanner.baseId), isTrue);
      expect(nudges.map((n) => n.id).toSet(), hasLength(nudges.length));
      // azi la 9:00 a trecut → primul check-in e mâine
      final checkIns = nudges.where((n) => n.when.hour == 9).toList();
      expect(checkIns, hasLength(6));
      expect(checkIns.first.body, contains('Overnight oats'));
      final protein = nudges.firstWhere((n) => n.title.startsWith('Protein'));
      expect(protein.when, DateTime(2026, 12, 2, 16));
      expect(protein.body, contains('Baked salmon with broccoli'));
      final cook = nudges.firstWhere((n) => n.title.startsWith('Dinner'));
      expect(cook.when, DateTime(2026, 12, 2, 18, 5));
      final review = nudges.firstWhere((n) => n.id == NudgePlanner.baseId + 99);
      expect(review.when, DateTime(2026, 12, 6, 19));
    });

    test('seria apare în textul de azi; tonul calm scoate emoji', () {
      final early = DateTime(2026, 12, 2, 7);
      final nudges = NudgePlanner.plan(
        now: early,
        settings: const AppSettings(
          userName: 'Ana',
          playfulTone: false,
          smartNudges: false,
        ),
        logs: {},
        streak: 4,
        menuOn: (_) => const [],
      );
      expect(
        nudges.first.body,
        'Ana, your 4-day streak is waiting. 10 seconds to check in?',
      );
      expect(nudges.any((n) => n.title.contains('👋')), isFalse);
    });

    test('fără check-in după ce l-ai făcut azi', () {
      final early = DateTime(2026, 12, 2, 7);
      final nudges = NudgePlanner.plan(
        now: early,
        settings: const AppSettings(),
        logs: {dayKey(early): const DayLog(checkedIn: true)},
        streak: 1,
        menuOn: (_) => const [],
      );
      expect(
        nudges.where((n) => sameDay(n.when, early) && n.when.hour == 9),
        isEmpty,
      );
    });
  });

  group('avatarul', () {
    CompanionContext ctx({
      DateTime? at,
      DayLog today = const DayLog(),
      int missed = 0,
      int streak = 0,
      int tasksLeft = 0,
      Achievement? unlocked,
    }) => CompanionContext(
      now: at ?? now,
      settings: const AppSettings(userName: 'Ana'),
      today: today,
      missedDays: missed,
      streak: streak,
      tasksLeft: tasksLeft,
      justUnlocked: unlocked,
    );

    test('starea vine din evenimente reale', () {
      expect(CompanionBrain.headline(ctx()).mood, AvatarMood.curious);
      expect(CompanionBrain.headline(ctx()).text, contains('Ana'));
      expect(CompanionBrain.headline(ctx(missed: 2)).mood, AvatarMood.worried);
      expect(
        CompanionBrain.headline(ctx(at: DateTime(2026, 12, 2, 23, 30))).mood,
        AvatarMood.sleepy,
      );
      const checked = DayLog(checkedIn: true, mood: 4);
      expect(
        CompanionBrain.headline(ctx(today: checked, tasksLeft: 2)).mood,
        AvatarMood.encouraging,
      );
      expect(
        CompanionBrain.headline(
          ctx(
            today: const DayLog(checkedIn: true, tasksDone: 2, tasksTotal: 2),
          ),
        ).mood,
        AvatarMood.celebrating,
      );
      expect(
        CompanionBrain.headline(ctx(today: checked, streak: 7)).text,
        contains('7 days in a row'),
      );
      final badge = CompanionBrain.headline(
        ctx(unlocked: Achievement.warmingUp),
      );
      expect(badge.mood, AvatarMood.celebrating);
      expect(badge.text, contains('3-day rhythm'));
    });

    test('replicile sunt scurte', () {
      final lines = CompanionBrain.tips(
        ctx(today: const DayLog(checkedIn: true, mood: 4), streak: 3),
      );
      expect(lines.length, greaterThan(4));
      for (final l in lines) {
        expect(l.text.length, lessThanOrEqualTo(90), reason: l.text);
      }
    });
  });

  group('bucla de implicare', () {
    test(
      'check-in, mese, sarcini → jurnal, serie, insigne, notificări',
      () async {
        // Sarcinile expiră după ora reală, deci aici „azi” e ziua de azi.
        final real = DateTime.now();
        final now = DateTime(real.year, real.month, real.day, 10);
        final tasks = TaskStore(notifier: FakeNotifier());
        final settings = SettingsStore(const AppSettings(proteinGoal: 40));
        final plan = PlanStore(clock: () => now);
        final engagement = RecordingEngagement();
        final journey = JourneyStore(
          tasks: tasks,
          plan: plan,
          settings: settings,
          engagement: engagement,
          clock: () => now,
        );
        await plan.load();
        await journey.load();
        await tasks.load();

        await tasks.add(
          Task(
            id: 5,
            title: 'Walk',
            dueAt: DateTime(now.year, now.month, now.day, 12),
          ),
        );
        await plan.setMeal(
          now,
          MealSlot.dinner,
          const PlannedMeal(recipeId: 'salmon-broccoli'),
        );
        await Future<void>.delayed(Duration.zero);
        expect(journey.today.items, 2);
        expect(journey.streak, 0);

        await journey.checkIn(mood: 4, energy: 3, note: 'rested');
        expect(journey.today.checkedIn, isTrue);
        expect(journey.streak, 1);
        expect(journey.unlocked.keys, contains(Achievement.hello));
        expect(journey.freshAchievement, Achievement.hello);

        await plan.toggleEaten(now, MealSlot.dinner);
        await tasks.toggleDone(tasks.pending.single);
        await Future<void>.delayed(Duration.zero);
        expect(journey.today.perfect, isTrue);
        expect(journey.today.proteinEaten, 38);
        expect(journey.unlocked.keys, containsAll([Achievement.perfectDay]));
        expect(journey.xp, greaterThan(50));

        await Future<void>.delayed(Duration.zero);
        expect(engagement.calls, greaterThan(0));
        expect(engagement.last, isNotEmpty);

        // persistă
        final again = JourneyStore(
          tasks: TaskStore(notifier: FakeNotifier()),
          plan: PlanStore(clock: () => now),
          settings: SettingsStore(),
          clock: () => now,
        );
        await again.load();
        expect(again.today.note, 'rested');
        expect(again.unlocked.keys, contains(Achievement.perfectDay));
      },
    );

    test('recenzia salvează focusul și deblochează insigna', () async {
      final settings = SettingsStore();
      final journey = JourneyStore(
        tasks: TaskStore(notifier: FakeNotifier()),
        plan: PlanStore(clock: () => now),
        settings: settings,
        clock: () => now,
      );
      await journey.load();
      await journey.completeReview(WeeklyFocus.sleep);
      expect(settings.value.focus, WeeklyFocus.sleep);
      expect(journey.unlocked.keys, contains(Achievement.reflective));
      expect(journey.reviewReady, isFalse);
    });
  });
}
