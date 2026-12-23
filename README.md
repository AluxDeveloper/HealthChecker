# PulsUp – health reminders, right on time

A calm daily health companion: reminders for medication and health tasks, a
7-day meal plan with an automatic shopping list, a short daily check-in and a
clear view of your progress.

<p align="center">
  <img src="docs/screenshots/today.png" width="240" alt="Today: the assistant and the balance score">
  <img src="docs/screenshots/day.png" width="240" alt="The day as an arc, with meals and tasks">
  <img src="docs/screenshots/breathe.png" width="240" alt="One-minute guided breathing">
</p>
<p align="center">
  <img src="docs/screenshots/meals.png" width="240" alt="7-day meal plan">
  <img src="docs/screenshots/shopping.png" width="240" alt="Shopping list grouped by aisle">
  <img src="docs/screenshots/progress.png" width="240" alt="Progress: balance trend and streaks">
</p>

## Download (Android)

### [Download PulsUp.apk](https://github.com/AluxDeveloper/HealthChecker/releases/latest/download/PulsUp.apk)

Android 7.0 or newer. Open the link on your phone, open the file and allow
installing from this source. To update, install the new file over the old one;
your data is kept.

## Features

| | |
| --- | --- |
| **Vita, the assistant** | A breathing sphere with one short suggestion at a time, based on your real day. Tap it for the next one. |
| **Balance score** | 0–100 each day: plan completion, how you feel and protein. |
| **Your day** | Meals and tasks on the sun's path from 06:00 to midnight; tick them off below. |
| **Reminders** | Six categories (medication, hydration, activity, sleep, appointment, general), notified at the exact time. |
| **Meals** | 7-day plan from 116 recipes (42 marked Recommended) plus your own; allergies and dislikes are asked before the first plan; a Recipes tab to search, remove and restore dishes; the shopping list adds up ingredients by aisle and subtracts your pantry. |
| **Check-in** | Mood, energy and a note in 10 seconds. |
| **Breathing** | One-minute guided reset (4 · 4 · 6). Hold the sphere to start. |
| **Progress** | A balance ring for the week or the month; tap any day for its details. Streak, food (calories or protein), mood, milestones and the weekly review. |
| **Design** | Red and black, with a floating glass tab bar and switches in the style of iOS 26, on iPhone and Android. |

## Your data

- Tasks are synced to [Supabase](https://supabase.com) through an anonymous
  account; each phone sees only its own tasks. Deleted and past tasks are
  erased after 3 days.
- Meals, check-ins, progress and settings stay on the phone.

## Run from source

Requires [Flutter](https://docs.flutter.dev/get-started/install) (Dart 3.14+).

```bash
git clone https://github.com/AluxDeveloper/HealthChecker.git
cd HealthChecker
flutter pub get
flutter run            # pick an emulator, simulator or phone
flutter test           # run the tests
flutter build apk --release
```

Release builds are signed with the key in `android/key.properties` (not in
git). Keep that key: every future update must be signed with it.

**Own Supabase project:** enable *Anonymous sign-ins*, run
[`database/schema.sql`](database/schema.sql) in the SQL Editor, and put your URL
and publishable key in
[`lib/config/supabase_config.dart`](lib/config/supabase_config.dart).

## Structure

```
lib/
├── companion/   Vita: sphere, suggestions, personality
├── screens/     Today, Tasks, Meals, Progress, Settings, review, breathing
├── services/    tasks + sync, meal plan, shopping list, progress, notifications
├── models/      task, recipes, meal plan, day log, settings
├── widgets/     day arc, cards, charts
└── theme/       colours and formatting
database/        Supabase schema, security rules, cleanup job
```

Built with Flutter (Cupertino design), `flutter_local_notifications`,
`shared_preferences` and Supabase.
