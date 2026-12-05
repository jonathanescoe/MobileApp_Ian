import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../photos/screens/photos_screen.dart';
import '../../users/repository/auth_repository.dart';
import '../../users/screens/login_screen.dart';
import '../models/reminder.dart';
import '../repository/reminder_repository.dart';
import '../services/reminder_notifications.dart';
import 'reminder_editor_screen.dart';

class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key, required this.username});

  final String username;

  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> {
  late final FirebaseAuth _auth;
  late final String _userId;
  late final ReminderRepository _repository;
  late final Timer _syncTimer;
  final _notifications = ReminderNotifications();

  List<Reminder> _reminders = [];
  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;
  bool _syncing = false;
  bool _syncAgain = false;
  bool _signingOut = false;
  bool _showWeek = false;
  int _loadRequest = 0;
  DateTime _weekStart = _mondayOf(DateTime.now());

  bool get _sessionActive =>
      mounted && !_signingOut && _auth.currentUser?.uid == _userId;

  @override
  void initState() {
    super.initState();
    _auth = ref.read(firebaseAuthProvider);
    _userId = _auth.currentUser!.uid;
    _repository = ReminderRepository(_userId);

    unawaited(_refresh());
    unawaited(_sync());
    _syncTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => unawaited(_sync()),
    );
  }

  @override
  void dispose() {
    _syncTimer.cancel();
    super.dispose();
  }

  static DateTime _mondayOf(DateTime date) {
    return DateTime(date.year, date.month, date.day - date.weekday + 1);
  }

  DateTime _weekDay(int offset) {
    return DateTime(_weekStart.year, _weekStart.month, _weekStart.day + offset);
  }

  Future<bool> _loadLocal() async {
    final request = ++_loadRequest;

    try {
      final reminders = await _repository.list();
      if (!_sessionActive || request != _loadRequest) return false;

      setState(() {
        _reminders = reminders;
        _loading = false;
        _loadFailed = false;
      });
      return true;
    } catch (error) {
      debugPrint('Could not read reminders: $error');
      if (!_sessionActive || request != _loadRequest) return false;

      setState(() {
        _loading = false;
        _loadFailed = true;
      });
      return false;
    }
  }

  Future<void> _refresh() async {
    if (await _loadLocal()) await _refreshAlerts();
  }

  Future<void> _refreshAlerts({String? failureMessage}) async {
    try {
      await _notifications.reconcile(
        _reminders,
        isActive: () => _sessionActive,
      );
    } catch (error) {
      debugPrint('Could not update reminder alerts: $error');
      if (failureMessage != null && _sessionActive) {
        _showMessage(failureMessage);
      }
    }
  }

  Future<void> _sync() async {
    if (!_sessionActive) return;
    if (_syncing) {
      _syncAgain = true;
      return;
    }

    _syncing = true;
    try {
      do {
        _syncAgain = false;
        await _repository.sync(isActive: () => _sessionActive);
        if (_sessionActive) await _refresh();
      } while (_syncAgain && _sessionActive);
    } catch (error) {
      debugPrint('Reminder sync will retry: $error');
    } finally {
      _syncing = false;
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _openPhotos() {
    if (!_sessionActive) return;

    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            PhotosScreen(userId: _userId, username: widget.username),
      ),
    );
  }

  Future<void> _signOut() async {
    if (!_sessionActive || _saving) return;
    Navigator.of(context).pop();
    setState(() => _signingOut = true);

    try {
      await _notifications.cancelAll();
      await _auth.signOut();
    } catch (error) {
      debugPrint('Could not sign out: $error');
      if (!mounted) return;
      setState(() => _signingOut = false);
      _showMessage('Could not sign out. Try again.');
      unawaited(_refreshAlerts());
    }
  }

  Future<void> _writeLocal(
    Future<void> Function() write, {
    required String failureMessage,
    required String alertFailureMessage,
    bool requestAlertPermissions = false,
  }) async {
    if (!_sessionActive || _saving) return;
    setState(() => _saving = true);

    try {
      try {
        await write();
      } catch (error) {
        debugPrint('Could not write reminder: $error');
        if (_sessionActive) _showMessage(failureMessage);
        return;
      }

      await _loadLocal();
      if (!_sessionActive) return;

      var permissionsAllowed = true;
      if (requestAlertPermissions) {
        try {
          permissionsAllowed = await _notifications.requestPermissions();
        } catch (error) {
          permissionsAllowed = false;
          debugPrint('Could not request alert permissions: $error');
        }

        if (!permissionsAllowed && _sessionActive) {
          _showMessage(
            'Reminder saved. Allow notifications and Alarms & reminders '
            'in Android settings to receive alerts.',
          );
        }
      }

      await _refreshAlerts(
        failureMessage: permissionsAllowed ? alertFailureMessage : null,
      );
      unawaited(_sync());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openEditor([Reminder? current]) async {
    if (!_sessionActive || _saving) return;

    final result = await Navigator.of(context).push<Reminder>(
      MaterialPageRoute(
        builder: (_) =>
            ReminderEditorScreen(username: widget.username, reminder: current),
      ),
    );
    if (!_sessionActive || result == null) return;

    await _writeLocal(
      () async {
        await _repository.save(result, existingId: current?.id);
        if (_sessionActive && _showWeek) {
          setState(() => _weekStart = _mondayOf(result.scheduledAt));
        }
      },
      failureMessage: 'Could not save the reminder. Try again.',
      alertFailureMessage: 'Reminder saved. Could not update its alerts.',
      requestAlertPermissions:
          result.alerts.isNotEmpty &&
          result.scheduledAt.isAfter(DateTime.now()),
    );
  }

  Future<void> _delete(Reminder reminder) async {
    if (!_sessionActive || _saving) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete reminder?'),
        content: Text(reminder.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await _writeLocal(
      () => _repository.delete(reminder.id!),
      failureMessage: 'Could not delete the reminder. Try again.',
      alertFailureMessage: 'Reminder deleted. Could not update its alerts.',
    );
  }

  Widget _reminderCard(Reminder reminder) {
    final date = MaterialLocalizations.of(context)
        .formatShortDate(reminder.scheduledAt);
    final time = TimeOfDay.fromDateTime(reminder.scheduledAt).format(context);
    final title = reminder.className.isEmpty
        ? reminder.title
        : '${reminder.title} – ${reminder.className}';

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          [
            '${reminder.type.label}: $date, $time',
            if (reminder.location.isNotEmpty) reminder.location,
          ].join('\n'),
        ),
        onTap: _saving ? null : () => _openEditor(reminder),
        trailing: PopupMenuButton<String>(
          enabled: !_saving,
          tooltip: 'Reminder options',
          onSelected: (_) => _delete(reminder),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      ),
    );
  }

  List<Widget> _weekView() {
    final localizations = MaterialLocalizations.of(context);

    return [
      Row(
        children: [
          IconButton(
            tooltip: 'Previous week',
            onPressed: () => setState(() => _weekStart = _weekDay(-7)),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              '${localizations.formatShortDate(_weekStart)} – '
              '${localizations.formatShortDate(_weekDay(6))}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            tooltip: 'Next week',
            onPressed: () => setState(() => _weekStart = _weekDay(7)),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      for (var offset = 0; offset < 7; offset++)
        ..._daySection(_weekDay(offset), localizations),
    ];
  }

  List<Widget> _daySection(DateTime date, MaterialLocalizations localizations) {
    final reminders = _reminders
        .where((reminder) => DateUtils.isSameDay(reminder.scheduledAt, date))
        .toList();

    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          localizations.formatMediumDate(date),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      if (reminders.isEmpty)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('No reminders'),
        ),
      ...reminders.map(_reminderCard),
    ];
  }

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFFEDEDED);

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        centerTitle: true,
        title: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: LoginScreen.blue, width: 5),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(Icons.check_box_outlined, color: Colors.black),
        ),
        actions: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  widget.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              ListTile(
                leading: const Icon(Icons.calendar_today_outlined),
                title: const Text('My Schedule'),
                selected: true,
                onTap: () => Navigator.of(context).pop(),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Photos'),
                enabled: !_signingOut,
                onTap: _openPhotos,
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Sign out'),
                enabled: !_saving && !_signingOut,
                onTap: _signOut,
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(28, 32, 28, 24),
              children: [
                const Text(
                  'My Schedule',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text('All classes'),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: LoginScreen.blue,
                  ),
                  onPressed: _saving || _loading || _loadFailed || _signingOut
                      ? null
                      : () => _openEditor(),
                  child: const Text('+ Add Event'),
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('List')),
                    ButtonSegment(value: true, label: Text('Week')),
                  ],
                  selected: {_showWeek},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) {
                    setState(() => _showWeek = selection.single);
                  },
                ),
                const SizedBox(height: 16),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (_loadFailed)
                  Center(
                    child: TextButton(
                      onPressed: _refresh,
                      child: const Text('Could not load reminders. Retry'),
                    ),
                  )
                else if (_showWeek)
                  ..._weekView()
                else if (_reminders.isEmpty)
                  const Center(child: Text('No reminders yet'))
                else
                  ..._reminders.map(_reminderCard),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
