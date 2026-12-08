import 'package:cupertino_ui/cupertino_ui.dart';

import '../services/journey_store.dart';
import '../services/notification_service.dart';
import '../services/plan_store.dart';
import '../services/settings_store.dart';
import '../services/task_store.dart';
import 'meals_screen.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';
import 'tasks_screen.dart';
import 'today_screen.dart';
import '../services/haptics.dart';

/// Taburile aplicației.
enum AppTab { today, tasks, meals, progress, settings }

/// Structura principală: cinci taburi, fiecare cu navigarea lui.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.tasks,
    required this.settings,
    required this.plan,
    required this.journey,
  });

  final TaskStore tasks;
  final SettingsStore settings;
  final PlanStore plan;
  final JourneyStore journey;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _controller = CupertinoTabController();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Ziua se poate schimba cât aplicația stă în fundal.
    _lifecycle = AppLifecycleListener(onResume: widget.journey.refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _go(AppTab tab) {
    if (widget.settings.value.haptics) Haptics.selection();
    _controller.index = tab.index;
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoTabScaffold(
      controller: _controller,
      tabBar: CupertinoTabBar(
        onTap: (_) {
          if (widget.settings.value.haptics) Haptics.selection();
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.sun_max),
            activeIcon: Icon(CupertinoIcons.sun_max_fill),
            label: 'Today',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.checkmark_circle),
            activeIcon: Icon(CupertinoIcons.checkmark_circle_fill),
            label: 'Tasks',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.cart),
            activeIcon: Icon(CupertinoIcons.cart_fill),
            label: 'Meals',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.chart_bar),
            activeIcon: Icon(CupertinoIcons.chart_bar_fill),
            label: 'Progress',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.gear),
            activeIcon: Icon(CupertinoIcons.gear_solid),
            label: 'Settings',
          ),
        ],
      ),
      tabBuilder: (context, index) => CupertinoTabView(
        builder: (context) => switch (AppTab.values[index]) {
          AppTab.today => TodayScreen(
            tasks: widget.tasks,
            settings: widget.settings,
            plan: widget.plan,
            journey: widget.journey,
            onGo: _go,
          ),
          AppTab.tasks => TasksScreen(store: widget.tasks),
          AppTab.meals => MealsScreen(
            plan: widget.plan,
            settings: widget.settings,
            journey: widget.journey,
          ),
          AppTab.progress => ProgressScreen(
            journey: widget.journey,
            settings: widget.settings,
          ),
          AppTab.settings => SettingsScreen(
            settings: widget.settings,
            plan: widget.plan,
            journey: widget.journey,
            permissions: switch (widget.journey.engagement) {
              final NotificationPermissions p => p,
              _ => null,
            },
          ),
        },
      ),
    );
  }
}
