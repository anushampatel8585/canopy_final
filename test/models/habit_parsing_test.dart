import 'package:canopy/models/habit.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> base([Map<String, dynamic> extra = const {}]) => {
  'id': 'h1',
  'name': 'Read',
  'iconKey': 'book',
  'colorValue': 0xFF5FD8C9,
  'fontFamilyKey': 'modernSans',
  'createdAt': '2026-01-01T00:00:00.000',
  ...extra,
};

void main() {
  group('Habit.fromJson hardening', () {
    test('valid data round-trips unchanged', () {
      final habit = Habit.fromJson(
        base({
          'goalType': 'count',
          'targetValue': 8,
          'targetUnit': 'glasses',
          'frequencyType': 'specificDays',
          'selectedDays': [1, 3, 5],
          'reminderEnabled': true,
          'reminderTimes': ['08:00', '21:30'],
          'completionHistory': [
            {
              'date': '2026-01-02T00:00:00.000',
              'progressValue': 8,
              'completed': true,
            },
          ],
        }),
      );
      final again = Habit.fromJson(habit.toJson());
      expect(again.selectedDays, [1, 3, 5]);
      expect(again.reminderTimes, ['08:00', '21:30']);
      expect(again.targetValue, 8);
      expect(again.completionHistory.single.completed, isTrue);
    });

    test(
      'non-integer selectedDays elements are dropped, not left to crash later',
      () {
        final habit = Habit.fromJson(
          base({
            'selectedDays': ['a', 2, 9, 0, 2],
          }),
        );
        expect(habit.selectedDays, [2]);
        // Previously a lazy cast: this threw a TypeError on first use / on save.
        expect(() => habit.toJson(), returnsNormally);
      },
    );

    test('out-of-range fontWeightIndex falls back to the default weight', () {
      expect(Habit.fromJson(base({'fontWeightIndex': 99})).fontWeightIndex, 3);
      expect(Habit.fromJson(base({'fontWeightIndex': -1})).fontWeightIndex, 3);
      expect(Habit.fromJson(base({'fontWeightIndex': 6})).fontWeightIndex, 6);
    });

    test('malformed reminder times are dropped and duplicates removed', () {
      final habit = Habit.fromJson(
        base({
          'reminderTimes': ['99:99', 'zz', '8:00', '08:00', '08:00', '23:59'],
        }),
      );
      expect(habit.reminderTimes, ['08:00', '23:59']);
    });

    test('over-long text is clipped to the documented limits', () {
      final habit = Habit.fromJson(
        base({
          'name': 'x' * 5000,
          'targetUnit': 'u' * 500,
          'customSchedule': 's' * 5000,
        }),
      );
      expect(habit.name.length, Habit.maxNameLength);
      expect(habit.targetUnit!.length, Habit.maxUnitLength);
      expect(habit.customSchedule!.length, Habit.maxScheduleLength);
    });

    test('non-finite or non-positive target values are ignored', () {
      expect(Habit.fromJson(base({'targetValue': -3})).targetValue, isNull);
      expect(Habit.fromJson(base({'targetValue': 0})).targetValue, isNull);
      expect(
        Habit.fromJson(base({'targetValue': 1e30})).targetValue,
        Habit.maxTargetValue,
      );
    });

    test(
      'unreadable history entries are skipped; duplicates per day collapse',
      () {
        final habit = Habit.fromJson(
          base({
            'completionHistory': [
              {
                'date': '2026-01-02T00:00:00.000',
                'progressValue': 1,
                'completed': false,
              },
              {
                'date': '2026-01-02T09:00:00.000',
                'progressValue': 2,
                'completed': true,
              },
              {'date': 'not a date', 'progressValue': 1, 'completed': true},
              {
                'date': '2026-01-03T00:00:00.000',
                'progressValue': 'many',
                'completed': true,
              },
              'garbage',
            ],
          }),
        );
        expect(habit.completionHistory, hasLength(1));
        expect(habit.completionHistory.single.progressValue, 2);
      },
    );

    test('missing or empty required fields still raise FormatException', () {
      expect(() => Habit.fromJson(base({'id': ''})), throwsFormatException);
      expect(() => Habit.fromJson(base({'name': 5})), throwsFormatException);
      expect(
        () => Habit.fromJson(base({'colorValue': 'red'})),
        throwsFormatException,
      );
      expect(
        () => Habit.fromJson(base({'createdAt': 'nope'})),
        throwsFormatException,
      );
    });
  });

  group('addCalendarDays', () {
    test('rolls over months, years and leap days at local midnight', () {
      expect(
        addCalendarDays(DateTime(2026, 1, 31, 15, 30), 1),
        DateTime(2026, 2, 1),
      );
      expect(addCalendarDays(DateTime(2026, 1, 1), -1), DateTime(2025, 12, 31));
      expect(addCalendarDays(DateTime(2028, 2, 28), 1), DateTime(2028, 2, 29));
      expect(addCalendarDays(DateTime(2026, 3, 1), -7), DateTime(2026, 2, 22));
    });

    test(
      'stepping back 400 days one at a time never repeats or skips a date',
      () {
        var day = DateTime(2026, 12, 6);
        final seen = <DateTime>{};
        for (var i = 0; i < 400; i++) {
          expect(seen.add(day), isTrue, reason: 'duplicate day $day');
          expect(day.hour, 0);
          day = addCalendarDays(day, -1);
        }
      },
    );
  });

  group('streaks', () {
    Habit daily(List<DateTime> doneDays) => Habit(
      id: 'd',
      name: 'd',
      iconKey: 'star',
      colorValue: 0xFF000000,
      fontFamilyKey: 'modernSans',
      createdAt: DateTime(2020, 1, 1),
      completionHistory: [
        for (final d in doneDays)
          CompletionEntry(date: d, progressValue: 1, completed: true),
      ],
    );

    test('bestStreak counts consecutive calendar days across a month end', () {
      final h = daily([
        DateTime(2026, 1, 30),
        DateTime(2026, 1, 31),
        DateTime(2026, 2, 1),
        DateTime(2026, 2, 3),
      ]);
      expect(h.bestStreak, 3);
    });

    test('currentStreak counts back from today', () {
      final today = DateTime.now();
      final t = DateTime(today.year, today.month, today.day);
      final h = daily([
        t,
        addCalendarDays(t, -1),
        addCalendarDays(t, -2),
        addCalendarDays(t, -4),
      ]);
      expect(h.currentStreak, 3);
    });
  });
}
