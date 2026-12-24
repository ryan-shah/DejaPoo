import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'wrapped_preferences.g.dart';

const String _dismissedYearKey = 'wrapped_dismissed_year';

/// The most recent recap year whose banner was dismissed (or opened) on this
/// device, or null if none was.
///
/// Storing the year rather than a flag is what brings the banner back next
/// December. Device-local only — this must NEVER be included in the Google
/// Drive sync snapshot, which only carries `BowelMovement` records.
@Riverpod(keepAlive: true)
class WrappedDismissedYear extends _$WrappedDismissedYear {
  @override
  Future<int?> build() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_dismissedYearKey);
  }

  /// Hides the banner for the [year] recap.
  Future<void> dismiss(int year) async {
    state = AsyncData<int?>(year);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_dismissedYearKey, year);
  }
}
