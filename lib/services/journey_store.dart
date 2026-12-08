import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../companion/brain.dart';
import '../models/day.dart';
import '../models/journey.dart';
import '../models/settings.dart';
import 'nudges.dart';
import 'plan_store.dart';
import 'settings_store.dart';
import 'task_store.dart';

/// Bucla de implicare: jurnalul zilelor, check-in-uri, serii, niveluri,
/// insigne și notificările personalizate. Ascultă sarcinile și planul de
/// mese și își actualizează singur ziua de azi.
class JourneyStore extends ChangeNotifier {
  JourneyStore({
    required this.tasks,
    required this.plan,
    required this.settings,
    this.engagement = const SilentEngagement(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const _key = 'journey_v1';

  final TaskStore tasks;
  final PlanStore plan;
  final SettingsStore settings;
  final EngagementNotifier engagement;
  final DateTime Function() _clock;

  final Map<String, DayLog> _logs = {};
  final Map<Achievement, DateTime> _unlocked = {};
  DateTime? _lastReview;
  Achievement? _fresh;
  int _celebrations = 0;
  bool _loaded = false;
  bool _listening = false;
  String? _lastNudges;
  bool _nudgesQueued = false;

  DateTime get now => _clock();
  bool get loaded => _loaded;
  Map<String, DayLog> get logs => Map.unmodifiable(_logs);
  DayLog get today => _logs[dayKey(now)] ?? const DayLog();
  Map<Achievement, DateTime> get unlocked => Map.unmodifiable(_unlocked);
  DateTime? get lastReview => _lastReview;

  /// Crește la fiecare motiv de sărbătoare (insignă, check-in, zi perfectă).
  int get celebrations => _celebrations;

  /// Ultima insignă deblocată, încă nearătată.
  Achievement? get freshAchievement => _fresh;
  void clearFresh() => _fresh = null;

  int get streak => JourneyMath.streak(_logs, now);
  int get bestStreak => JourneyMath.bestStreak(_logs);
  int get missedDays => JourneyMath.missedDays(_logs, now);
  int get xp =>
      _logs.values.fold(0, (s, l) => s + l.xp) + _unlocked.length * 25;
  int get level => JourneyMath.level(xp);

  WeekSummary get week =>
      WeekSummary.compute(_logs, now, proteinGoal: settings.value.proteinGoal);

  /// Recenzia e gata dacă există date și nu a fost făcută în ultimele 6 zile.
  bool get reviewReady {
    final last = _lastReview;
    final recent = last != null && now.difference(last).inDays < 6;
    return !recent && week.activeDays >= 2;
  }

  CompanionContext companionContext() {
    final pending = tasks.pending.where((t) => sameDay(t.dueAt, now)).toList();
    return CompanionContext(
      now: now,
      settings: settings.value,
      today: today,
      streak: streak,
      missedDays: missedDays,
      tasksLeft: pending.length,
      nextTask: pending.isEmpty ? null : pending.first.title,
      menu: plan.menuOn(now),
      justUnlocked: _fresh,
      reviewReady: reviewReady,
    );
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        _logs
          ..clear()
          ..addAll({
            for (final e in (j['logs'] as Map<String, dynamic>? ?? {}).entries)
              e.key: DayLog.fromJson(e.value as Map<String, dynamic>),
          });
        _unlocked.clear();
        (j['unlocked'] as Map<String, dynamic>? ?? {}).forEach((k, v) {
          final a = Achievement.values.asNameMap()[k];
          if (a != null) _unlocked[a] = DateTime.parse(v as String);
        });
        final lr = j['lastReview'] as String?;
        _lastReview = lr == null ? null : DateTime.parse(lr);
      } catch (_) {
        // Jurnal corupt: pornim de la zero.
      }
    }
    _loaded = true;
    if (!_listening) {
      _listening = true;
      tasks.addListener(_onSourceChanged);
      plan.addListener(_onSourceChanged);
      settings.addListener(_onSourceChanged);
    }
    await refresh();
  }

  void _onSourceChanged() => unawaited(refresh());

  /// Recalculează azi și ieri din sarcini și din plan, verifică insignele
  /// și reprogramează notificările dacă s-au schimbat.
  Future<void> refresh() async {
    if (!_loaded) return;
    var changed = false;
    if (tasks.loaded && plan.loaded) {
      for (final offset in const [0, -1]) {
        changed |= _recompute(addDays(dayStart(now), offset));
      }
    }
    changed |= _checkAchievements();
    notifyListeners();
    if (changed) await _save();
    _queueNudges();
  }

  bool _recompute(DateTime day) {
    final key = dayKey(day);
    final old = _logs[key] ?? const DayLog();
    final dayTasks = [
      ...tasks.pending,
      ...tasks.completed,
    ].where((t) => sameDay(t.dueAt, day));
    final menu = plan.menuOn(day);
    final eaten = menu.where((m) => m.$2.eaten);
    final next = old.copyWith(
      tasksTotal: dayTasks.length,
      tasksDone: dayTasks.where((t) => t.done).length,
      mealsPlanned: menu.length,
      mealsEaten: eaten.length,
      proteinEaten: eaten.fold<int>(0, (s, m) => s + m.$2.proteinOf(m.$3)),
      kcalEaten: eaten.fold<int>(0, (s, m) => s + m.$2.kcalOf(m.$3)),
    );
    if (jsonEncode(next.toJson()) == jsonEncode(old.toJson())) return false;
    if (!next.active && next.items == 0 && !_logs.containsKey(key)) {
      return false;
    }
    _logs[key] = next;
    return true;
  }

  /// Check-in-ul zilnic: dispoziția (1–5), energia (1–3) și o notiță.
  Future<void> checkIn({
    required int mood,
    required int energy,
    String note = '',
  }) async {
    final key = dayKey(now);
    final first = !today.checkedIn;
    _logs[key] = today.copyWith(
      checkedIn: true,
      mood: mood.clamp(1, 5),
      energy: energy.clamp(1, 3),
      note: note.trim(),
    );
    if (first) _celebrations++;
    await refresh();
    await _save();
  }

  /// Recenzia săptămânală terminată, cu obiectivul ales pentru săptămâna
  /// următoare.
  Future<void> completeReview(WeeklyFocus focus) async {
    _lastReview = now;
    _unlock(Achievement.reflective);
    await settings.update((s) => s.copyWith(focus: focus));
    await refresh();
    await _save();
  }

  Future<void> resetAll() async {
    _logs.clear();
    _unlocked.clear();
    _lastReview = null;
    _fresh = null;
    notifyListeners();
    await _save();
  }

  /// Cât mai e până la un reper: (acum, țintă).
  (int, int) progressOf(Achievement a) {
    final logs = _logs.values;
    final best = bestStreak;
    final goal = settings.value.proteinGoal;
    int has(bool v) => v ? 1 : 0;
    return switch (a) {
      Achievement.hello => (has(logs.any((l) => l.checkedIn)), 1),
      Achievement.warmingUp => (best.clamp(0, 3), 3),
      Achievement.fullWeek => (best.clamp(0, 7), 7),
      Achievement.habitHero => (best.clamp(0, 30), 30),
      Achievement.perfectDay => (has(logs.any((l) => l.perfect)), 1),
      Achievement.planner => (plan.plannedDays().clamp(0, 7), 7),
      Achievement.stockedUp => () {
        final lines = plan.loaded ? plan.shoppingList().toBuy : const [];
        if (lines.isEmpty) return (has(plan.shoppingComplete), 1);
        final done = lines.where((l) => plan.bought.contains(l.key)).length;
        return (done, lines.length);
      }(),
      Achievement.proteinPro => (
        logs
            .fold(0, (m, l) => l.proteinEaten > m ? l.proteinEaten : m)
            .clamp(0, goal),
        goal,
      ),
      Achievement.comeback => (0, 1),
      Achievement.reflective => (has(_lastReview != null), 1),
    };
  }

  bool _checkAchievements() {
    final logs = _logs.values;
    final best = bestStreak;
    final goal = settings.value.proteinGoal;
    final checks = <Achievement, bool>{
      Achievement.hello: logs.any((l) => l.checkedIn),
      Achievement.warmingUp: best >= 3,
      Achievement.fullWeek: best >= 7,
      Achievement.habitHero: best >= 30,
      Achievement.perfectDay: logs.any((l) => l.perfect),
      Achievement.planner: plan.loaded && plan.plannedDays() >= 7,
      Achievement.stockedUp: plan.loaded && plan.shoppingComplete,
      Achievement.proteinPro: logs.any(
        (l) => l.mealsEaten > 0 && l.proteinEaten >= goal,
      ),
      Achievement.comeback:
          today.active && JourneyMath.missedDays(_logs, now) >= 2,
    };
    var changed = false;
    checks.forEach((a, ok) {
      if (ok) changed |= _unlock(a);
    });
    return changed;
  }

  bool _unlock(Achievement a) {
    if (_unlocked.containsKey(a)) return false;
    _unlocked[a] = now;
    _fresh = a;
    _celebrations++;
    return true;
  }

  /// Notificările se recalculează după fiecare schimbare, dar sunt trimise
  /// sistemului doar dacă diferă de cele programate deja.
  void _queueNudges() {
    if (_nudgesQueued) return;
    _nudgesQueued = true;
    scheduleMicrotask(() async {
      _nudgesQueued = false;
      final nudges = NudgePlanner.plan(
        now: now,
        settings: settings.value,
        logs: _logs,
        streak: streak,
        menuOn: plan.menuOn,
      );
      final signature = nudges.join('\n');
      if (signature == _lastNudges) return;
      _lastNudges = signature;
      try {
        await engagement.replaceEngagement(nudges);
      } catch (e) {
        debugPrint('Could not schedule engagement notifications: $e');
      }
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'logs': {for (final e in _logs.entries) e.key: e.value.toJson()},
        'unlocked': {
          for (final e in _unlocked.entries)
            e.key.name: e.value.toIso8601String(),
        },
        'lastReview': _lastReview?.toIso8601String(),
      }),
    );
  }

  @override
  void dispose() {
    if (_listening) {
      tasks.removeListener(_onSourceChanged);
      plan.removeListener(_onSourceChanged);
      settings.removeListener(_onSourceChanged);
    }
    super.dispose();
  }
}
