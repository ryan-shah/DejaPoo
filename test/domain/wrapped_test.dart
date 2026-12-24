import 'package:dejapoo/domain/domain.dart';
import 'package:dejapoo/domain/wrapped.dart';
import 'package:flutter_test/flutter_test.dart';

int _id = 0;

BowelMovement _entry(
  DateTime at, {
  BristolType type = BristolType.type4,
  bool dateOnly = false,
}) =>
    BowelMovement(
      id: 'w-${_id++}',
      occurredAt: at,
      dateOnly: dateOnly,
      bristolType: type,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

WrappedStats _compute(
  List<BowelMovement> entries, {
  int year = 2026,
  DateTime? today,
  int previousTotal = 0,
}) =>
    computeWrappedStats(
      entries: entries,
      year: year,
      today: today ?? DateTime(2027, 1, 5),
      previousTotal: previousTotal,
    );

void main() {
  group('wrappedYearFor', () {
    test('season runs Dec 1 through Jan 31', () {
      expect(wrappedYearFor(DateTime(2026, 11, 30, 23, 59, 59)), isNull);
      expect(wrappedYearFor(DateTime(2026, 12)), 2026);
      expect(wrappedYearFor(DateTime(2026, 12, 31, 23, 59, 59)), 2026);
      expect(wrappedYearFor(DateTime(2027)), 2026);
      expect(wrappedYearFor(DateTime(2027, 1, 31, 23, 59, 59)), 2026);
      expect(wrappedYearFor(DateTime(2027, 2)), isNull);
      expect(wrappedYearFor(DateTime(2027, 7)), isNull);
    });
  });

  group('dates', () {
    test('December covers up to today, January the whole year', () {
      expect(
        wrappedLastDay(2026, DateTime(2026, 12, 24, 15)),
        DateTime(2026, 12, 24),
      );
      expect(wrappedLastDay(2026, DateTime(2027, 1, 2)), DateTime(2026, 12, 31));
    });

    test('Feb 29 maps to Feb 28 the year before', () {
      expect(sameDayPreviousYear(DateTime(2028, 2, 29)), DateTime(2027, 2, 28));
      expect(
        sameDayPreviousYear(DateTime(2028, 12, 24)),
        DateTime(2027, 12, 24),
      );
    });
  });

  group('computeWrappedStats', () {
    test('an empty year is all zeroes', () {
      final WrappedStats stats = _compute(<BowelMovement>[]);
      expect(stats.total, 0);
      expect(stats.averagePerDay, 0);
      expect(stats.topType, isNull);
      expect(stats.topTypePercentage, 0);
      expect(stats.healthyPercentage, 0);
      expect(stats.recordDay, isNull);
      expect(stats.daypart, isNull);
      expect(stats.hasEnoughData, isFalse);
    });

    test('includes both edges of the year and nothing beyond', () {
      final WrappedStats stats = _compute(<BowelMovement>[
        _entry(DateTime(2025, 12, 31, 23, 59, 59)),
        _entry(DateTime(2026)),
        _entry(DateTime(2026, 12, 31, 23, 59, 59)),
        _entry(DateTime(2027)),
      ]);
      expect(stats.total, 2);
      expect(stats.monthCounts, <int>[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1]);
      expect(stats.longestGapDays, 363);
    });

    test('ignores entries dated after today', () {
      final WrappedStats stats = _compute(
        <BowelMovement>[
          _entry(DateTime(2026, 12, 24, 23, 59)),
          _entry(DateTime(2026, 12, 25)),
        ],
        today: DateTime(2026, 12, 24),
      );
      expect(stats.total, 1);
    });

    test('averages from the first entry, not from Jan 1', () {
      final WrappedStats stats = _compute(<BowelMovement>[
        for (int i = 0; i < 62; i++) _entry(DateTime(2026, 12, 1, 8)),
      ]);
      expect(stats.averagePerDay, 2);
    });

    test('averages a full leap year over 366 days', () {
      final WrappedStats stats = _compute(
        <BowelMovement>[
          for (int day = 1; day <= 366; day++) _entry(DateTime(2028, 1, day, 8)),
        ],
        year: 2028,
        today: DateTime(2029, 1, 3),
      );
      expect(stats.total, 366);
      expect(stats.averagePerDay, 1);
      expect(stats.longestStreakDays, 366);
      expect(stats.longestGapDays, 0);
    });

    test('ties go to the lower type, earlier month and earlier day', () {
      final WrappedStats stats = _compute(<BowelMovement>[
        _entry(DateTime(2026, 5, 2, 8), type: BristolType.type6),
        _entry(DateTime(2026, 5, 2, 9), type: BristolType.type6),
        _entry(DateTime(2026, 3, 1, 8), type: BristolType.type2),
        _entry(DateTime(2026, 3, 1, 9), type: BristolType.type2),
      ]);
      expect(stats.topType, BristolType.type2);
      expect(stats.topTypePercentage, 50);
      expect(stats.busiestMonth, 3);
      expect(stats.recordDay, DateTime(2026, 3));
      expect(stats.recordDayCount, 2);
    });

    test('healthy share counts types 3 to 5', () {
      final WrappedStats stats = _compute(<BowelMovement>[
        for (final BristolType type in BristolType.values)
          _entry(DateTime(2026, 5, type.number), type: type),
      ]);
      expect(stats.healthyPercentage, closeTo(300 / 7, 0.001));
    });

    test('time of day ignores date-only entries', () {
      final List<BowelMovement> imported = <BowelMovement>[
        for (int i = 1; i <= 28; i++)
          _entry(DateTime(2026, 2, i, 12), dateOnly: true),
      ];
      final List<BowelMovement> timed = <BowelMovement>[
        for (int i = 1; i <= 9; i++) _entry(DateTime(2026, 3, i, 23)),
      ];
      expect(_compute(<BowelMovement>[...imported, ...timed]).daypart, isNull);

      timed.add(_entry(DateTime(2026, 3, 10, 23)));
      final WrappedStats stats =
          _compute(<BowelMovement>[...imported, ...timed]);
      expect(stats.daypart, WrappedDaypart.nightOwl);
      expect(stats.peakHour, 23);
    });

    test('peak hour always falls inside the winning part of the day', () {
      final WrappedStats stats = _compute(<BowelMovement>[
        // 7am is the single busiest hour, but office hours win overall.
        for (int i = 1; i <= 4; i++) _entry(DateTime(2026, 3, i, 7)),
        for (int i = 1; i <= 3; i++) _entry(DateTime(2026, 4, i, 10)),
        for (int i = 1; i <= 2; i++) _entry(DateTime(2026, 4, i, 13)),
        for (int i = 1; i <= 2; i++) _entry(DateTime(2026, 4, i, 15)),
      ]);
      expect(stats.daypart, WrappedDaypart.nineToFiver);
      expect(stats.peakHour, 10);
    });
  });

  test('every hour belongs to a part of the day', () {
    expect(WrappedDaypart.forHour(4), WrappedDaypart.nightOwl);
    expect(WrappedDaypart.forHour(5), WrappedDaypart.earlyBird);
    expect(WrappedDaypart.forHour(9), WrappedDaypart.nineToFiver);
    expect(WrappedDaypart.forHour(17), WrappedDaypart.eveningRegular);
    expect(WrappedDaypart.forHour(22), WrappedDaypart.nightOwl);
  });
}
