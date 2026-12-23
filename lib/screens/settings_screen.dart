import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/foods.dart';
import '../data/recipes.dart';
import '../companion/brain.dart';
import '../companion/orb.dart';
import '../companion/persona.dart';
import '../config/app_info.dart';
import '../models/day.dart';
import '../models/diet.dart';
import '../models/settings.dart';
import '../services/haptics.dart';
import '../services/journey_store.dart';
import '../services/notification_service.dart';
import '../services/plan_store.dart';
import '../services/settings_store.dart';
import '../theme/health.dart';
import '../widgets/sheets.dart';
import 'body_profile_screen.dart';
import 'diet_setup_screen.dart';
import 'food_prefs_screen.dart';
import 'my_kitchen_screen.dart';
import '../widgets/glass.dart';

/// Setările: profil, nutriție și planul de mese, asistent, aspect,
/// notificări, obiectiv, date și despre aplicație.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.plan,
    required this.journey,
    this.permissions,
  });

  final SettingsStore settings;
  final PlanStore plan;
  final JourneyStore journey;

  /// Permisiunea de notificări a sistemului (`null` în teste).
  final NotificationPermissions? permissions;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool? _notificationsAllowed;
  late final AppLifecycleListener _lifecycle;

  SettingsStore get settings => widget.settings;
  PlanStore get plan => widget.plan;

  @override
  void initState() {
    super.initState();
    _checkPermission();
    // După ce utilizatorul vine înapoi din Setările telefonului.
    _lifecycle = AppLifecycleListener(onResume: _checkPermission);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _checkPermission() async {
    final allowed = await widget.permissions?.granted();
    if (mounted && allowed != _notificationsAllowed) {
      setState(() => _notificationsAllowed = allowed);
    }
  }

  Future<void> _askPermission() async {
    final allowed = await widget.permissions?.request();
    if (!mounted) return;
    setState(() => _notificationsAllowed = allowed);
    if (allowed == false) {
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('Notifications are off'),
          content: const Text(
            'Open your phone’s Settings, find Tasks and allow notifications. '
            'Reminders start working right away.',
          ),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _set(AppSettings Function(AppSettings) f) {
    Haptics.selection();
    return settings.update(f);
  }

  /// Schimbă țintele și potrivește porțiile meselor deja planificate.
  Future<void> _setTargets(AppSettings Function(AppSettings) f) async {
    await _set(f);
    final n = await plan.refitPortions(settings.value);
    if (mounted && n > 0) {
      showToast(context, 'Portions of $n planned meals updated.');
    }
  }

  Future<String?> _askText({
    required String title,
    required String initial,
    required String placeholder,
  }) {
    final c = TextEditingController(text: initial);
    return showCupertinoDialog<String>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: c,
            autofocus: true,
            placeholder: placeholder,
            textCapitalization: TextCapitalization.words,
            maxLength: 30,
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context, c.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    ).whenComplete(c.dispose);
  }

  Future<void> _editCalories() async {
    final s = settings.value;
    final c = TextEditingController(text: '${s.calories}');
    final result = await showCupertinoDialog<int?>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Calories per day'),
        content: Column(
          children: [
            const SizedBox(height: 6),
            Text(
              'Recommended: ${thousands(s.recommendedCalories)} kcal'
              '${s.body.complete ? '' : ' (average adult)'}',
            ),
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: c,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              suffix: const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Text('kcal'),
              ),
            ),
          ],
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, -1),
            child: const Text('Use recommended'),
          ),
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context, int.tryParse(c.text) ?? 0),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    c.dispose();
    if (result == null || !mounted) return;
    if (result == -1) {
      await _setTargets((s) => s.copyWith(calorieTarget: () => null));
      return;
    }
    if (result < NutritionModel.minCalories ||
        result > NutritionModel.maxCalories) {
      showToast(
        context,
        'Choose between ${thousands(NutritionModel.minCalories)} and '
        '${thousands(NutritionModel.maxCalories)} kcal.',
      );
      return;
    }
    final recommended = settings.value.recommendedCalories;
    await _setTargets(
      (s) => s.copyWith(
        calorieTarget: () => result == recommended ? null : result,
      ),
    );
  }

  Future<void> _pickProtein() async {
    const steps = NutritionModel.proteinSteps;
    final s = settings.value;
    var index = steps.indexWhere((p) => p >= s.proteinGoal);
    if (index == -1) index = steps.length - 1;
    final recommended = NutritionModel.recommendedProtein(s.body);
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => PickerSheet(
        title: 'Protein per day',
        child: CupertinoPicker(
          itemExtent: 36,
          scrollController: FixedExtentScrollController(initialItem: index),
          onSelectedItemChanged: (i) => index = i,
          children: [
            for (final p in steps)
              Center(
                child: Text(
                  '${NutritionModel.proteinRange(p)}'
                  '${p == recommended ? '  · recommended' : ''}',
                ),
              ),
          ],
        ),
      ),
    );
    if (steps[index] != settings.value.proteinGoal) {
      await _setTargets((s) => s.copyWith(proteinGoal: steps[index]));
    }
  }

  Future<void> _pickTime(AppSettings s) async {
    var picked = DateTime(2024, 1, 1, s.checkInHour, s.checkInMinute);
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => PickerSheet(
        title: 'Check-in reminder',
        child: CupertinoDatePicker(
          mode: CupertinoDatePickerMode.time,
          use24hFormat: true,
          initialDateTime: picked,
          onDateTimeChanged: (d) => picked = d,
        ),
      ),
    );
    await _set(
      (s) => s.copyWith(checkInHour: picked.hour, checkInMinute: picked.minute),
    );
  }

  Future<void> _pickWeekday(AppSettings s) async {
    var day = s.reviewWeekday;
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => PickerSheet(
        title: 'Weekly review day',
        child: CupertinoPicker(
          itemExtent: 36,
          scrollController: FixedExtentScrollController(initialItem: day - 1),
          onSelectedItemChanged: (i) => day = i + 1,
          children: [for (final d in weekdayNames) Center(child: Text(d))],
        ),
      ),
    );
    await _set((s) => s.copyWith(reviewWeekday: day));
  }

  Future<void> _pickFocus() async {
    final f = await showCupertinoModalPopup<WeeklyFocus>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Weekly focus'),
        message: const Text('Tips and reminders follow your focus.'),
        actions: [
          for (final f in WeeklyFocus.values)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, f),
              child: Text(f.label),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (f != null) await _set((s) => s.copyWith(focus: f));
  }

  Future<void> _confirm({
    required String title,
    required String message,
    required String action,
    required Future<void> Function() run,
    required String done,
  }) async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (ok ?? false) {
      Haptics.heavy();
      await run();
      if (mounted) showToast(context, done);
    }
  }

  /// Toate datele salvate pe telefon, ca text (JSON), în clipboard.
  Future<void> _export() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, dynamic>{
      'app': 'PulsUp',
      'version': appVersion,
      'exportedAt': DateTime.now().toIso8601String(),
    };
    for (final key in const [
      'settings_v1',
      'plan_v1',
      'journey_v1',
      'tasks_v1',
      'my_recipes_v1',
      'my_foods_v1',
    ]) {
      final raw = prefs.getString(key);
      if (raw == null) continue;
      try {
        data[key.replaceAll('_v1', '')] = jsonDecode(raw);
      } catch (_) {
        data[key] = raw;
      }
    }
    final hidden = prefs.getStringList('hidden_recipes_v1');
    if (hidden != null && hidden.isNotEmpty) data['hidden_recipes'] = hidden;
    final allergens = prefs.getStringList('allergens_v1');
    if (allergens != null && allergens.isNotEmpty) {
      data['allergens'] = allergens;
    }
    await Clipboard.setData(
      ClipboardData(text: const JsonEncoder.withIndent('  ').convert(data)),
    );
    if (mounted) {
      showToast(context, 'Your data is copied. Paste it into a note or email.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    return CupertinoPageScaffold(
      backgroundColor: bg,
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final s = settings.value;
          String two(int n) => n.toString().padLeft(2, '0');
          final diet = s.diet;
          final notificationsOff = _notificationsAllowed == false;
          return CustomScrollView(
            slivers: [
              CupertinoSliverNavigationBar(
                largeTitle: const Text('Settings'),
                backgroundColor: bg.withValues(alpha: 0.85),
                border: null,
              ),
              SliverList.list(
                children: [
                  CupertinoListSection.insetGrouped(
                    header: const Text('Profile'),
                    children: [
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.person_fill,
                          Color(0xFF5B6B7F),
                        ),
                        title: const Text('Your name'),
                        additionalInfo: Text(
                          s.userName.isEmpty ? 'Not set' : s.userName,
                        ),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () async {
                          final v = await _askText(
                            title: 'Your name',
                            initial: s.userName,
                            placeholder: 'Name',
                          );
                          if (v != null) {
                            await _set(
                              (s) => s.copyWith(userName: v, onboarded: true),
                            );
                          }
                        },
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.person_crop_rectangle_fill,
                          Color(0xFF1D5FA8),
                        ),
                        title: const Text('Body details'),
                        subtitle: Text(s.body.summary),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) =>
                                BodyProfileScreen(settings: settings),
                          ),
                        ),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('Nutrition'),
                    footer: const _Footer(
                      'Changing calories or protein also updates the portions '
                      'of meals you have already planned.',
                    ),
                    children: [
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.flame_fill,
                          Color(0xFFE8730C),
                        ),
                        title: const Text('Calories per day'),
                        subtitle: Text(
                          s.calorieTarget == null
                              ? (s.body.complete
                                    ? 'Recommended for you'
                                    : 'Average adult · add body details')
                              : 'Set by you',
                        ),
                        additionalInfo: Text('${thousands(s.calories)} kcal'),
                        trailing: const CupertinoListTileChevron(),
                        onTap: _editCalories,
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.bolt_fill,
                          Color(0xFF1D5FA8),
                        ),
                        title: const Text('Protein per day'),
                        additionalInfo: Text(
                          NutritionModel.proteinRange(s.proteinGoal),
                        ),
                        trailing: const CupertinoListTileChevron(),
                        onTap: _pickProtein,
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.calendar_today,
                          Color(0xFF0E7C7B),
                        ),
                        title: const Text('Meal plan'),
                        subtitle: Text(
                          [
                            if (diet.fasting) '${diet.window.label} fasting',
                            diet.structure.label,
                          ].join(' · '),
                        ),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () async {
                          final r = await openDietSetup(
                            context,
                            settings: settings,
                            plan: plan,
                          );
                          if (!context.mounted || r == null) return;
                          showToast(
                            context,
                            r == DietSetupResult.generated
                                ? 'Your new plan is ready in Meals.'
                                : 'Plan preferences saved.',
                          );
                        },
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.hand_thumbsdown_fill,
                          Color(0xFFB5475B),
                        ),
                        title: const Text('Allergies & dislikes'),
                        subtitle: ValueListenableBuilder<int>(
                          valueListenable: Recipes.revision,
                          builder: (context, _, _) => Text(foodPrefsSummary()),
                        ),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () async {
                          final saved = await openFoodPrefs(
                            context,
                            settings: settings,
                            plan: plan,
                          );
                          if (!context.mounted || !saved) return;
                          showToast(context, 'Your choices are saved.');
                        },
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.book_fill,
                          Color(0xFFD08A2E),
                        ),
                        title: const Text('My recipes & products'),
                        subtitle: ValueListenableBuilder<int>(
                          valueListenable: Recipes.revision,
                          builder: (context, _, _) => Text(
                            Recipes.custom.isEmpty && Foods.custom.isEmpty
                                ? 'Add your own dishes'
                                : '${Recipes.custom.length} recipes · '
                                      '${Foods.custom.length} products',
                          ),
                        ),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => openMyKitchen(context, plan: plan),
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.person_2_fill,
                          Color(0xFF5B6B7F),
                        ),
                        title: const Text('People eating'),
                        subtitle: const Text('For cooking and shopping'),
                        trailing: _Stepper(
                          text: '${s.household}',
                          onMinus: s.household <= 1
                              ? null
                              : () => _set(
                                  (s) => s.copyWith(household: s.household - 1),
                                ),
                          onPlus: s.household >= 8
                              ? null
                              : () => _set(
                                  (s) => s.copyWith(household: s.household + 1),
                                ),
                        ),
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.sparkles,
                          Color(0xFF8E6C3A),
                        ),
                        title: const Text('Spices in shopping list'),
                        subtitle: const Text('Shown as optional'),
                        trailing: CupertinoSwitch(
                          value: diet.includeSpices,
                          onChanged: (v) => _set(
                            (s) => s.copyWith(
                              diet: s.diet.copyWith(includeSpices: v),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('Assistant'),
                    footer: _Footer(
                      '${s.companionName} never speaks out loud. Short '
                      'suggestions appear next to it, based on your real day.',
                    ),
                    children: [
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.circle_fill,
                          Color(0xFF14A38B),
                        ),
                        title: const Text('Name'),
                        additionalInfo: Text(s.companionName),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () async {
                          final v = await _askText(
                            title: 'Name your assistant',
                            initial: s.companionName,
                            placeholder: Persona.defaultName,
                          );
                          if (v != null) {
                            await _set(
                              (s) => s.copyWith(
                                companionName: v.isEmpty
                                    ? Persona.defaultName
                                    : v,
                              ),
                            );
                          }
                        },
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.info_circle_fill,
                          Color(0xFF4A5BDB),
                        ),
                        title: Text('About ${s.companionName}'),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) => _AboutCompanion(settings: settings),
                          ),
                        ),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('Appearance'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Theme',
                              style: TextStyle(
                                fontSize: 17,
                                color: CupertinoColors.label.resolveFrom(
                                  context,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: GlassSegmentedControl<ThemePreference>(
                                groupValue: s.theme,
                                onValueChanged: (v) => _set(
                                  (s) => s.copyWith(
                                    theme: v ?? ThemePreference.system,
                                  ),
                                ),
                                children: const {
                                  ThemePreference.system: Text('Auto'),
                                  ThemePreference.light: Text('Light'),
                                  ThemePreference.dark: Text('Dark'),
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.wand_stars,
                          Color(0xFF4C8FDB),
                        ),
                        title: const Text('Reduce motion'),
                        subtitle: const Text('Calmer, fewer animations'),
                        trailing: CupertinoSwitch(
                          value: s.reduceMotion,
                          onChanged: (v) =>
                              _set((s) => s.copyWith(reduceMotion: v)),
                        ),
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.hand_draw_fill,
                          Color(0xFF8E8E93),
                        ),
                        title: const Text('Haptics'),
                        subtitle: const Text('Light vibration when you tap'),
                        trailing: CupertinoSwitch(
                          value: s.haptics,
                          onChanged: (v) => _set((s) => s.copyWith(haptics: v)),
                        ),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('Notifications'),
                    footer: const _Footer(
                      'Reminders are personal: they use your plan, your streak '
                      'and your weekly focus, not generic messages.',
                    ),
                    children: [
                      if (notificationsOff)
                        CupertinoListTile(
                          leading: const _Icon(
                            CupertinoIcons.exclamationmark_triangle_fill,
                            Color(0xFFFF9500),
                          ),
                          title: const Text('Notifications are off'),
                          subtitle: const Text(
                            'Tap to allow them, or enable them in Settings',
                          ),
                          trailing: const CupertinoListTileChevron(),
                          onTap: _askPermission,
                        ),
                      CupertinoListTile(
                        leading: _Icon(
                          CupertinoIcons.bell_fill,
                          HealthColors.crimson.resolveFrom(context),
                        ),
                        title: const Text('Daily check-in'),
                        trailing: CupertinoSwitch(
                          value: s.checkInReminder,
                          onChanged: (v) =>
                              _set((s) => s.copyWith(checkInReminder: v)),
                        ),
                      ),
                      if (s.checkInReminder)
                        CupertinoListTile(
                          leading: const SizedBox(width: 28),
                          title: const Text('Time'),
                          additionalInfo: Text(
                            '${two(s.checkInHour)}:${two(s.checkInMinute)}',
                          ),
                          trailing: const CupertinoListTileChevron(),
                          onTap: () => _pickTime(s),
                        ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.lightbulb_fill,
                          Color(0xFFFFB238),
                        ),
                        title: const Text('Meal & protein reminders'),
                        subtitle: const Text(
                          'Protein check, time to start cooking',
                        ),
                        trailing: CupertinoSwitch(
                          value: s.smartNudges,
                          onChanged: (v) =>
                              _set((s) => s.copyWith(smartNudges: v)),
                        ),
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.calendar,
                          Color(0xFF7E4BD8),
                        ),
                        title: const Text('Weekly review'),
                        trailing: CupertinoSwitch(
                          value: s.weeklyReview,
                          onChanged: (v) =>
                              _set((s) => s.copyWith(weeklyReview: v)),
                        ),
                      ),
                      if (s.weeklyReview)
                        CupertinoListTile(
                          leading: const SizedBox(width: 28),
                          title: const Text('Day'),
                          additionalInfo: Text(
                            '${weekdayNames[s.reviewWeekday - 1]}, 19:00',
                          ),
                          trailing: const CupertinoListTileChevron(),
                          onTap: () => _pickWeekday(s),
                        ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('Goals'),
                    children: [
                      CupertinoListTile(
                        leading: _Icon(s.focus.icon, const Color(0xFF14A38B)),
                        title: const Text('Weekly focus'),
                        subtitle: Text(s.focus.description),
                        additionalInfo: Text(s.focus.label),
                        trailing: const CupertinoListTileChevron(),
                        onTap: _pickFocus,
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('Your data'),
                    footer: const _Footer(
                      'Meal plan, pantry and progress are stored on this phone. '
                      'Tasks are also backed up in the cloud.',
                    ),
                    children: [
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.square_arrow_up,
                          Color(0xFF1D5FA8),
                        ),
                        title: const Text('Export my data'),
                        subtitle: const Text('Copies everything as text'),
                        onTap: _export,
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.cart_fill_badge_minus,
                          Color(0xFFFF453A),
                        ),
                        title: const Text('Reset meal plan & pantry'),
                        onTap: () => _confirm(
                          title: 'Reset meal plan?',
                          message:
                              'All planned meals, the pantry and the shopping '
                              'list are removed. Your preferences stay.',
                          action: 'Reset',
                          run: plan.resetAll,
                          done: 'Meal plan and pantry cleared.',
                        ),
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.arrow_counterclockwise,
                          Color(0xFFFF453A),
                        ),
                        title: const Text('Reset progress'),
                        subtitle: const Text(
                          'Check-ins, streaks and milestones',
                        ),
                        onTap: () => _confirm(
                          title: 'Reset progress?',
                          message:
                              'Your history, streaks and milestones are '
                              'deleted. This can’t be undone.',
                          action: 'Reset',
                          run: widget.journey.resetAll,
                          done: 'Progress reset.',
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(32, 4, 32, 40),
                    child: Text(
                      'PulsUp · version $appVersion\n'
                      'Nutrition values are estimates and not medical advice.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: CupertinoColors.tertiaryLabel.resolveFrom(
                          context,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const TabBarSpace(extra: 0),
            ],
          );
        },
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 13,
      height: 1.35,
      color: CupertinoColors.secondaryLabel.resolveFrom(context),
    ),
  );
}

class _Icon extends StatelessWidget {
  const _Icon(this.icon, this.color);

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Icon(icon, size: 17, color: CupertinoColors.white),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.text, this.onMinus, this.onPlus});

  final String text;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(32, 32),
          onPressed: onMinus,
          child: const Icon(CupertinoIcons.minus_circle, semanticLabel: 'Less'),
        ),
        SizedBox(
          width: 40,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: CupertinoColors.label.resolveFrom(context),
            ),
          ),
        ),
        CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(32, 32),
          onPressed: onPlus,
          child: const Icon(CupertinoIcons.plus_circle, semanticLabel: 'More'),
        ),
      ],
    );
  }
}

/// Prezentarea asistentului: stările sferei și personalitatea.
class _AboutCompanion extends StatefulWidget {
  const _AboutCompanion({required this.settings});

  final SettingsStore settings;

  @override
  State<_AboutCompanion> createState() => _AboutCompanionState();
}

class _AboutCompanionState extends State<_AboutCompanion> {
  AvatarMood _mood = AvatarMood.happy;

  static const _names = {
    AvatarMood.happy: ('Steady', 'Things are on track.'),
    AvatarMood.thinking: ('Focused', 'A practical tip about your plan.'),
    AvatarMood.encouraging: ('Supportive', 'Something is left to do.'),
    AvatarMood.celebrating: ('Accomplished', 'A goal or milestone reached.'),
    AvatarMood.sleepy: ('Resting', 'Late evening, time to wind down.'),
    AvatarMood.worried: ('Attentive', 'A hard day or a few quiet days.'),
    AvatarMood.curious: ('Open', 'Waiting for your check-in.'),
  };

  @override
  Widget build(BuildContext context) {
    final s = widget.settings.value;
    final bg = CupertinoColors.systemGroupedBackground.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final (title, meaning) = _names[_mood]!;
    return CupertinoPageScaffold(
      backgroundColor: bg,
      navigationBar: CupertinoNavigationBar(
        middle: Text(s.companionName),
        backgroundColor: bg.withValues(alpha: 0.85),
        border: null,
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
          children: [
            Center(
              child: PresenceOrb(
                mood: _mood,
                size: 200,
                haptics: s.haptics,
                onTap: () {},
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              meaning,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: secondary),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in AvatarMood.values)
                  GestureDetector(
                    onTap: () {
                      if (s.haptics) Haptics.selection();
                      setState(() => _mood = m);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: m == _mood
                            ? OrbPalette.of(m).accent
                            : CupertinoColors.tertiarySystemFill.resolveFrom(
                                context,
                              ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _names[m]!.$1,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: m == _mood
                              ? CupertinoColors.white
                              : CupertinoColors.label.resolveFrom(context),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              margin: const EdgeInsets.only(top: 20),
              header: const Text('Personality'),
              children: [
                for (final (icon, title, text) in Persona.traits)
                  CupertinoListTile(
                    leading: Icon(
                      icon,
                      color: CupertinoColors.secondaryLabel.resolveFrom(
                        context,
                      ),
                    ),
                    title: Text(title),
                    subtitle: Text(text),
                  ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              margin: const EdgeInsets.only(top: 10),
              header: const Text('How it thinks'),
              footer: _Footer(
                'Suggestions come from on-device rules using your real data. '
                'The same personality is ready as a system prompt for an AI '
                'model later.',
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    Persona.systemPrompt(
                      name: s.companionName,
                      user: s.displayName,
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      fontFamily: 'Menlo',
                      color: CupertinoColors.label.resolveFrom(context),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
