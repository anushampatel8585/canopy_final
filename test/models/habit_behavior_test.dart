import 'package:canopy/models/habit.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime day(int back) {
  final n = DateTime.now();
  return addCalendarDays(DateTime(n.year, n.month, n.day), -back);
}

Habit make({
  GoalType goal = GoalType.simpleCompletion,
  double? target,
  FrequencyType freq = FrequencyType.daily,
  List<int>? days,
  int createdDaysAgo = 400,
  List<int> doneBack = const [],
}) => Habit(
  id: 'h',
  name: 'H',
  iconKey: 'x',
  colorValue: 0xFF00FF00,
  fontFamilyKey: 'modernSans',
  goalType: goal,
  targetValue: target,
  frequencyType: freq,
  selectedDays: days,
  createdAt: day(createdDaysAgo),
  completionHistory: [
    for (final b in doneBack)
      CompletionEntry(
        date: day(b),
        progressValue: target ?? 1,
        completed: true,
      ),
  ],
);

void main() {
  group('current streak', () {
    test('no history -> 0', () => expect(make().currentStreak, 0));

    test('today + yesterday + day before -> 3', () {
      expect(make(doneBack: [0, 1, 2]).currentStreak, 3);
    });

    test('today not done yet keeps yesterday\'s streak alive', () {
      expect(make(doneBack: [1, 2, 3, 4]).currentStreak, 4);
    });

    test('a gap of one missed day breaks it', () {
      expect(make(doneBack: [0, 1, 3, 4]).currentStreak, 2);
    });

    test('streak never counts days before creation', () {
      expect(make(createdDaysAgo: 2, doneBack: [0, 1, 2]).currentStreak, 3);
      expect(make(createdDaysAgo: 1, doneBack: [0, 1, 2]).currentStreak, 2);
    });

    test('specific days: unscheduled days do not break the streak', () {
      final all = [1, 2, 3, 4, 5, 6, 7];
      // Schedule only the weekdays of "today" and "3 days ago".
      final d0 = day(0).weekday, d3 = day(3).weekday;
      final h = make(
        freq: FrequencyType.specificDays,
        days: {d0, d3}.toList(),
        doneBack: [0, 3],
      );
      expect(all.contains(d0), isTrue);
      expect(h.currentStreak, 2);
    });

    test('count goal below target is not a completion', () {
      final h = make(goal: GoalType.count, target: 8)
        ..completionHistory.add(
          CompletionEntry(date: day(0), progressValue: 7, completed: false),
        );
      expect(h.isCompletedOn(day(0)), isFalse);
      expect(h.currentStreak, 0);
      expect(h.progressRatioFor(day(0)), closeTo(7 / 8, 1e-9));
    });

    test('count goal at/over target counts; ratio clamps to 1', () {
      final h = make(goal: GoalType.count, target: 8)
        ..completionHistory.add(
          CompletionEntry(date: day(0), progressValue: 20, completed: true),
        );
      expect(h.isCompletedOn(day(0)), isTrue);
      expect(h.progressRatioFor(day(0)), 1.0);
      expect(h.intensityFor(day(0)), 1.0);
    });
  });

  group('best streak', () {
    test('empty -> 0', () => expect(make().bestStreak, 0));
    test('longest run wins over current', () {
      expect(make(doneBack: [0, 1, 10, 11, 12, 13, 14]).bestStreak, 5);
    });
    test('duplicate entries for one day are not double counted', () {
      expect(make(doneBack: [0, 0, 1]).bestStreak, 2);
    });
    test('best >= current always', () {
      final h = make(doneBack: [0, 1, 2, 5, 6]);
      expect(h.bestStreak, greaterThanOrEqualTo(h.currentStreak));
    });
  });

  group('scheduling', () {
    test('daily is scheduled every day', () {
      final h = make();
      for (var i = 0; i < 14; i++) {
        expect(h.isScheduledOn(day(i)), isTrue);
      }
    });
    test('specific days only on chosen weekdays', () {
      final h = make(freq: FrequencyType.specificDays, days: [1, 3]);
      for (var i = 0; i < 14; i++) {
        final d = day(i);
        expect(h.isScheduledOn(d), d.weekday == 1 || d.weekday == 3);
      }
    });
    test('before creation and future are flagged', () {
      final h = make(createdDaysAgo: 3);
      expect(h.isBeforeCreation(day(4)), isTrue);
      expect(h.isBeforeCreation(day(3)), isFalse);
      expect(h.isFuture(day(-1)), isTrue);
      expect(h.isFuture(day(0)), isFalse);
    });
  });

  group('JSON round trip', () {
    test('toJson -> fromJson preserves everything important', () {
      final h = make(
        goal: GoalType.count,
        target: 8,
        freq: FrequencyType.specificDays,
        days: [2, 4],
        doneBack: [0, 1, 2],
      )..reminderTimes = ['08:30'];
      final back = Habit.fromJson(h.toJson());
      expect(back.id, h.id);
      expect(back.goalType, GoalType.count);
      expect(back.targetValue, 8);
      expect(back.selectedDays, [2, 4]);
      expect(back.reminderTimes, ['08:30']);
      expect(back.completionHistory.length, 3);
      expect(back.currentStreak, h.currentStreak);
    });
  });

  group('large data (performance guard)', () {
    test(
      '10 habits x 3 years: streaks + intensity finish well under budget',
      () {
        final habits = [
          for (var i = 0; i < 10; i++)
            make(
              createdDaysAgo: 1100,
              doneBack: [for (var d = 0; d < 1095; d++) d],
            ),
        ];
        final sw = Stopwatch()..start();
        for (final h in habits) {
          expect(h.currentStreak, 1096 - 1);
          expect(h.bestStreak, 1095);
          for (var d = 0; d < 364; d++) {
            h.intensityFor(day(d));
          }
        }
        sw.stop();
        // Generous bound: this guards against an accidental order-of-magnitude
        // regression, it is not a benchmark (machine dependent).
        expect(
          sw.elapsedMilliseconds,
          lessThan(15000),
          reason: 'took ${sw.elapsedMilliseconds} ms',
        );
        // ignore: avoid_print
        print('large-data model work: ${sw.elapsedMilliseconds} ms');
      },
    );
  });
  group('date index cache never goes stale', () {
    test('replace (remove+add, same length) is seen', () {
      final h = make(goal: GoalType.count, target: 8)
        ..completionHistory.add(
          CompletionEntry(date: day(0), progressValue: 2, completed: false),
        );
      expect(h.progressFor(day(0)), 2);
      h.completionHistory.removeWhere((e) => e.normalizedDate == day(0));
      h.completionHistory.add(
        CompletionEntry(date: day(0), progressValue: 9, completed: true),
      );
      expect(h.progressFor(day(0)), 9);
      expect(h.isCompletedOn(day(0)), isTrue);
    });
    test('removal is seen', () {
      final h = make(doneBack: [0, 1]);
      expect(h.isCompletedOn(day(1)), isTrue);
      h.completionHistory.removeWhere((e) => e.normalizedDate == day(1));
      expect(h.isCompletedOn(day(1)), isFalse);
      expect(h.currentStreak, 1);
    });
    test('first entry wins for duplicate dates (original behaviour)', () {
      final h = make(goal: GoalType.count, target: 8);
      h.completionHistory
        ..add(CompletionEntry(date: day(0), progressValue: 1, completed: false))
        ..add(
          CompletionEntry(date: day(0), progressValue: 5, completed: false),
        );
      expect(h.progressFor(day(0)), 1);
    });
    test('time-of-day in entry date is ignored', () {
      final d = day(2);
      final h = make()
        ..completionHistory.add(
          CompletionEntry(
            date: DateTime(d.year, d.month, d.day, 23, 59),
            progressValue: 1,
            completed: true,
          ),
        );
      expect(h.isCompletedOn(d), isTrue);
    });
  });
}
