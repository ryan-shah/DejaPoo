import 'package:dejapoo/data/providers.dart';
import 'package:dejapoo/domain/domain.dart';
import 'package:dejapoo/domain/wrapped.dart';
import 'package:dejapoo/features/wrapped/wrapped_preferences.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'wrapped_providers.g.dart';

/// Today's local calendar date, as far as the recap is concerned.
///
/// Re-read whenever the app resumes, so an app left in the background over
/// Nov 30 still notices the season starting. Tests override it.
@Riverpod(keepAlive: true)
DateTime wrappedToday(Ref ref) {
  final AppLifecycleListener listener =
      AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
  final DateTime now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// The recap for the current season, updating live as entries change.
///
/// Emits null out of season, without touching the database.
@riverpod
Stream<WrappedStats?> wrappedStats(Ref ref) {
  final DateTime today = ref.watch(wrappedTodayProvider);
  final int? year = wrappedYearFor(today);
  if (year == null) return Stream<WrappedStats?>.value(null);

  final BowelMovementRepository repo =
      ref.watch(bowelMovementRepositoryProvider);
  final DateTime previousLastDay =
      sameDayPreviousYear(wrappedLastDay(year, today));
  return repo
      .watchRange(DateTime(year), DateTime(year + 1))
      .asyncMap((List<BowelMovement> entries) async {
    return computeWrappedStats(
      entries: entries,
      year: year,
      today: today,
      previousTotal:
          await repo.totalCount(DateTime(year - 1), previousLastDay),
    );
  });
}

/// The year whose recap can be opened right now, or null when it is out of
/// season, still loading, or there is too little data to tell a story.
@riverpod
int? wrappedAvailableYear(Ref ref) {
  final WrappedStats? stats = ref.watch(wrappedStatsProvider).value;
  return stats != null && stats.hasEnoughData ? stats.year : null;
}

/// The year to announce in the shell banner, or null for no banner.
@riverpod
int? wrappedBannerYear(Ref ref) {
  final int? year = ref.watch(wrappedAvailableYearProvider);
  final AsyncValue<int?> dismissed = ref.watch(wrappedDismissedYearProvider);
  // Stay hidden while loading rather than flash a dismissed banner.
  if (year == null || !dismissed.hasValue) return null;
  return dismissed.value == year ? null : year;
}
