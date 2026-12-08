import 'day.dart';

/// Ce s-a întâmplat într-o zi: sarcini, mese, check-in. Se păstrează și după
/// ce sarcinile dispar din istoric, ca seriile și recenzia să aibă date.
class DayLog {
  const DayLog({
    this.tasksDone = 0,
    this.tasksTotal = 0,
    this.mealsEaten = 0,
    this.mealsPlanned = 0,
    this.proteinEaten = 0,
    this.kcalEaten = 0,
    this.checkedIn = false,
    this.mood,
    this.energy,
    this.note = '',
  });

  final int tasksDone;
  final int tasksTotal;
  final int mealsEaten;
  final int mealsPlanned;

  /// Proteine din mesele bifate ca mâncate (o porție de fiecare), în grame.
  final int proteinEaten;

  /// Calorii din mesele bifate ca mâncate (cu porția utilizatorului).
  final int kcalEaten;
  final bool checkedIn;

  /// 1 (rău) ... 5 (excelent).
  final int? mood;

  /// 1 (scăzută), 2 (ok), 3 (ridicată).
  final int? energy;
  final String note;

  int get items => tasksTotal + mealsPlanned;
  int get done => tasksDone + mealsEaten;

  /// Ziua contează pentru serie dacă a făcut check-in sau a bifat ceva.
  bool get active => checkedIn || done > 0;

  /// 0..1: cât din planul zilei a fost respectat.
  double get score {
    if (items == 0) return checkedIn ? 0.6 : 0;
    return (done / items).clamp(0, 1).toDouble();
  }

  bool get onPlan => items > 0 && done / items >= 0.7;
  bool get perfect => items > 0 && done >= items;

  int get xp => (checkedIn ? 10 : 0) + done * 5 + (perfect ? 20 : 0);

  DayLog copyWith({
    int? tasksDone,
    int? tasksTotal,
    int? mealsEaten,
    int? mealsPlanned,
    int? proteinEaten,
    int? kcalEaten,
    bool? checkedIn,
    int? mood,
    int? energy,
    String? note,
  }) => DayLog(
    tasksDone: tasksDone ?? this.tasksDone,
    tasksTotal: tasksTotal ?? this.tasksTotal,
    mealsEaten: mealsEaten ?? this.mealsEaten,
    mealsPlanned: mealsPlanned ?? this.mealsPlanned,
    proteinEaten: proteinEaten ?? this.proteinEaten,
    kcalEaten: kcalEaten ?? this.kcalEaten,
    checkedIn: checkedIn ?? this.checkedIn,
    mood: mood ?? this.mood,
    energy: energy ?? this.energy,
    note: note ?? this.note,
  );

  Map<String, dynamic> toJson() => {
    'td': tasksDone,
    'tt': tasksTotal,
    'me': mealsEaten,
    'mp': mealsPlanned,
    'pe': proteinEaten,
    'ke': kcalEaten,
    'ci': checkedIn,
    'mood': mood,
    'energy': energy,
    'note': note,
  };

  factory DayLog.fromJson(Map<String, dynamic> j) {
    int n(String k) => (j[k] as num?)?.toInt() ?? 0;
    return DayLog(
      tasksDone: n('td'),
      tasksTotal: n('tt'),
      mealsEaten: n('me'),
      mealsPlanned: n('mp'),
      proteinEaten: n('pe'),
      kcalEaten: n('ke'),
      checkedIn: (j['ci'] as bool?) ?? false,
      mood: (j['mood'] as num?)?.toInt(),
      energy: (j['energy'] as num?)?.toInt(),
      note: (j['note'] as String?) ?? '',
    );
  }
}

/// Insignele care pot fi deblocate.
enum Achievement {
  hello('First check-in', 'Complete your first daily check-in.'),
  warmingUp('3-day rhythm', 'Stay active three days in a row.'),
  fullWeek('Full week', 'Stay active seven days in a row.'),
  habitHero('30 days steady', 'Stay active thirty days in a row.'),
  perfectDay('Complete day', 'Finish everything planned for a day.'),
  planner('Week planned', 'Have meals planned for all of the next 7 days.'),
  stockedUp('Groceries sorted', 'Tick off a whole shopping list.'),
  proteinPro('Protein target', 'Reach your protein goal in a day.'),
  comeback('Back on track', 'Return after two quiet days.'),
  reflective('First review', 'Finish a weekly review.');

  const Achievement(this.title, this.description);

  final String title;
  final String description;
}

/// Calcule pe jurnal: serii, niveluri, zile ratate.
abstract final class JourneyMath {
  /// XP necesar pentru fiecare nivel (nivelul 1 începe de la 0).
  static const levelXp = [0, 60, 150, 280, 450, 700, 1000, 1400, 1900, 2500];

  static int level(int xp) {
    var level = 1;
    for (var i = 0; i < levelXp.length; i++) {
      if (xp >= levelXp[i]) level = i + 1;
    }
    return level;
  }

  /// 0..1 până la nivelul următor (1 la nivelul maxim).
  static double levelProgress(int xp) {
    final l = level(xp);
    if (l >= levelXp.length) return 1;
    final from = levelXp[l - 1];
    final to = levelXp[l];
    return ((xp - from) / (to - from)).clamp(0, 1).toDouble();
  }

  static int xpToNext(int xp) {
    final l = level(xp);
    if (l >= levelXp.length) return 0;
    return levelXp[l] - xp;
  }

  static bool _active(Map<String, DayLog> logs, DateTime d) =>
      logs[dayKey(d)]?.active ?? false;

  /// Scorul zilei (0–100): media dintre cât din plan e făcut, starea din
  /// check-in (dispoziție și energie) și proteinele față de obiectiv.
  /// Null până la primul check-in sau primul lucru bifat.
  static int? balance(DayLog l, int proteinGoal) {
    // Până nu faci nimic azi, nu există un scor (nu un „0” descurajant).
    if (!l.checkedIn && l.done == 0) return null;
    final parts = <double>[
      if (l.items > 0) l.score,
      if (l.checkedIn && l.mood != null)
        ((l.mood! - 1) / 4) * 0.6 + (((l.energy ?? 2) - 1) / 2) * 0.4,
      if (l.mealsPlanned > 0 && proteinGoal > 0)
        (l.proteinEaten / proteinGoal).clamp(0.0, 1.0),
    ];
    if (parts.isEmpty) return null;
    return (parts.reduce((a, b) => a + b) / parts.length * 100).round();
  }

  /// Seria curentă. Dacă azi încă nu e activ, seria de ieri rămâne valabilă
  /// până la sfârșitul zilei.
  static int streak(Map<String, DayLog> logs, DateTime today) {
    var d = dayStart(today);
    if (!_active(logs, d)) d = addDays(d, -1);
    var n = 0;
    while (_active(logs, d)) {
      n++;
      d = addDays(d, -1);
    }
    return n;
  }

  /// Cea mai lungă serie din tot jurnalul.
  static int bestStreak(Map<String, DayLog> logs) {
    final days =
        logs.entries
            .where((e) => e.value.active)
            .map((e) => parseDayKey(e.key))
            .whereType<DateTime>()
            .toList()
          ..sort();
    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final d in days) {
      run = prev != null && sameDay(addDays(prev, 1), d) ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  /// Zile consecutive fără activitate înainte de azi (0 dacă ieri a fost
  /// activ sau dacă utilizatorul e nou).
  static int missedDays(Map<String, DayLog> logs, DateTime today) {
    final hasHistory = logs.entries.any(
      (e) => e.value.active && e.key != dayKey(today),
    );
    if (!hasHistory) return 0;
    var d = addDays(dayStart(today), -1);
    var n = 0;
    while (!_active(logs, d) && n < 60) {
      n++;
      d = addDays(d, -1);
    }
    return n;
  }
}

/// Rezumatul unei săptămâni (7 zile care se termină în [end]) pentru
/// recenzia săptămânală.
class WeekSummary {
  WeekSummary._({
    required this.days,
    required this.logs,
    required this.proteinGoal,
  });

  factory WeekSummary.compute(
    Map<String, DayLog> all,
    DateTime end, {
    int proteinGoal = 90,
  }) {
    final last = dayStart(end);
    final days = [for (var i = 6; i >= 0; i--) addDays(last, -i)];
    return WeekSummary._(
      days: days,
      logs: [for (final d in days) all[dayKey(d)] ?? const DayLog()],
      proteinGoal: proteinGoal,
    );
  }

  final List<DateTime> days;
  final List<DayLog> logs;
  final int proteinGoal;

  int get activeDays => logs.where((l) => l.active).length;
  int get tasksDone => logs.fold(0, (s, l) => s + l.tasksDone);
  int get mealsEaten => logs.fold(0, (s, l) => s + l.mealsEaten);
  int get mealsPlanned => logs.fold(0, (s, l) => s + l.mealsPlanned);
  int get checkIns => logs.where((l) => l.checkedIn).length;
  int get perfectDays => logs.where((l) => l.perfect).length;
  int get xp => logs.fold(0, (s, l) => s + l.xp);
  bool get hasData => activeDays > 0;

  List<int?> get moods => [for (final l in logs) l.mood];

  double? get averageMood => _avg(logs.map((l) => l.mood));

  int? get bestDayIndex {
    int? best;
    for (var i = 0; i < logs.length; i++) {
      if (!logs[i].active) continue;
      if (best == null || logs[i].score >= logs[best].score) best = i;
    }
    return best;
  }

  int get proteinDays => logs
      .where((l) => l.mealsEaten > 0 && l.proteinEaten >= proteinGoal)
      .length;

  /// Media dispoziției în zilele cu planul respectat vs. restul.
  ({double onPlan, double offPlan})? get moodVsPlan {
    final on = _avg(logs.where((l) => l.onPlan).map((l) => l.mood));
    final off = _avg(logs.where((l) => !l.onPlan).map((l) => l.mood));
    if (on == null || off == null) return null;
    return (onPlan: on, offPlan: off);
  }

  static double? _avg(Iterable<int?> values) {
    final v = values.whereType<int>().toList();
    if (v.isEmpty) return null;
    return v.reduce((a, b) => a + b) / v.length;
  }

  /// Observația „ascunsă” din date: legătura dintre plan și dispoziție.
  String? get insight {
    final m = moodVsPlan;
    if (m == null) return null;
    final diff = m.onPlan - m.offPlan;
    if (diff.abs() < 0.3) {
      return 'Your mood stayed steady whether or not you followed the plan. '
          'Nice resilience.';
    }
    return diff > 0
        ? 'On days you followed your plan, your mood was '
              '${m.onPlan.toStringAsFixed(1)}/5 vs ${m.offPlan.toStringAsFixed(1)}/5. '
              'The plan works for you.'
        : 'Your mood was higher on lighter days '
              '(${m.offPlan.toStringAsFixed(1)} vs ${m.onPlan.toStringAsFixed(1)}). '
              'Maybe the plan is a bit too full.';
  }

  /// Ce a mers bine.
  List<String> get wins {
    final out = <String>[];
    if (activeDays >= 5) {
      out.add('You showed up on $activeDays of 7 days.');
    } else if (activeDays >= 3) {
      out.add('You were active on $activeDays days.');
    }
    if (tasksDone >= 3) out.add('You completed $tasksDone health tasks.');
    if (mealsEaten >= 5) out.add('You ate $mealsEaten planned meals.');
    if (checkIns >= 4) out.add('You checked in $checkIns times.');
    if (perfectDays > 0) {
      out.add(
        perfectDays == 1
            ? 'One perfect day with everything done.'
            : '$perfectDays perfect days with everything done.',
      );
    }
    if (proteinDays > 0) {
      out.add(
        'You hit your protein goal on $proteinDays '
        '${proteinDays == 1 ? 'day' : 'days'}.',
      );
    }
    final best = bestDayIndex;
    if (best != null && logs[best].items > 0) {
      out.add(
        '${weekdayNames[days[best].weekday - 1]} was your best day '
        '(${(logs[best].score * 100).round()}%).',
      );
    }
    if (out.isEmpty) {
      out.add('You opened the app and looked back. That counts.');
    }
    return out.take(4).toList();
  }

  /// Ce ajustăm săptămâna viitoare.
  List<String> get adjustments {
    final out = <String>[];
    final quiet = 7 - activeDays;
    if (quiet >= 3) {
      out.add('$quiet quiet days. Try one tiny daily goal you can’t fail.');
    }
    if (mealsPlanned > 0 && mealsEaten / mealsPlanned < 0.6) {
      out.add('Some planned meals were skipped. Plan fewer, simpler ones.');
    }
    final mood = averageMood;
    if (mood != null && mood < 3) {
      out.add('Mood was low-ish. Add one thing you enjoy to each day.');
    }
    final low = logs.where(
      (l) => l.mealsEaten > 0 && l.proteinEaten < proteinGoal,
    );
    if (low.length >= 3) {
      out.add(
        'Protein was under goal on ${low.length} days. '
        'Add a high-protein snack.',
      );
    }
    // Ziua cea mai grea (cu ceva planificat, dar puțin făcut).
    int? worst;
    for (var i = 0; i < logs.length; i++) {
      if (logs[i].items == 0) continue;
      if (worst == null || logs[i].score < logs[worst].score) worst = i;
    }
    if (worst != null && logs[worst].score < 0.5) {
      out.add(
        '${weekdayNames[days[worst].weekday - 1]} was the hardest. '
        'Prep the night before.',
      );
    }
    if (out.isEmpty) out.add('Keep the same rhythm. Maybe add one new habit.');
    return out.take(3).toList();
  }
}
