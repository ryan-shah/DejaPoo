import 'package:dejapoo/ui/routing/app_router.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('wrappedRedirect', () {
    test('lets the recap open in season', () {
      expect(wrappedRedirect(DateTime(2026, 12)), isNull);
      expect(wrappedRedirect(DateTime(2027, 1, 31, 23, 59)), isNull);
    });

    test('sends everyone Home out of season', () {
      expect(wrappedRedirect(DateTime(2026, 11, 30, 23, 59)), AppRoutes.home);
      expect(wrappedRedirect(DateTime(2027, 2)), AppRoutes.home);
    });
  });
}
