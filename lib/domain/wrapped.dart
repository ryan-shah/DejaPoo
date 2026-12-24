import 'package:dejapoo/domain/aggregates.dart';
import 'package:dejapoo/domain/bowel_movement.dart';
import 'package:dejapoo/domain/bristol_type.dart';

/// Fewest entries in a year for the recap to be offered at all.
const int kWrappedMinEntries = 10;

/// Fewest entries with a real time of day for the time-of-day card.
const int kWrappedMinTimedEntries = 10;

/// The year the recap covers at local time [now], or null out of season.
///
/// The season runs from Dec 1 through Jan 31: December shows the year in
/// progress, January the year that just ended.
int? wrappedYearFor(DateTime now) => switch (now.month) {
      DateTime.december => now.year,
      DateTime.january => now.year - 1,
      _ => null,
    };

/// When in the day most entries happen.
enum WrappedDaypart {
  /// 05:00-08:59.
  earlyBird,

  /// 09:00-16:59.
  nineToFiver,

  /// 17:00-21:59.
  eveningRegular,

  /// 22:00-04:59.
  nightOwl;

  static WrappedDaypart forHour(int hour) {
    if (hour >= 5 && hour < 9) return earlyBird;
    if (hour >= 9 && hour < 17) return nineToFiver;
    if (hour >= 17 && hour < 22) return eveningRegular;
    return nightOwl;
  }
}

/// Everything the end-of-year recap shows for one [year].
///
/// Deliberately carries no notes, blood, color, urgency or strain: every card
/// is shareable, and some of those can be medical warning signs.
class WrappedStats {
  const WrappedStats({
    required this.year,
    required this.lastDay,
    required this.total,
    required this.averagePerDay,
    required this.typeCounts,
    required this.monthCounts,
    required this.recordDay,
    required this.recordDayCount,
    required this.longestStreakDays,
    required this.longestGapDays,
    required this.daypart,
    required this.peakHour,
    required this.previousTotal,
  });

  final int year;

  /// Last calendar day covered: today in December, Dec 31 afterwards.
  final DateTime lastDay;

  final int total;

  /// [total] over the days from the year's first entry through [lastDay], so
  /// somebody who started logging mid-year is not understated.
  final double averagePerDay;

  /// Entries per type. Types without entries are absent.
  final Map<BristolType, int> typeCounts;

  /// Entries per month; always 12 long, January first.
  final List<int> monthCounts;

  /// The day with the most entries, or null when [total] is 0.
  final DateTime? recordDay;
  final int recordDayCount;

  final int longestStreakDays;
  final int longestGapDays;

  /// Most common part of the day, or null with too few timed entries.
  final WrappedDaypart? daypart;

  /// Most common hour (0-23) within [daypart], or null when it is null.
  final int? peakHour;

  /// Entries over the same dates of the previous year.
  final int previousTotal;

  bool get hasEnoughData => total >= kWrappedMinEntries;

  /// The type with the most entries; ties go to the lower type number.
  BristolType? get topType {
    BristolType? top;
    for (final BristolType type in BristolType.values) {
      final int count = typeCounts[type] ?? 0;
      if (count > (typeCounts[top] ?? 0)) top = type;
    }
    return top;
  }

  /// Share (0-100) of entries that are [topType].
  double get topTypePercentage =>
      total == 0 ? 0 : (typeCounts[topType] ?? 0) / total * 100;

  /// Share (0-100) of entries of type 3, 4 or 5.
  double get healthyPercentage {
    if (total == 0) return 0;
    int healthy = 0;
    typeCounts.forEach((BristolType type, int count) {
      if (type.isHealthy) healthy += count;
    });
    return healthy / total * 100;
  }

  /// The month (1-12) with the most entries; ties go to the earlier month.
  int get busiestMonth => _indexOfMax(monthCounts) + 1;
}

/// The last calendar day the recap for [year] covers as of [today].
DateTime wrappedLastDay(int year, DateTime today) => today.year > year
    ? DateTime(year, DateTime.december, 31)
    : DateTime(today.year, today.month, today.day);

/// The same calendar day as [day] one year earlier. Feb 29 maps to Feb 28.
DateTime sameDayPreviousYear(DateTime day) =>
    day.month == DateTime.february && day.day == 29
        ? DateTime(day.year - 1, day.month, 28)
        : DateTime(day.year - 1, day.month, day.day);

/// Computes the recap for [year] from [entries], ignoring any outside
/// Jan 1 through [wrappedLastDay].
WrappedStats computeWrappedStats({
  required List<BowelMovement> entries,
  required int year,
  required DateTime today,
  required int previousTotal,
}) {
  final DateTime lastDay = wrappedLastDay(year, today);
  final Map<BristolType, int> typeCounts = <BristolType, int>{};
  final List<int> monthCounts = List<int>.filled(12, 0);
  final List<int> hourCounts = List<int>.filled(24, 0);
  final Map<DateTime, int> dayCounts = <DateTime, int>{};
  int total = 0;
  int timed = 0;

  for (final BowelMovement entry in entries) {
    final DateTime at = entry.occurredAt;
    final DateTime day = DateTime(at.year, at.month, at.day);
    if (day.year != year || day.isAfter(lastDay)) continue;
    total++;
    typeCounts[entry.bristolType] = (typeCounts[entry.bristolType] ?? 0) + 1;
    monthCounts[day.month - 1]++;
    dayCounts[day] = (dayCounts[day] ?? 0) + 1;
    if (!entry.dateOnly) {
      timed++;
      hourCounts[at.hour]++;
    }
  }

  DateTime? firstDay;
  DateTime? recordDay;
  int recordDayCount = 0;
  for (final DateTime day in dayCounts.keys.toList()..sort()) {
    firstDay ??= day;
    if (dayCounts[day]! > recordDayCount) {
      recordDay = day;
      recordDayCount = dayCounts[day]!;
    }
  }

  WrappedDaypart? daypart;
  int? peakHour;
  if (timed >= kWrappedMinTimedEntries) {
    final List<int> partCounts =
        List<int>.filled(WrappedDaypart.values.length, 0);
    for (int hour = 0; hour < 24; hour++) {
      partCounts[WrappedDaypart.forHour(hour).index] += hourCounts[hour];
    }
    final WrappedDaypart top = WrappedDaypart.values[_indexOfMax(partCounts)];
    daypart = top;
    // Within the winning part of the day, so the two never contradict.
    peakHour = _indexOfMax(<int>[
      for (int hour = 0; hour < 24; hour++)
        WrappedDaypart.forHour(hour) == top ? hourCounts[hour] : -1,
    ]);
  }

  return WrappedStats(
    year: year,
    lastDay: lastDay,
    total: total,
    averagePerDay:
        firstDay == null ? 0 : total / _inclusiveDays(firstDay, lastDay),
    typeCounts: typeCounts,
    monthCounts: monthCounts,
    recordDay: recordDay,
    recordDayCount: recordDayCount,
    longestStreakDays: longestStreak(dayCounts.keys),
    longestGapDays: longestGap(dayCounts.keys),
    daypart: daypart,
    peakHour: peakHour,
    previousTotal: previousTotal,
  );
}

/// Index of the first largest value.
int _indexOfMax(List<int> values) {
  int best = 0;
  for (int i = 1; i < values.length; i++) {
    if (values[i] > values[best]) best = i;
  }
  return best;
}

/// Calendar days from [first] through [last], both included (DST-safe).
int _inclusiveDays(DateTime first, DateTime last) =>
    DateTime.utc(last.year, last.month, last.day)
        .difference(DateTime.utc(first.year, first.month, first.day))
        .inDays +
    1;
