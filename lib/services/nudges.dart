import '../companion/persona.dart';
import '../models/day.dart';
import '../models/journey.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../models/settings.dart';

/// O notificare de implicare (check-in, proteine, recenzie), programată
/// dinainte, cu text personalizat.
class Nudge {
  const Nudge({
    required this.id,
    required this.when,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime when;
  final String title;
  final String body;

  @override
  String toString() => '$id@${when.toIso8601String()}:$title|$body';
}

/// Contractul pentru programarea notificărilor de implicare (înlocuibil în
/// teste).
abstract interface class EngagementNotifier {
  /// Înlocuiește toate notificările de implicare cu [nudges].
  Future<void> replaceEngagement(List<Nudge> nudges);
}

/// Nu face nimic (teste, platforme fără notificări).
class SilentEngagement implements EngagementNotifier {
  const SilentEngagement();

  @override
  Future<void> replaceEngagement(List<Nudge> nudges) async {}
}

/// Calculează notificările pentru următoarele zile, din planul real.
abstract final class NudgePlanner {
  /// ID-urile de la această valoare în sus sunt rezervate (sarcinile
  /// folosesc ID-uri mai mici, vezi `Task.newId`).
  static const baseId = 2100000000;

  static List<Nudge> plan({
    required DateTime now,
    required AppSettings settings,
    required Map<String, DayLog> logs,
    required int streak,
    required List<(MealSlot, PlannedMeal, Recipe)> Function(DateTime day)
    menuOn,
    int days = 7,
  }) {
    final out = <Nudge>[];
    final name = settings.displayName;
    final buddy = settings.companionName;
    String t(String s) => Persona.tone(s);
    void add(int id, DateTime when, String title, String body) {
      if (when.isAfter(now)) {
        out.add(Nudge(id: id, when: when, title: t(title), body: t(body)));
      }
    }

    for (var i = 0; i < days; i++) {
      final day = addDays(dayStart(now), i);
      final log = logs[dayKey(day)] ?? const DayLog();
      final menu = menuOn(day);
      final id = baseId + i * 10;

      // 1. Check-in zilnic
      if (settings.checkInReminder && !log.checkedIn) {
        final first = menu.isEmpty ? null : menu.first.$3;
        final futureStreak = i == 0 ? streak : 0;
        final body = futureStreak > 0
            ? '$name, your $futureStreak-day streak is waiting. '
                  '10 seconds to check in? 🔥'
            : first != null
            ? 'How did you sleep? ${first.name} is on today’s menu.'
            : 'Good morning, $name! How are you feeling today?';
        add(
          id,
          DateTime(
            day.year,
            day.month,
            day.day,
            settings.checkInHour,
            settings.checkInMinute,
          ),
          '$buddy 👋',
          body,
        );
      }

      if (!settings.smartNudges) continue;

      // 2. Proteine / obiectivul săptămânii, după-amiaza
      final afternoon = DateTime(day.year, day.month, day.day, 16);
      final proteinPlanned = menu.fold(0, (s, m) => s + m.$2.proteinOf(m.$3));
      if (menu.isNotEmpty &&
          (settings.focus == WeeklyFocus.protein ||
              settings.focus == WeeklyFocus.balance)) {
        if (log.proteinEaten < settings.proteinGoal) {
          final dinner = menu.where(
            (m) => m.$1 == MealSlot.dinner && !m.$2.eaten,
          );
          add(
            id + 1,
            afternoon,
            'Protein check 💪',
            dinner.isNotEmpty
                ? 'Had your protein today? Tonight’s ${dinner.first.$3.name} '
                      'adds ${dinner.first.$2.proteinOf(dinner.first.$3)} g.'
                : 'Had your protein today? Your plan has $proteinPlanned g '
                      'of ${settings.proteinGoal} g.',
          );
        }
      } else {
        final (title, body) = switch (settings.focus) {
          WeeklyFocus.hydration => (
            'Water break 💧',
            'Had a glass of water in the last 2 hours, $name?',
          ),
          WeeklyFocus.sleep => (
            'Evening plan 😴',
            'Aim for lights out by 23:00 tonight. $buddy believes in you.',
          ),
          WeeklyFocus.movement => (
            'Move a little 🚶',
            'A 10-minute walk now = better mood and sleep tonight.',
          ),
          WeeklyFocus.calm => (
            'Tiny pause 🧘',
            'Three slow breaths, $name. That’s the whole task.',
          ),
          _ => (
            'Protein check 💪',
            'Did you eat some protein today? Eggs, yogurt or beans all count.',
          ),
        };
        add(id + 1, afternoon, title, body);
      }

      // 3. Gătit: cina care cere timp
      for (final (slot, meal, recipe) in menu) {
        if (slot != MealSlot.dinner || meal.eaten || recipe.minutes < 25) {
          continue;
        }
        final hour = settings.diet.hourOf(slot);
        final start = DateTime(
          day.year,
          day.month,
          day.day,
          hour,
        ).subtract(Duration(minutes: recipe.minutes + 30));
        add(
          id + 2,
          start,
          '${settings.diet.labelOf(slot)}: ${recipe.name}',
          'Takes ${recipe.minutes} min. Start in half an hour to eat at '
              '$hour:00.',
        );
      }
    }

    // 4. Recenzia săptămânală
    if (settings.weeklyReview) {
      for (var i = 0; i < 7; i++) {
        final day = addDays(dayStart(now), i);
        if (day.weekday != settings.reviewWeekday) continue;
        final week = WeekSummary.compute(logs, now);
        add(
          baseId + 99,
          DateTime(day.year, day.month, day.day, 19),
          'Your week with $buddy is ready ✨',
          week.activeDays > 0
              ? '${week.activeDays} active days this week. '
                    'See what worked and what to tweak.'
              : 'A fresh week starts now. Let’s pick one small focus together.',
        );
        break;
      }
    }

    out.sort((a, b) => a.when.compareTo(b.when));
    return out;
  }
}
