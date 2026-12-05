import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/reminder.dart';

class ReminderNotifications {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<bool>? _initialization;
  Future<void> _queue = Future<void>.value();

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> _initialize() async {
    tz_data.initializeTimeZones();

    return await _plugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          ),
        ) ??
        false;
  }

  Future<bool> requestPermissions() async {
    if (!_isAndroid) return false;
    if (!await (_initialization ??= _initialize())) return false;

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (await android?.requestNotificationsPermission() != true) return false;
    return await android?.requestExactAlarmsPermission() == true;
  }

  Future<void> reconcile(
    List<Reminder> reminders, {
    required bool Function() isActive,
  }) {
    return _enqueue(() async {
      if (!_isAndroid || !isActive()) return;
      if (!await (_initialization ??= _initialize())) return;

      final now = DateTime.now();
      final desired = <String, _ScheduledAlert>{};

      for (final reminder in reminders) {
        if (reminder.id == null) continue;

        for (final alert in reminder.alerts) {
          final time = _alertTime(reminder.scheduledAt, alert);
          if (!time.isAfter(now)) continue;

          final payload =
              'reminder:${jsonEncode([reminder.id, alert.name, time.millisecondsSinceEpoch, reminder.title])}';

          desired[payload] = _ScheduledAlert(reminder.title, time);
        }
      }

      final pending = await _plugin.pendingNotificationRequests();
      final usedIds = {for (final request in pending) request.id};

      for (final request in pending) {
        if (!isActive()) return;

        final payload = request.payload;
        if (payload == null || !payload.startsWith('reminder:')) continue;

        if (desired.remove(payload) == null) {
          await _plugin.cancel(id: request.id);
          usedIds.remove(request.id);
        }
      }

      var id = 1;

      for (final entry in desired.entries) {
        if (!isActive()) return;
        if (!entry.value.time.isAfter(DateTime.now())) continue;
        while (usedIds.contains(id)) {
          id++;
        }

        await _plugin.zonedSchedule(
          id: id,
          title: entry.value.title,
          body: 'Open Student Reminder to view your schedule.',
          scheduledDate: tz.TZDateTime.from(entry.value.time, tz.UTC),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'scheduled_reminders',
              'Scheduled reminders',
              channelDescription:
                  'Alerts for events, appointments, and deadlines',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: entry.key,
        );

        usedIds.add(id);
      }
    });
  }

  Future<void> cancelAll() {
    return _enqueue(() async {
      if (!_isAndroid) return;
      if (await (_initialization ??= _initialize())) {
        await _plugin.cancelAll();
      }
    });
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  DateTime _alertTime(DateTime scheduledAt, ReminderAlert alert) {
    final local = scheduledAt.toLocal();
    final daysBefore = switch (alert) {
      ReminderAlert.weekBefore => 7,
      ReminderAlert.dayBefore => 1,
      ReminderAlert.atTime => 0,
    };

    return DateTime(
      local.year,
      local.month,
      local.day - daysBefore,
      local.hour,
      local.minute,
    );
  }
}

class _ScheduledAlert {
  const _ScheduledAlert(this.title, this.time);

  final String title;
  final DateTime time;
}
