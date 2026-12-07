# Tasks – health reminders, right on time

**Tasks** is a small, calm app for the healthy habits that are easy to forget:
your pills, a glass of water, a walk, going to bed on time, or a doctor's
appointment. Add a task, pick a time, and your phone reminds you exactly then.

<p align="center">
  <img src="docs/screenshots/intro.png" width="200" alt="Intro screen with a beating heart">
  <img src="docs/screenshots/list.png" width="200" alt="Today's tasks with a progress ring">
  <img src="docs/screenshots/editor.png" width="200" alt="Adding a new medication task">
  <img src="docs/screenshots/history.png" width="200" alt="History of deleted tasks">
</p>

## 📲 Download (Android)

### [⬇️ Download Tasks.apk](https://github.com/AluxDeveloper/HealthChecker/releases/latest/download/Tasks.apk)

Works on **Android 7.0 or newer**, about 53 MB.

1. Open the link above **on your phone** and download `Tasks.apk`.
2. Tap the downloaded file. Android will ask you to allow installing apps from
   this source (your browser or Files app): tap **Settings → Allow from this
   source**, then go back.
3. Tap **Install**, then **Open**.
4. Allow **notifications** when asked, otherwise you won't get reminders.

> Android may warn that the app is from an unknown developer. That's normal for
> apps installed outside Google Play: the app isn't on the Play Store.
> Tap **More details → Install anyway**.

**Updating:** download the new `Tasks.apk` from the same link and install it
over the old one. Your tasks are kept.

**iPhone:** there is no App Store version yet. You can run it on the iOS
Simulator from the source code (see [Run from source](#-run-from-source)).

## ✨ Features

- **Six health categories**, each with its own colour and icon: Medication,
  Hydration, Activity, Sleep, Appointment and General.
- **Reminders at the exact time.** Each task gets a notification at its date
  and hour, even when the app is closed. You can turn the reminder off per task.
- **Today at a glance.** A card at the top shows how many of today's tasks are
  done, with a progress ring and what's up next.
- **Quick times:** *In 1 hour*, *Tonight* or *Tomorrow* in one tap, or pick any
  date and time.
- **Check off** tasks with a tap, **swipe left** to delete them.
- **History** (🕒 button, top right). Deleted tasks and tasks whose time has
  passed stay there for **3 days**, with a countdown, and deleted ones can be
  **restored**. After 3 days they are removed for good, from the phone and from
  the cloud.
- **Cloud backup without an account.** Tasks are saved in the cloud
  automatically; there is nothing to sign up for.
- **Works offline.** Everything is stored on the phone first and synced when
  the internet is back.
- **Light and dark mode**: follow the phone, or pick Light or Dark in Settings.

### Vita, your assistant

- **A calm presence, not a cartoon.** On the *Today* tab, Vita is a softly
  glowing sphere drawn in code. It breathes slowly and shifts colour with the
  state of your day (steady, focused, supportive, accomplished, resting,
  attentive, open).
- **It never speaks out loud.** One short suggestion (at most ~90 characters)
  appears next to it, word by word. Tap the sphere for the next one.
- **Suggestions come from your real day**: a milestone reached, everything
  done, a few quiet days, late at night, no check-in yet, protein still low, a
  meal coming up, tasks left.
- **Balance score (0–100)** inside the sphere: plan completion, how you feel
  and protein, combined. It appears after the first check-in or ticked item.
- **One-minute reset**: hold the sphere for guided breathing (4 · 4 · 6). The
  sphere grows and shrinks with your breath, with a light tap on each phase.
- Rename it in **Settings → Assistant**.

### Meals and the automatic shopping list

- **7-day meal plan** from a built-in library of 19 healthy recipes, with
  calories, protein and cooking time. **Auto-plan** fills the empty slots with
  variety and follows your weekly focus (e.g. high-protein meals).
- **The shopping list builds itself**: ingredients from the plan are added up,
  multiplied by servings, grouped by aisle (vegetables, dairy, …), and whatever
  you already have in the **pantry** is subtracted. Tick items in the shop,
  then “Done shopping” puts them in the pantry. Copy the list to send it.

### Daily loop

- **Your day as an arc**: the day drawn as the sun’s path from 06:00 to
  midnight, with every meal and task as a point on it and the current time
  marked. Below it, the day’s timeline, where you tick things off.
- **Daily check-in** on a five-step scale (Rough to Great), energy and a note.
  Vita reacts while you choose.
- **Consistency, streaks and 10 milestones**, a 14-day balance trend, a
  12-week activity map and a mood chart on the *Progress* tab.
- **Personal notifications**, built from your plan: “Your 4-day streak is
  waiting”, “Had your protein today? Tonight’s salmon adds 38 g”, “Dinner takes
  35 min, start soon”. Times and types are set in Settings.
- **Weekly review** as a sequence of full-screen pages: active days, numbers, best day, mood
  trend, what worked, what to adjust, and next week’s focus. It also spots
  patterns, e.g. whether your mood is higher on days you follow the plan.

## 🔒 Your data

- The meal plan, pantry, check-ins, streaks and settings are stored **only on
  your phone** (not in the cloud yet).
- On first launch the app creates an **anonymous account** for your phone. No
  name, email or phone number is asked or stored.
- Your tasks are stored on your phone and in a cloud database
  ([Supabase](https://supabase.com), PostgreSQL). Database rules (row-level
  security) let each account see **only its own tasks**.
- Deleted and past tasks are erased automatically **3 days** later. The server
  runs this cleanup every hour, even if you never open the app again.
- Uninstalling the app also removes the anonymous account from your phone, so
  the tasks can no longer be recovered. They are erased from the cloud by the
  same 3-day rule.

## 🛠 Run from source

You need [Flutter](https://docs.flutter.dev/get-started/install) (stable
channel, Dart 3.14+). For Android you also need Android Studio with the Android
SDK; for iPhone you need a Mac with Xcode.

```bash
git clone https://github.com/AluxDeveloper/HealthChecker.git
cd HealthChecker
flutter pub get

flutter devices        # list emulators, simulators and phones
flutter run -d android # or: flutter run -d iphone
```

While it runs, press `r` for hot reload, `R` for hot restart and `q` to quit.

Run the tests:

```bash
flutter test
```

### Build the APK

```bash
flutter build apk --release
# → build/app/outputs/flutter-apk/app-release.apk
```

Release builds are signed with the key described in `android/key.properties`
(not in git):

```properties
storePassword=…
keyPassword=…
keyAlias=sarcini
storeFile=/absolute/path/to/your-release-key.jks
```

Without that file, the APK is signed with the local debug key. It installs fine,
but it can't be installed as an update over a version signed with a different
key. Keep the release key and its password backed up: you need the same key for
every future update.

### Use your own Supabase project

The app ships with the URL and *publishable* key of its Supabase project in
[`lib/config/supabase_config.dart`](lib/config/supabase_config.dart). The
publishable key is meant to be public; on its own it gives access to nothing.
To use your own project:

1. Create a project on [supabase.com](https://supabase.com).
2. In **Authentication → Sign In / Providers**, enable **Anonymous sign-ins**.
3. In **SQL Editor**, run [`database/schema.sql`](database/schema.sql). It
   creates the `tasks` table, the security rules, the history view and the
   hourly cleanup job (`pg_cron`). It is safe to run more than once.
4. Put your project URL and publishable key in `lib/config/supabase_config.dart`.

Never put the *secret* key or the database password in the app.

## 🧱 How it's built

| Part | Technology |
| --- | --- |
| App | [Flutter](https://flutter.dev), iOS-style (Cupertino) design |
| Reminders | `flutter_local_notifications` + `timezone` |
| Storage on the phone | `shared_preferences` |
| Cloud | [Supabase](https://supabase.com): PostgreSQL, anonymous auth, row-level security, `pg_cron` |

```
lib/
├── main.dart                     app start, Supabase setup, theme
├── models/                       task, meal plan, recipes, settings, day log
├── data/recipes.dart             the recipe library
├── companion/
│   ├── orb.dart                  Vita: the breathing sphere and its states
│   ├── companion_text.dart       the suggestion shown next to it
│   ├── brain.dart                which mood and tip, from real events
│   └── persona.dart              personality (+ system prompt for an AI later)
├── services/
│   ├── task_store.dart           task list, local saving, sync, cleanup
│   ├── supabase_task_remote.dart cloud sync through the Supabase API
│   ├── plan_store.dart           meal plan, pantry, shopping state
│   ├── shopping_list.dart        adds up, groups and subtracts the pantry
│   ├── journey_store.dart        check-ins, streaks, milestones
│   ├── nudges.dart               personal notifications for the next 7 days
│   ├── settings_store.dart       settings
│   └── notification_service.dart scheduled reminders
├── screens/                      Today, Tasks, Meals, Progress, Settings,
│                                 weekly review, breathing, pantry, history
├── widgets/                      day arc, cards, bars, charts
└── theme/                        colours, categories, date formatting
database/schema.sql               Supabase database: table, rules, cleanup
test/                             widget and logic tests
```

**Syncing:** every change is saved on the phone right away, then sent to
Supabase in the background. When the app starts, comes back to the foreground,
or once a minute while it's open, it merges the phone and the cloud. If the
same task was changed in both places, the most recent change wins.
