import 'package:flutter/material.dart';

import '../../maps/screens/reminder_map_screen.dart';
import '../../users/screens/login_screen.dart';
import '../models/reminder.dart';

class ReminderEditorScreen extends StatefulWidget {
  const ReminderEditorScreen({
    super.key,
    required this.username,
    this.reminder,
  });

  final String username;
  final Reminder? reminder;

  @override
  State<ReminderEditorScreen> createState() => _ReminderEditorScreenState();
}

class _ReminderEditorScreenState extends State<ReminderEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _className;
  late final TextEditingController _location;
  late final Set<ReminderAlert> _alerts;
  late ReminderType _type;
  DateTime? _date;
  TimeOfDay? _time;

  @override
  void initState() {
    super.initState();
    final reminder = widget.reminder;
    _title = TextEditingController(text: reminder?.title);
    _className = TextEditingController(text: reminder?.className);
    _location = TextEditingController(text: reminder?.location);
    _type = reminder?.type ?? ReminderType.event;
    _alerts = {...?reminder?.alerts};

    if (reminder != null) {
      _date = DateUtils.dateOnly(reminder.scheduledAt);
      _time = TimeOfDay.fromDateTime(reminder.scheduledAt);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _className.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _date ?? now;
    final firstYear = initial.year < now.year ? initial.year : now.year;
    final lastYear = initial.year > now.year ? initial.year : now.year;

    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(firstYear - 1),
      lastDate: DateTime(lastYear + 5, 12, 31),
    );

    if (mounted && selected != null) {
      setState(() => _date = selected);
    }
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
    );

    if (mounted && selected != null) {
      setState(() => _time = selected);
    }
  }

  void _openMap(String address) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            ReminderMapScreen(username: widget.username, address: address),
      ),
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final date = _date;
    final time = _time;
    if (date == null || time == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Select a date and time.')));
      return;
    }

    Navigator.of(context).pop(
      Reminder(
        id: widget.reminder?.id,
        type: _type,
        title: _title.text.trim(),
        className: _className.text.trim(),
        location: _location.text.trim(),
        scheduledAt: DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        ),
        alerts: _alerts,
      ),
    );
  }

  InputDecoration _fieldDecoration(String label, String hint) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      border: const OutlineInputBorder(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final date = _date;
    final savedAddress = widget.reminder?.location.trim() ?? '';
    final localizations = MaterialLocalizations.of(context);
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
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: SizedBox(
              width: 100,
              child: Text(
                widget.username,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    widget.reminder == null ? 'Add Event' : 'Edit Reminder',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text('* Required'),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final type in ReminderType.values)
                        ChoiceChip(
                          label: Text(type.label),
                          selected: type == _type,
                          onSelected: (_) => setState(() => _type = type),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _fieldDecoration('Title*', 'Enter title'),
                    validator: (value) =>
                        (value ?? '').trim().isEmpty ? 'Enter a title.' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _className,
                    decoration: _fieldDecoration(
                      'Class (optional)',
                      'Enter class',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _pickDate,
                          child: Text(
                            date == null
                                ? 'Date*'
                                : localizations.formatShortDate(date),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _pickTime,
                          child: Text(_time?.format(context) ?? 'Time*'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _location,
                    decoration: _fieldDecoration(
                      'Location (optional)',
                      'Enter street address, city, and state',
                    ),
                  ),
                  if (savedAddress.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _openMap(savedAddress),
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('View saved address on map'),
                      ),
                    ),
                  const SizedBox(height: 16),
                  const Text(
                    'Remind me',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  for (final alert in ReminderAlert.values)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(alert.label),
                      value: _alerts.contains(alert),
                      onChanged: (enabled) {
                        setState(() {
                          if (enabled == true) {
                            _alerts.add(alert);
                          } else {
                            _alerts.remove(alert);
                          }
                        });
                      },
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: LoginScreen.blue,
                          ),
                          onPressed: _save,
                          child: const Text('Save'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
