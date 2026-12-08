import '../models/journey.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../models/settings.dart';
import 'persona.dart';

/// Stările avatarului (ca stările unei „state machine” Rive).
enum AvatarMood {
  happy,
  thinking,
  encouraging,
  celebrating,
  sleepy,
  worried,
  curious,
}

/// O replică a avatarului: textul de lângă el și starea animației.
class CompanionLine {
  const CompanionLine(this.mood, this.text);

  final AvatarMood mood;
  final String text;

  @override
  bool operator ==(Object other) =>
      other is CompanionLine && other.mood == mood && other.text == text;

  @override
  int get hashCode => Object.hash(mood, text);
}

/// Tot ce știe avatarul despre ziua utilizatorului.
class CompanionContext {
  const CompanionContext({
    required this.now,
    required this.settings,
    required this.today,
    this.streak = 0,
    this.missedDays = 0,
    this.tasksLeft = 0,
    this.nextTask,
    this.menu = const [],
    this.justUnlocked,
    this.reviewReady = false,
  });

  final DateTime now;
  final AppSettings settings;
  final DayLog today;
  final int streak;
  final int missedDays;
  final int tasksLeft;
  final String? nextTask;
  final List<(MealSlot, PlannedMeal, Recipe)> menu;
  final Achievement? justUnlocked;
  final bool reviewReady;
}

/// Alege ce spune avatarul, pe baza evenimentelor reale.
abstract final class CompanionBrain {
  static const _milestones = {3, 7, 14, 21, 30, 50, 75, 100, 150, 200, 365};

  /// Replica principală, după priorități: insignă nouă, zi perfectă,
  /// zile ratate, noapte, check-in, dispoziție, proteine, masă, sarcini.
  static CompanionLine headline(CompanionContext c) => _tone(c, _headline(c));

  static CompanionLine _headline(CompanionContext c) {
    final name = c.settings.displayName;
    final h = c.now.hour;
    final t = c.today;

    if (c.justUnlocked case final a?) {
      return CompanionLine(
        AvatarMood.celebrating,
        'Milestone reached: ${a.title}. Well done.',
      );
    }
    if (t.perfect) {
      return h >= 21
          ? const CompanionLine(
              AvatarMood.sleepy,
              'Everything is done for today. Time to recharge.',
            )
          : const CompanionLine(
              AvatarMood.celebrating,
              'Everything planned for today is done. Well managed.',
            );
    }
    if (c.missedDays >= 2 && !t.active) {
      return CompanionLine(
        AvatarMood.worried,
        'Welcome back, $name. No catching up needed, just one small step.',
      );
    }
    if (h >= 23 || h < 5) {
      return CompanionLine(
        AvatarMood.sleepy,
        'It’s late, $name. Sleep will do more for you than anything else now.',
      );
    }
    if (!t.checkedIn) {
      final hello = h < 12
          ? 'Good morning'
          : h < 18
          ? 'Good afternoon'
          : 'Good evening';
      final who = c.settings.userName.trim().isEmpty ? '' : ', $name';
      return CompanionLine(
        AvatarMood.curious,
        '$hello$who. How are you feeling today?',
      );
    }
    if ((t.mood ?? 3) <= 2 && t.done == 0) {
      return const CompanionLine(
        AvatarMood.encouraging,
        'A heavier day. Pick one small thing and let the rest wait.',
      );
    }
    if (_milestones.contains(c.streak) && t.active) {
      return CompanionLine(
        AvatarMood.celebrating,
        '${c.streak} days in a row. Consistency is what changes things.',
      );
    }
    final goal = c.settings.proteinGoal;
    final upcoming = [
      for (final m in c.menu)
        if (!m.$2.eaten) m,
    ];
    if (h >= 15 && t.proteinEaten < goal * 0.5 && upcoming.isNotEmpty) {
      final best = upcoming.reduce(
        (a, b) => a.$2.proteinOf(a.$3) >= b.$2.proteinOf(b.$3) ? a : b,
      );
      return CompanionLine(
        AvatarMood.thinking,
        'Protein so far: ${t.proteinEaten}/$goal g. '
        '${best.$3.name} adds ${best.$2.proteinOf(best.$3)} g.',
      );
    }
    final diet = c.settings.diet;
    for (final (slot, _, recipe) in upcoming) {
      final minutesTo = (diet.hourOf(slot) * 60) - (h * 60 + c.now.minute);
      if (minutesTo >= -30 && minutesTo <= 90) {
        return CompanionLine(
          AvatarMood.thinking,
          '${diet.labelOf(slot)} soon: ${recipe.name}, ${recipe.minutes} min.',
        );
      }
    }
    if (c.tasksLeft > 0) {
      return CompanionLine(
        AvatarMood.encouraging,
        c.tasksLeft == 1 && c.nextTask != null
            ? 'One task left: ${c.nextTask}.'
            : '${c.tasksLeft} tasks left. Start with the easiest one.',
      );
    }
    if (c.reviewReady) {
      return const CompanionLine(
        AvatarMood.happy,
        'Your weekly review is ready. Two minutes to see what worked.',
      );
    }
    if (h >= 21) {
      return const CompanionLine(
        AvatarMood.sleepy,
        'A good day. Dim the screens soon for deeper sleep.',
      );
    }
    return CompanionLine(AvatarMood.happy, _focusTips(c.settings.focus).first);
  }

  /// Replicile prin care trece avatarul când e atins: întâi cea principală,
  /// apoi sfaturi pentru obiectivul săptămânii și sfaturi generale.
  static List<CompanionLine> tips(CompanionContext c) {
    final lines = <CompanionLine>[_headline(c)];
    for (final tip in _focusTips(c.settings.focus)) {
      lines.add(CompanionLine(AvatarMood.thinking, tip));
    }
    if (c.streak > 1) {
      lines.add(
        CompanionLine(
          AvatarMood.encouraging,
          '${c.streak} active days in a row. Tomorrow makes ${c.streak + 1}.',
        ),
      );
    }
    lines.addAll(const [
      CompanionLine(AvatarMood.happy, 'Progress over perfection.'),
      CompanionLine(
        AvatarMood.curious,
        'Hold the circle for a one-minute breathing reset.',
      ),
      CompanionLine(
        AvatarMood.thinking,
        'Daily check-ins make the weekly patterns more accurate.',
      ),
    ]);
    return [
      for (final l in {...lines}) _tone(c, l),
    ];
  }

  static List<String> _focusTips(WeeklyFocus focus) => switch (focus) {
    WeeklyFocus.hydration => const [
      'A glass of water before each meal is an easy win.',
      'Tired? Sometimes it’s just thirst. Sip some water.',
    ],
    WeeklyFocus.protein => const [
      'Eggs or Greek yogurt at breakfast add about 15 g protein.',
      'Spread protein across meals rather than one big portion.',
    ],
    WeeklyFocus.sleep => const [
      'A steady bedtime matters more than a long lie-in.',
      'Dim the lights an hour before bed.',
    ],
    WeeklyFocus.movement => const [
      'A 10-minute walk after a meal steadies blood sugar.',
      'Take the stairs once today. Small inputs add up.',
    ],
    WeeklyFocus.calm => const [
      'A longer exhale than inhale calms the nervous system.',
      'Five minutes without the phone is a real break.',
    ],
    WeeklyFocus.balance => const [
      'Half a plate of vegetables is a simple, reliable rule.',
      'Prepare tomorrow’s lunch tonight to save a decision.',
    ],
  };

  static CompanionLine _tone(CompanionContext c, CompanionLine l) =>
      CompanionLine(l.mood, Persona.tone(l.text));
}
