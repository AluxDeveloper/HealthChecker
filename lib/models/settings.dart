import 'package:cupertino_ui/cupertino_ui.dart';

import 'diet.dart';

/// Tema aleasă de utilizator.
enum ThemePreference { system, light, dark }

/// Obiectivul săptămânii; schimbă sfaturile avatarului și notificările.
enum WeeklyFocus { balance, protein, hydration, sleep, movement, calm }

extension WeeklyFocusStyle on WeeklyFocus {
  String get label => switch (this) {
    WeeklyFocus.balance => 'Balance',
    WeeklyFocus.protein => 'Protein',
    WeeklyFocus.hydration => 'Hydration',
    WeeklyFocus.sleep => 'Sleep',
    WeeklyFocus.movement => 'Movement',
    WeeklyFocus.calm => 'Calm',
  };

  IconData get icon => switch (this) {
    WeeklyFocus.balance => CupertinoIcons.circle_grid_hex,
    WeeklyFocus.protein => CupertinoIcons.bolt,
    WeeklyFocus.hydration => CupertinoIcons.drop,
    WeeklyFocus.sleep => CupertinoIcons.moon,
    WeeklyFocus.movement => CupertinoIcons.person_crop_circle_badge_checkmark,
    WeeklyFocus.calm => CupertinoIcons.wind,
  };

  String get description => switch (this) {
    WeeklyFocus.balance => 'A bit of everything, no pressure.',
    WeeklyFocus.protein => 'Hit your protein goal most days.',
    WeeklyFocus.hydration => 'Drink water regularly through the day.',
    WeeklyFocus.sleep => 'Wind down earlier, sleep more.',
    WeeklyFocus.movement => 'Move a little every day.',
    WeeklyFocus.calm => 'Less stress, more small pauses.',
  };
}

/// Toate setările aplicației, într-un obiect imutabil.
@immutable
class AppSettings {
  const AppSettings({
    this.userName = '',
    this.companionName = 'Vita',
    this.theme = ThemePreference.system,
    this.reduceMotion = false,
    this.haptics = true,
    this.checkInReminder = true,
    this.checkInHour = 9,
    this.checkInMinute = 0,
    this.smartNudges = true,
    this.weeklyReview = true,
    this.reviewWeekday = DateTime.sunday,
    this.proteinGoal = 90,
    this.household = 1,
    this.focus = WeeklyFocus.balance,
    this.onboarded = false,
    this.calorieTarget,
    this.body = const BodyProfile(),
    this.diet = const DietPrefs(),
  });

  final String userName;
  final String companionName;

  final ThemePreference theme;

  /// Animații reduse, în plus față de setarea sistemului.
  final bool reduceMotion;
  final bool haptics;

  final bool checkInReminder;
  final int checkInHour;
  final int checkInMinute;

  /// Notificări personalizate (proteine, apă, mese) după planul zilei.
  final bool smartNudges;
  final bool weeklyReview;

  /// 1 = luni ... 7 = duminică.
  final int reviewWeekday;

  /// Limita de jos a intervalului zilnic de proteine (ex. 120 = 120–130 g).
  final int proteinGoal;

  /// Caloriile alese de utilizator; `null` = cele recomandate.
  final int? calorieTarget;

  /// Datele corpului (pentru recomandări).
  final BodyProfile body;

  /// Cum se generează planul de mese.
  final DietPrefs diet;

  /// Câte persoane mănâncă (porții implicite la planificare).
  final int household;
  final WeeklyFocus focus;

  /// A trecut de prezentarea inițială (numele).
  final bool onboarded;

  /// Luminozitatea forțată sau `null` pentru „ca telefonul”.
  Brightness? get brightness => switch (theme) {
    ThemePreference.system => null,
    ThemePreference.light => Brightness.light,
    ThemePreference.dark => Brightness.dark,
  };

  /// Limita de sus a intervalului de proteine.
  int get proteinMax => proteinGoal + 10;

  /// Caloriile recomandate de model (sau valoarea implicită).
  int get recommendedCalories =>
      NutritionModel.recommendedCalories(body) ??
      NutritionModel.fallbackCalories;

  /// Caloriile folosite la planificare.
  int get calories => calorieTarget ?? recommendedCalories;

  String get displayName =>
      userName.trim().isEmpty ? 'friend' : userName.trim();

  AppSettings copyWith({
    String? userName,
    String? companionName,
    ThemePreference? theme,
    bool? reduceMotion,
    bool? haptics,
    bool? checkInReminder,
    int? checkInHour,
    int? checkInMinute,
    bool? smartNudges,
    bool? weeklyReview,
    int? reviewWeekday,
    int? proteinGoal,
    int? household,
    WeeklyFocus? focus,
    bool? onboarded,
    int? Function()? calorieTarget,
    BodyProfile? body,
    DietPrefs? diet,
  }) => AppSettings(
    userName: userName ?? this.userName,
    companionName: companionName ?? this.companionName,
    theme: theme ?? this.theme,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    haptics: haptics ?? this.haptics,
    checkInReminder: checkInReminder ?? this.checkInReminder,
    checkInHour: checkInHour ?? this.checkInHour,
    checkInMinute: checkInMinute ?? this.checkInMinute,
    smartNudges: smartNudges ?? this.smartNudges,
    weeklyReview: weeklyReview ?? this.weeklyReview,
    reviewWeekday: reviewWeekday ?? this.reviewWeekday,
    proteinGoal: proteinGoal ?? this.proteinGoal,
    household: household ?? this.household,
    focus: focus ?? this.focus,
    onboarded: onboarded ?? this.onboarded,
    calorieTarget: calorieTarget != null ? calorieTarget() : this.calorieTarget,
    body: body ?? this.body,
    diet: diet ?? this.diet,
  );

  Map<String, dynamic> toJson() => {
    'userName': userName,
    'companionName': companionName,
    'theme': theme.name,
    'reduceMotion': reduceMotion,
    'haptics': haptics,
    'checkInReminder': checkInReminder,
    'checkInHour': checkInHour,
    'checkInMinute': checkInMinute,
    'smartNudges': smartNudges,
    'weeklyReview': weeklyReview,
    'reviewWeekday': reviewWeekday,
    'proteinGoal': proteinGoal,
    'household': household,
    'focus': focus.name,
    'onboarded': onboarded,
    'calorieTarget': calorieTarget,
    'body': body.toJson(),
    'diet': diet.toJson(),
  };

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    const d = AppSettings();
    T pick<T>(String key, T fallback) {
      final v = j[key];
      return v is T ? v : fallback;
    }

    return AppSettings(
      userName: pick('userName', d.userName),
      companionName: switch (pick('companionName', d.companionName)) {
        'Lumi' => d.companionName,
        final n => n,
      },
      theme: ThemePreference.values.asNameMap()[j['theme']] ?? d.theme,
      reduceMotion: pick('reduceMotion', d.reduceMotion),
      haptics: pick('haptics', d.haptics),
      checkInReminder: pick('checkInReminder', d.checkInReminder),
      checkInHour: pick('checkInHour', d.checkInHour),
      checkInMinute: pick('checkInMinute', d.checkInMinute),
      smartNudges: pick('smartNudges', d.smartNudges),
      weeklyReview: pick('weeklyReview', d.weeklyReview),
      reviewWeekday: pick('reviewWeekday', d.reviewWeekday),
      proteinGoal: pick('proteinGoal', d.proteinGoal).clamp(40, 250),
      household: pick('household', d.household),
      focus: WeeklyFocus.values.asNameMap()[j['focus']] ?? d.focus,
      onboarded: pick('onboarded', d.onboarded),
      calorieTarget: switch (j['calorieTarget']) {
        final int v
            when v >= NutritionModel.minCalories &&
                v <= NutritionModel.maxCalories =>
          v,
        _ => null,
      },
      body: j['body'] is Map<String, dynamic>
          ? BodyProfile.fromJson(j['body'] as Map<String, dynamic>)
          : d.body,
      diet: j['diet'] is Map<String, dynamic>
          ? DietPrefs.fromJson(j['diet'] as Map<String, dynamic>)
          : d.diet,
    );
  }
}
