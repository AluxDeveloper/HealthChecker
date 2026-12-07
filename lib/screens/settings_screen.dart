import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../companion/orb.dart';
import '../companion/brain.dart';
import '../companion/persona.dart';
import '../models/day.dart';
import '../models/settings.dart';
import '../services/journey_store.dart';
import '../services/plan_store.dart';
import '../services/settings_store.dart';
import '../theme/health.dart';

/// Setările: profil, avatar, aspect (temă deschisă/închisă, animații),
/// notificări, obiectivul săptămânii și datele.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.plan,
    required this.journey,
  });

  final SettingsStore settings;
  final PlanStore plan;
  final JourneyStore journey;

  Future<void> _set(AppSettings Function(AppSettings) f) {
    if (settings.value.haptics) HapticFeedback.selectionClick();
    return settings.update(f);
  }

  Future<String?> _askText(
    BuildContext context, {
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
    );
  }

  Future<void> _pickTime(BuildContext context, AppSettings s) async {
    var picked = DateTime(2024, 1, 1, s.checkInHour, s.checkInMinute);
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => _PickerSheet(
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

  Future<void> _pickWeekday(BuildContext context, AppSettings s) async {
    var day = s.reviewWeekday;
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => _PickerSheet(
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

  Future<void> _pickFocus(BuildContext context) async {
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

  Future<void> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required Future<void> Function() action,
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
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok ?? false) {
      HapticFeedback.heavyImpact();
      await action();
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
                            context,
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
                          CupertinoIcons.flame_fill,
                          Color(0xFFFF9F43),
                        ),
                        title: const Text('Daily protein goal'),
                        trailing: _Stepper(
                          text: '${s.proteinGoal} g',
                          onMinus: s.proteinGoal <= 40
                              ? null
                              : () => _set(
                                  (s) => s.copyWith(
                                    proteinGoal: s.proteinGoal - 5,
                                  ),
                                ),
                          onPlus: s.proteinGoal >= 250
                              ? null
                              : () => _set(
                                  (s) => s.copyWith(
                                    proteinGoal: s.proteinGoal + 5,
                                  ),
                                ),
                        ),
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.person_2_fill,
                          Color(0xFF0E7C7B),
                        ),
                        title: const Text('People eating'),
                        subtitle: const Text('Default servings when planning'),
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
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('Assistant'),
                    footer: _Footer(
                      '${s.companionName} never speaks out loud. Short suggestions '
                      'appear next to it, based on your real day.',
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
                            context,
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
                              child:
                                  CupertinoSlidingSegmentedControl<
                                    ThemePreference
                                  >(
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
                        trailing: CupertinoSwitch(
                          value: s.haptics,
                          onChanged: (v) => _set((s) => s.copyWith(haptics: v)),
                        ),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('Notifications'),
                    footer: _Footer(
                      'Reminders are personal: they use your plan, your streak and '
                      'your weekly focus, not generic messages.',
                    ),
                    children: [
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
                          onTap: () => _pickTime(context, s),
                        ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.lightbulb_fill,
                          Color(0xFFFFB238),
                        ),
                        title: const Text('Smart nudges'),
                        subtitle: const Text(
                          '“Had your protein today?”, dinner prep',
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
                          onTap: () => _pickWeekday(context, s),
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
                        onTap: () => _pickFocus(context),
                      ),
                    ],
                  ),
                  CupertinoListSection.insetGrouped(
                    header: const Text('Data'),
                    footer: _Footer(
                      'Meal plan, pantry and progress are stored on this phone. '
                      'Tasks are also backed up in the cloud.',
                    ),
                    children: [
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.cart_fill_badge_minus,
                          Color(0xFFFF453A),
                        ),
                        title: const Text('Reset meal plan & pantry'),
                        onTap: () => _confirm(
                          context,
                          title: 'Reset meal plan?',
                          message: 'All planned meals, the pantry and the shopping list are removed.',
                          action: plan.resetAll,
                        ),
                      ),
                      CupertinoListTile(
                        leading: const _Icon(
                          CupertinoIcons.arrow_counterclockwise,
                          Color(0xFFFF453A),
                        ),
                        title: const Text('Reset progress'),
                        subtitle: const Text(
                          'Check-ins, streaks, badges, garden',
                        ),
                        onTap: () => _confirm(
                          context,
                          title: 'Reset progress?',
                          message: 'Your garden goes back to a seed. This can’t be undone.',
                          action: journey.resetAll,
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                    child: Text(
                      'Tasks ❤️ · version 2.0',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: CupertinoColors.tertiaryLabel.resolveFrom(
                          context,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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
          width: 50,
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

class _PickerSheet extends StatelessWidget {
  const _PickerSheet({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        color: CupertinoColors.systemBackground.resolveFrom(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Row(
              children: [
                const SizedBox(width: 20),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: CupertinoColors.label.resolveFrom(context),
                    ),
                  ),
                ),
                CupertinoButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ],
            ),
            Expanded(child: child),
          ],
        ),
      ),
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
                      if (s.haptics) HapticFeedback.selectionClick();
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
