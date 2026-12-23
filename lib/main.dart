import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'config/supabase_config.dart';

import 'screens/home_shell.dart';
import 'screens/splash_screen.dart';
import 'services/journey_store.dart';
import 'services/notification_service.dart';
import 'services/plan_store.dart';
import 'services/my_kitchen.dart';
import 'services/recipe_repository.dart';
import 'services/settings_store.dart';
import 'services/supabase_task_remote.dart';
import 'services/task_store.dart';
import 'theme/health.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Citește doar sesiunea salvată pe dispozitiv; nu așteaptă internetul.
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  final tasks = TaskStore(remote: SupabaseTaskRemote());
  final settings = SettingsStore();
  final plan = PlanStore();
  final journey = JourneyStore(
    tasks: tasks,
    plan: plan,
    settings: settings,
    engagement: NotificationService.instance,
  );
  // Setările (tema) înainte de primul cadru, ca să nu „clipească” tema.
  await settings.load();

  // Interfața apare imediat; cererea de permisiune pentru notificări
  // (care așteaptă răspunsul utilizatorului) vine abia după.
  runApp(
    SarciniApp(store: tasks, settings: settings, plan: plan, journey: journey),
  );
  await NotificationService.instance.init();
  // Opțiunile de dietă din webapp (în fundal; aplicația merge și fără ele).
  await MyKitchen.load();
  unawaited(RecipeRepository.load());
  await plan.load();
  await journey.load();
  await tasks.load();
}

class SarciniApp extends StatefulWidget {
  const SarciniApp({
    super.key,
    required this.store,
    this.settings,
    this.plan,
    this.journey,
    this.showSplash = true,
  });

  final TaskStore store;
  final SettingsStore? settings;
  final PlanStore? plan;
  final JourneyStore? journey;

  /// Animația de intrare cu inima care bate (dezactivată în teste).
  final bool showSplash;

  @override
  State<SarciniApp> createState() => _SarciniAppState();
}

class _SarciniAppState extends State<SarciniApp> {
  late final SettingsStore settings = widget.settings ?? SettingsStore();
  late final PlanStore plan = widget.plan ?? PlanStore();
  late final JourneyStore journey =
      widget.journey ??
      JourneyStore(tasks: widget.store, plan: plan, settings: settings);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final s = settings.value;
        Widget home(BuildContext _) => HomeShell(
          tasks: widget.store,
          settings: settings,
          plan: plan,
          journey: journey,
        );
        return CupertinoApp(
          title: 'PulsUp',
          debugShowCheckedModeBanner: false,
          locale: const Locale('en'),
          supportedLocales: const [Locale('en')],
          localizationsDelegates: const [
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: CupertinoThemeData(
            brightness: s.brightness,
            primaryColor: HealthColors.crimson,
          ),
          // „Animații reduse” din setări = la fel ca setarea sistemului.
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                disableAnimations: mq.disableAnimations || s.reduceMotion,
              ),
              child: child!,
            );
          },
          home: widget.showSplash
              ? SplashScreen(next: home)
              : Builder(builder: home),
        );
      },
    );
  }
}
