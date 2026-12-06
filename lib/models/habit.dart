import 'package:flutter/material.dart';

/// Moves [date] by whole calendar days and returns local midnight of the
/// result. Unlike `date.add(Duration(days: n))` this is correct across
/// daylight-saving changes, where a local day is 23 or 25 hours long.
DateTime addCalendarDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

enum GoalType { simpleCompletion, count, duration, custom }

enum FrequencyType { daily, specificDays, custom, noFixedFrequency }

extension GoalTypeLabel on GoalType {
  String get label {
    switch (this) {
      case GoalType.simpleCompletion:
        return 'Simple Completion';
      case GoalType.count:
        return 'Count';
      case GoalType.duration:
        return 'Duration';
      case GoalType.custom:
        return 'Custom / Flexible';
    }
  }
}

extension FrequencyTypeLabel on FrequencyType {
  String get label {
    switch (this) {
      case FrequencyType.daily:
        return 'Every day';
      case FrequencyType.specificDays:
        return 'Specific days';
      case FrequencyType.custom:
        return 'Custom schedule';
      case FrequencyType.noFixedFrequency:
        return 'No fixed frequency';
    }
  }
}

/// One recorded day of progress for a habit.
class CompletionEntry {
  final DateTime date;
  final double progressValue;
  final bool completed;

  CompletionEntry({
    required this.date,
    required this.progressValue,
    required this.completed,
  });

  DateTime get normalizedDate => DateTime(date.year, date.month, date.day);

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'progressValue': progressValue,
    'completed': completed,
  };

  factory CompletionEntry.fromJson(Map<String, dynamic> json) {
    final rawDate = json['date'];
    final rawProgress = json['progressValue'];
    if (rawDate is! String) {
      throw const FormatException('Completion entry has no valid date.');
    }
    if (rawProgress is! num) {
      throw const FormatException('Completion entry has no valid progress.');
    }
    final progress = rawProgress.toDouble();
    return CompletionEntry(
      date: DateTime.parse(rawDate),
      progressValue: progress.isFinite
          ? progress.clamp(0.0, Habit.maxTargetValue)
          : 0.0,
      completed: json['completed'] == true,
    );
  }
}

class Habit {
  /// Upper bounds applied when reading stored or restored data so that a
  /// corrupted or hand-edited backup cannot break the UI.
  static const int maxNameLength = 80;
  static const int maxUnitLength = 30;
  static const int maxScheduleLength = 200;
  static const int maxCompletionEntries = 20000;
  static const double maxTargetValue = 1000000;

  static final RegExp _reminderTimePattern = RegExp(
    r'^([01]\d|2[0-3]):[0-5]\d$',
  );

  final String id;
  String name;
  String iconKey;
  int colorValue;
  String fontFamilyKey;
  int fontWeightIndex; // index into FontWeight.values (0..8)
  bool isItalic;

  GoalType goalType;
  double? targetValue; // used for count / duration
  String? targetUnit; // e.g. "glasses", "pages", "minutes"

  FrequencyType frequencyType;
  List<int> selectedDays; // DateTime.weekday values: 1=Mon ... 7=Sun
  String? customSchedule;

  bool reminderEnabled;
  List<String> reminderTimes; // "HH:mm"

  final DateTime createdAt;
  List<CompletionEntry> completionHistory;

  Habit({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.colorValue,
    required this.fontFamilyKey,
    this.fontWeightIndex = 3,
    this.isItalic = false,
    this.goalType = GoalType.simpleCompletion,
    this.targetValue,
    this.targetUnit,
    this.frequencyType = FrequencyType.daily,
    List<int>? selectedDays,
    this.customSchedule,
    this.reminderEnabled = false,
    List<String>? reminderTimes,
    DateTime? createdAt,
    List<CompletionEntry>? completionHistory,
  }) : selectedDays = selectedDays ?? [],
       reminderTimes = reminderTimes ?? [],
       createdAt = createdAt ?? DateTime.now(),
       completionHistory = completionHistory ?? [];

  Color get color => Color(colorValue);

  // ---- Everything below is calculated, never hard-coded ----

  DateTime _normalized(DateTime d) => DateTime(d.year, d.month, d.day);

  // Date -> entry index. Streak/heat-map maths asks for thousands of days, so
  // a linear scan per day made large histories (years of data) take minutes.
  // The cache is rebuilt whenever the list's length or its first/last entry
  // object changes (every repository mutation is remove+add, which replaces
  // the last entry), and the first entry for a date wins, as before.
  Map<DateTime, CompletionEntry>? _dateIndex;
  int _indexLength = -1;
  CompletionEntry? _indexFirst;
  CompletionEntry? _indexLast;

  Map<DateTime, CompletionEntry> get _byDate {
    final history = completionHistory;
    final first = history.isEmpty ? null : history.first;
    final last = history.isEmpty ? null : history.last;
    final cached = _dateIndex;
    if (cached != null &&
        _indexLength == history.length &&
        identical(_indexFirst, first) &&
        identical(_indexLast, last)) {
      return cached;
    }
    final index = <DateTime, CompletionEntry>{};
    for (final entry in history) {
      index.putIfAbsent(entry.normalizedDate, () => entry);
    }
    _dateIndex = index;
    _indexLength = history.length;
    _indexFirst = first;
    _indexLast = last;
    return index;
  }

  CompletionEntry? entryFor(DateTime day) => _byDate[_normalized(day)];

  double progressFor(DateTime day) => entryFor(day)?.progressValue ?? 0.0;

  bool isCompletedOn(DateTime day) {
    final entry = entryFor(day);
    if (entry == null) return false;
    return _isCompletionCounted(entry);
  }

  double progressRatioFor(DateTime day) {
    if (goalType == GoalType.simpleCompletion) {
      return isCompletedOn(day) ? 1.0 : 0.0;
    }
    if (targetValue == null || targetValue == 0) {
      return isCompletedOn(day) ? 1.0 : 0.0;
    }
    return (progressFor(day) / targetValue!).clamp(0.0, 1.0);
  }

  bool isScheduledOn(DateTime day) {
    if (frequencyType == FrequencyType.specificDays) {
      if (selectedDays.isEmpty) return true;
      return selectedDays.contains(day.weekday);
    }
    return true;
  }

  bool isBeforeCreation(DateTime day) {
    return _normalized(day).isBefore(_normalized(createdAt));
  }

  bool isFuture(DateTime day) {
    return _normalized(day).isAfter(_normalized(DateTime.now()));
  }

  CompletionEntry? get todayEntry => entryFor(DateTime.now());

  double get todayProgress => progressFor(DateTime.now());

  bool get isCompletedToday => isCompletedOn(DateTime.now());

  double get todayProgressRatio => progressRatioFor(DateTime.now());

  /// Current streak counted backward from today. If today isn't completed
  /// yet, checking starts from the most recent scheduled day before today.
  int get currentStreak {
    int streak = 0;
    final now = DateTime.now();
    DateTime cursor = _normalized(now);
    final normCreated = _normalized(createdAt);

    if (isScheduledOn(cursor) && !isCompletedOn(cursor)) {
      cursor = _previousScheduledDay(cursor);
    } else if (!isScheduledOn(cursor)) {
      cursor = _previousScheduledDay(cursor);
    }

    while (cursor.isAfter(normCreated) ||
        cursor.isAtSameMomentAs(normCreated)) {
      if (isScheduledOn(cursor)) {
        if (isCompletedOn(cursor)) {
          streak++;
        } else {
          break;
        }
      }
      cursor = addCalendarDays(cursor, -1);
    }
    return streak;
  }

  DateTime _previousScheduledDay(DateTime from) {
    DateTime cur = addCalendarDays(from, -1);
    while (!isScheduledOn(cur) && cur.year > 2000) {
      cur = addCalendarDays(cur, -1);
    }
    return cur;
  }

  /// Longest streak ever found in the full completion history.
  int get bestStreak {
    if (completionHistory.isEmpty) return 0;
    final completedDays =
        completionHistory
            .where(_isCompletionCounted)
            .map((e) => e.normalizedDate)
            .toSet()
            .toList()
          ..sort();

    if (completedDays.isEmpty) return 0;

    if (frequencyType != FrequencyType.specificDays || selectedDays.isEmpty) {
      int best = 0;
      int running = 0;
      DateTime? previous;

      for (final day in completedDays) {
        if (previous != null && addCalendarDays(previous, 1) == day) {
          running++;
        } else {
          running = 1;
        }
        best = running > best ? running : best;
        previous = day;
      }
      return best;
    } else {
      DateTime cursor = completedDays.first;
      final end = completedDays.last;
      int best = 0;
      int running = 0;

      while (cursor.isBefore(end) || cursor.isAtSameMomentAs(end)) {
        if (isScheduledOn(cursor)) {
          if (isCompletedOn(cursor)) {
            running++;
            best = running > best ? running : best;
          } else {
            running = 0;
          }
        }
        cursor = addCalendarDays(cursor, 1);
      }
      return best;
    }
  }

  bool _isCompletionCounted(CompletionEntry entry) {
    if (goalType == GoalType.simpleCompletion) return entry.completed;
    if (targetValue == null) return entry.completed;
    return entry.progressValue >= targetValue!;
  }

  /// Intensity (0.0–1.0) for a given day, used to shade activity blocks.
  double intensityFor(DateTime day) {
    final entry = entryFor(day);
    if (entry == null) return 0.0;
    if (goalType == GoalType.simpleCompletion) {
      return entry.completed ? 1.0 : 0.0;
    }
    if (targetValue == null || targetValue == 0) {
      return entry.completed ? 1.0 : 0.0;
    }
    return (entry.progressValue / targetValue!).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'iconKey': iconKey,
    'colorValue': colorValue,
    'fontFamilyKey': fontFamilyKey,
    'fontWeightIndex': fontWeightIndex,
    'isItalic': isItalic,
    'goalType': goalType.name,
    'targetValue': targetValue,
    'targetUnit': targetUnit,
    'frequencyType': frequencyType.name,
    'selectedDays': selectedDays,
    'customSchedule': customSchedule,
    'reminderEnabled': reminderEnabled,
    'reminderTimes': reminderTimes,
    'createdAt': createdAt.toIso8601String(),
    'completionHistory': completionHistory.map((e) => e.toJson()).toList(),
  };

  factory Habit.fromJson(Map<String, dynamic> json) {
    String requireString(String key) {
      final value = json[key];
      if (value is! String) {
        throw FormatException('Habit field "$key" must be text.');
      }
      return value;
    }

    String clip(String value, int max) =>
        value.length > max ? value.substring(0, max) : value;

    final id = requireString('id');
    if (id.isEmpty) {
      throw const FormatException('Habit id must not be empty.');
    }

    final rawColor = json['colorValue'];
    if (rawColor is! num) {
      throw const FormatException('Habit field "colorValue" must be a number.');
    }

    final rawWeight = json['fontWeightIndex'];
    final fontWeightIndex =
        (rawWeight is int &&
            rawWeight >= 0 &&
            rawWeight < FontWeight.values.length)
        ? rawWeight
        : 3;

    final rawTarget = json['targetValue'];
    double? targetValue;
    if (rawTarget is num && rawTarget.isFinite && rawTarget > 0) {
      targetValue = rawTarget.toDouble().clamp(0.0, maxTargetValue);
    }

    final rawUnit = json['targetUnit'];
    final rawSchedule = json['customSchedule'];

    // Lists are converted eagerly so bad elements are dropped here rather
    // than failing later, at render or save time.
    final rawDays = json['selectedDays'] is List
        ? json['selectedDays'] as List
        : const [];
    final selectedDays = <int>{
      for (final d in rawDays)
        if (d is int && d >= DateTime.monday && d <= DateTime.sunday) d,
    }.toList()..sort();

    final rawTimes = json['reminderTimes'] is List
        ? json['reminderTimes'] as List
        : const [];
    final reminderTimes = <String>{
      for (final t in rawTimes)
        if (t is String && _reminderTimePattern.hasMatch(t)) t,
    }.toList()..sort();

    // One entry per calendar day; a later entry wins over an earlier one.
    final byDay = <DateTime, CompletionEntry>{};
    final rawHistory = json['completionHistory'] is List
        ? json['completionHistory'] as List
        : const [];
    for (final item in rawHistory) {
      if (item is! Map) continue;
      try {
        final entry = CompletionEntry.fromJson(Map<String, dynamic>.from(item));
        byDay[entry.normalizedDate] = entry;
      } on FormatException {
        continue; // skip an unreadable day, keep the rest of the history
      }
    }
    final history = byDay.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    if (history.length > maxCompletionEntries) {
      history.removeRange(0, history.length - maxCompletionEntries);
    }

    return Habit(
      id: id,
      name: clip(requireString('name').trim(), maxNameLength),
      iconKey: requireString('iconKey'),
      colorValue: rawColor.toInt() & 0xFFFFFFFF,
      fontFamilyKey: requireString('fontFamilyKey'),
      fontWeightIndex: fontWeightIndex,
      isItalic: json['isItalic'] == true,
      goalType: GoalType.values.firstWhere(
        (e) => e.name == json['goalType'],
        orElse: () => GoalType.simpleCompletion,
      ),
      targetValue: targetValue,
      targetUnit: rawUnit is String ? clip(rawUnit, maxUnitLength) : null,
      frequencyType: FrequencyType.values.firstWhere(
        (e) => e.name == json['frequencyType'],
        orElse: () => FrequencyType.daily,
      ),
      selectedDays: selectedDays,
      customSchedule: rawSchedule is String
          ? clip(rawSchedule, maxScheduleLength)
          : null,
      reminderEnabled: json['reminderEnabled'] == true,
      reminderTimes: reminderTimes,
      createdAt: DateTime.parse(requireString('createdAt')),
      completionHistory: history,
    );
  }
}
