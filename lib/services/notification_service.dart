import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/task.dart';
import 'nudges.dart';
import '../theme/health.dart';

/// Contractul folosit de [TaskStore]; permite înlocuirea în teste.
abstract interface class TaskNotifier {
  Future<void> schedule(Task task);
  Future<void> cancel(int id);
  Future<void> resync(Iterable<Task> tasks);
}

/// Permisiunea de notificări a sistemului (înlocuibilă în teste).
abstract interface class NotificationPermissions {
  /// `true`/`false` dacă se știe, `null` pe platforme fără notificări.
  Future<bool?> granted();

  /// Cere permisiunea. Dacă a fost refuzată definitiv, sistemul nu mai
  /// întreabă și întoarce `false`.
  Future<bool?> request();
}

/// Programează și anulează notificările locale pentru sarcini.
class NotificationService
    implements TaskNotifier, EngagementNotifier, NotificationPermissions {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const _channelId = 'task_reminders';
  static const _channelName = 'Task reminders';
  static const _coachChannelId = 'companion_nudges';
  static const _coachChannelName = 'Companion check-ins';

  Future<void> init() async {
    tz_data.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Dacă fusul orar nu poate fi determinat, rămâne UTC.
    }

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );

    if (Platform.isAndroid) {
      await _android?.requestNotificationsPermission();
    }
  }

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool?> granted() async {
    try {
      if (Platform.isAndroid) return await _android?.areNotificationsEnabled();
      if (Platform.isIOS) return (await _ios?.checkPermissions())?.isEnabled;
    } catch (_) {
      // Pluginul nu e pornit (ex. în teste): nu știm.
    }
    return null;
  }

  @override
  Future<bool?> request() async {
    try {
      if (Platform.isAndroid) {
        return await _android?.requestNotificationsPermission();
      }
      if (Platform.isIOS) {
        return await _ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
      }
    } catch (_) {}
    return null;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> schedule(Task task) async {
    await cancel(task.id);
    if (!task.needsNotification) return;

    var mode = AndroidScheduleMode.exactAllowWhileIdle;
    if (Platform.isAndroid &&
        (await _android?.canScheduleExactNotifications()) == false) {
      mode = AndroidScheduleMode.inexactAllowWhileIdle;
    }

    await _plugin.zonedSchedule(
      id: task.id,
      title: task.title,
      body: task.notes.isEmpty ? task.category.reminderBody : task.notes,
      scheduledDate: tz.TZDateTime.from(task.dueAt, tz.local),
      androidScheduleMode: mode,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: 'Reminders at the scheduled time of your tasks',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: true,
          interruptionLevel: InterruptionLevel.active,
        ),
      ),
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  /// Reface programările sarcinilor (ex. la pornirea aplicației). Nu atinge
  /// notificările de implicare (ID-uri de la [NudgePlanner.baseId] în sus).
  @override
  Future<void> resync(Iterable<Task> tasks) async {
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (p.id < NudgePlanner.baseId) await _plugin.cancel(id: p.id);
    }
    for (final task in tasks) {
      await schedule(task);
    }
  }

  /// Înlocuiește notificările de implicare (check-in, proteine, recenzie).
  @override
  Future<void> replaceEngagement(List<Nudge> nudges) async {
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (p.id >= NudgePlanner.baseId) await _plugin.cancel(id: p.id);
    }
    for (final n in nudges) {
      await _plugin.zonedSchedule(
        id: n.id,
        title: n.title,
        body: n.body,
        scheduledDate: tz.TZDateTime.from(n.when, tz.local),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _coachChannelId,
            _coachChannelName,
            channelDescription:
                'Daily check-ins, personal tips and your weekly review',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentSound: true,
          ),
        ),
      );
    }
  }
}
