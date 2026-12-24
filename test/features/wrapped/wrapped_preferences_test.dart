import 'package:dejapoo/features/wrapped/wrapped_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('dismissal survives a restart and records only that year', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final ProviderContainer first = ProviderContainer();
    addTearDown(first.dispose);
    expect(await first.read(wrappedDismissedYearProvider.future), isNull);
    await first.read(wrappedDismissedYearProvider.notifier).dismiss(2026);
    expect(first.read(wrappedDismissedYearProvider).value, 2026);

    final ProviderContainer second = ProviderContainer();
    addTearDown(second.dispose);
    expect(await second.read(wrappedDismissedYearProvider.future), 2026);
  });

  // Loading the app straight at /wrapped dismisses before anything has read
  // the stored value.
  test('dismissing before the stored value has loaded still sticks', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(wrappedDismissedYearProvider.notifier).dismiss(2026);

    expect(await container.read(wrappedDismissedYearProvider.future), 2026);
    expect(container.read(wrappedDismissedYearProvider).value, 2026);
  });
}
