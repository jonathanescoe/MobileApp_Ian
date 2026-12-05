import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  tz_data.initializeTimeZones();
  runApp(const MaterialApp(home: NotificationTestScreen()));
}

class NotificationTestScreen extends StatefulWidget {
  const NotificationTestScreen({super.key});

  @override
  State<NotificationTestScreen> createState() => _NotificationTestScreenState();
}

class _NotificationTestScreenState extends State<NotificationTestScreen> {
  final _notifications = FlutterLocalNotificationsPlugin();
  late final Future<bool?> _initialized;
  bool _busy = false;
  String _status = 'Schedule a test alert, then press Android Home.';

  @override
  void initState() {
    super.initState();
    _initialized = _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }

  Future<void> _scheduleTest() async {
    setState(() => _busy = true);

    String status;
    try {
      if (await _initialized != true) {
        throw StateError('Could not initialize notifications.');
      }

      final android = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      if (android == null) {
        throw StateError('Run this test on the Android emulator.');
      }

      final notificationsAllowed = await android
          .requestNotificationsPermission();
      final exactAlarmsAllowed = notificationsAllowed == true
          ? await android.requestExactAlarmsPermission()
          : false;

      if (notificationsAllowed != true) {
        status = 'Allow notifications, then tap Schedule test alert again.';
      } else if (exactAlarmsAllowed != true) {
        status =
            'Allow Alarms & reminders in Android settings, then try again.';
      } else {
        await _notifications.zonedSchedule(
          id: 999999,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'reminder_test',
              'Reminder test',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          title: 'Student Reminder test',
          body: 'Your scheduled alert fired.',
          scheduledDate: tz.TZDateTime.now(tz.UTC)
              .add(const Duration(seconds: 15)),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        );
        status = 'Scheduled for 15 seconds from now. Press Android Home.';
      }
    } catch (error) {
      status = 'Could not schedule the alert: $error';
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = status;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notification test')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_status, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _scheduleTest,
                child: const Text('Schedule test alert'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
