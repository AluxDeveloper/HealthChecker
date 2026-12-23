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
import '../widgets/glass.dart';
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
  int _index = 0;
  late final AppLifecycleListener _lifecycle;

  /// Navigarea fiecărui tab, ca să poată reveni la pagina de început.
  final _navigators = [
    for (final _ in AppTab.values) GlobalKey<NavigatorState>(),
  ];

  /// Taburile deschise măcar o dată (celelalte nu se construiesc încă).
  final _opened = <int>{0};

  @override
  void initState() {
    super.initState();
    // Ziua se poate schimba cât aplicația stă în fundal.
    _lifecycle = AppLifecycleListener(onResume: widget.journey.refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (widget.settings.value.haptics) Haptics.selection();
    if (i == _index) {
      // ca pe iPhone: tabul deja ales revine la prima lui pagină
      _navigators[i].currentState?.popUntil((r) => r.isFirst);
      return;
    }
    setState(() {
      _index = i;
      _opened.add(i);
    });
  }

  void _go(AppTab tab) => _select(tab.index);

  Widget _page(AppTab tab) => switch (tab) {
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
  };

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // Paginile trec pe sub bara de sticlă, dar știu cât loc ocupă ea jos.
    final inset = GlassTabBar.inset(context);
    final inner = mq.copyWith(
      padding: mq.padding.copyWith(bottom: inset),
      viewPadding: mq.viewPadding.copyWith(bottom: inset),
    );
    return CupertinoPageScaffold(
      resizeToAvoidBottomInset: false,
      child: Stack(
        children: [
          for (final tab in AppTab.values)
            Positioned.fill(
              child: Offstage(
                offstage: tab.index != _index,
                child: TickerMode(
                  enabled: tab.index == _index,
                  child: !_opened.contains(tab.index)
                      ? const SizedBox.shrink()
                      : MediaQuery(
                          data: inner,
                          child: CupertinoTabView(
                            navigatorKey: _navigators[tab.index],
                            builder: (context) => _page(tab),
                          ),
                        ),
                ),
              ),
            ),
          Positioned(
            left: 18,
            right: 18,
            bottom: GlassTabBar.bottomGap(context),
            child: GlassTabBar(
              currentIndex: _index,
              onTap: _select,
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
          ),
        ],
      ),
    );
  }
}
