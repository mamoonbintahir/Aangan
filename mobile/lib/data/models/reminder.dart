enum ReminderRepeat { none, daily, weekly, monthly }

class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    required this.at,
    this.repeat = ReminderRepeat.none,
    this.animalId,
    this.enabled = true,
  });

  final String id;
  final String title;
  final DateTime at;
  final ReminderRepeat repeat;
  final String? animalId;
  final bool enabled;

  /// Next occurrence at or after [now], honouring the repeat rule.
  DateTime nextOccurrence(DateTime now) {
    if (repeat == ReminderRepeat.none || !at.isBefore(now)) return at;
    var next = at;
    while (next.isBefore(now)) {
      next = switch (repeat) {
        ReminderRepeat.daily => next.add(const Duration(days: 1)),
        ReminderRepeat.weekly => next.add(const Duration(days: 7)),
        ReminderRepeat.monthly =>
          DateTime(next.year, next.month + 1, next.day, next.hour, next.minute),
        ReminderRepeat.none => next,
      };
    }
    return next;
  }

  bool isDone(DateTime now) => repeat == ReminderRepeat.none && at.isBefore(now);

  Reminder copyWith({
    String? title,
    DateTime? at,
    ReminderRepeat? repeat,
    String? animalId,
    bool? enabled,
  }) =>
      Reminder(
        id: id,
        title: title ?? this.title,
        at: at ?? this.at,
        repeat: repeat ?? this.repeat,
        animalId: animalId ?? this.animalId,
        enabled: enabled ?? this.enabled,
      );
}
