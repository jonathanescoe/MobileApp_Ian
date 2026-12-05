enum ReminderType {
  event('Event'),
  appointment('Appointment'),
  deadline('Deadline');

  const ReminderType(this.label);

  final String label;
}

enum ReminderAlert {
  weekBefore('1 week before'),
  dayBefore('1 day before'),
  atTime('At the scheduled time');

  const ReminderAlert(this.label);

  final String label;
}

class Reminder {
  Reminder({
    required this.type,
    required this.title,
    required this.className,
    required this.location,
    required this.scheduledAt,
    required Set<ReminderAlert> alerts,
    this.id,
  }) : alerts = Set.unmodifiable(alerts);

  factory Reminder.fromData(String id, Map<String, dynamic> data) {
    final alertNames = (data['alerts'] as String).split(',');

    return Reminder(
      id: id,
      type: ReminderType.values.byName(data['type'] as String),
      title: data['title'] as String,
      className: data['className'] as String,
      location: data['location'] as String,
      scheduledAt: DateTime.fromMillisecondsSinceEpoch(
        data['scheduledAt'] as int,
      ),
      alerts: {
        for (final alert in ReminderAlert.values)
          if (alertNames.contains(alert.name)) alert,
      },
    );
  }

  final String? id;
  final ReminderType type;
  final String title;
  final String className;
  final String location;
  final DateTime scheduledAt;
  final Set<ReminderAlert> alerts;

  Map<String, Object> toData() {
    return {
      'type': type.name,
      'title': title,
      'className': className,
      'location': location,
      'scheduledAt': scheduledAt.millisecondsSinceEpoch,
      'alerts': alerts.map((alert) => alert.name).join(','),
    };
  }
}
