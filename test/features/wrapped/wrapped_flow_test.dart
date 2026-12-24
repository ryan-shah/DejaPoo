
import 'package:dejapoo/data/db/app_database.dart';
import 'package:dejapoo/data/repositories/drift_bowel_movement_repository.dart';
import 'package:dejapoo/data/repositories/drift_sync_state_repository.dart';
import 'package:dejapoo/data/sync/sync_service.dart';
import 'package:dejapoo/domain/domain.dart';
import 'package:dejapoo/features/settings/settings_screen.dart';
import 'package:dejapoo/features/wrapped/widgets/wrapped_banner.dart';
import 'package:dejapoo/features/wrapped/widgets/wrapped_cards.dart';
import 'package:dejapoo/features/wrapped/wrapped_screen.dart';
import 'package:dejapoo/ui/routing/app_router.dart';
import 'package:dejapoo/ui/routing/scaffold_with_nav_bar.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/shell_overrides.dart';

const String _bannerText = "Your 2026 Wrapped is here. It's been a movement.";
final DateTime _inSeason = DateTime(2026, 12, 24);

GoRouter _router(String initialLocation) => GoRouter(
      initialLocation: initialLocation,
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.wrapped,
          builder: (_, _) => const WrappedScreen(),
        ),
        StatefulShellRoute.indexedStack(
          builder: (_, _, StatefulNavigationShell shell) =>
              ScaffoldWithNavBar(navigationShell: shell),
          branches: <StatefulShellBranch>[
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: AppRoutes.home,
                  builder: (_, _) => const Center(child: Text('HomeBody')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: AppRoutes.reports,
                  builder: (_, _) => const Center(child: Text('ReportsBody')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: AppRoutes.settings,
                  builder: (_, _) => const SettingsScreen(),
                ),
              ],
            ),
          ],
        ),
      ],
    );

void main() {
  late AppDatabase db;
  late DriftBowelMovementRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftBowelMovementRepository(db);
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() => db.close());

  /// [count] entries, two a day from [firstDay], with sensitive details set.
  Future<void> seed(int count, {DateTime? firstDay, bool dateOnly = false}) {
    final DateTime start = firstDay ?? DateTime(2026, 3);
    return repo.insertAll(<BowelMovement>[
      for (int i = 0; i < count; i++)
        BowelMovement(
          id: 'e-${start.year}-$i',
          occurredAt:
              DateTime(start.year, start.month, start.day + i ~/ 2, 7, i % 2),
          dateOnly: dateOnly,
          bristolType: BristolType.type4,
          blood: true,
          note: 'private note',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
    ]);
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    DateTime? today,
    String location = AppRoutes.home,
    bool reduceMotion = false,
    Size size = const Size(400, 800),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: shellOverrides(db, today: today ?? _inSeason),
        child: MaterialApp.router(
          routerConfig: _router(location),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// See the drift + widget test rule in CLAUDE.md.
  Future<void> teardownTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  WrappedCardKind shownCard(WidgetTester tester) =>
      tester.widget<WrappedCard>(find.byType(WrappedCard)).kind;

  group('banner', () {
    for (final (String month, DateTime today) in <(String, DateTime)>[
      ('December', DateTime(2026, 12)),
      ('January', DateTime(2027, 1, 31)),
    ]) {
      testWidgets('shows in $month', (WidgetTester tester) async {
        await seed(12);
        await pumpApp(tester, today: today);
        expect(find.text(_bannerText), findsOneWidget);
        await teardownTree(tester);
      });
    }

    testWidgets('hidden out of season', (WidgetTester tester) async {
      await seed(12);
      await pumpApp(tester, today: DateTime(2026, 11, 30));
      expect(find.byType(WrappedBanner), findsNothing);
      await teardownTree(tester);
    });

    testWidgets('needs ten entries, and appears once there are',
        (WidgetTester tester) async {
      await seed(9);
      await pumpApp(tester);
      expect(find.byType(WrappedBanner), findsNothing);

      await repo.create(
        occurredAt: DateTime(2026, 6, 1, 8),
        bristolType: BristolType.type3,
      );
      await tester.pumpAndSettle();
      expect(find.byType(WrappedBanner), findsOneWidget);
      await teardownTree(tester);
    });

    testWidgets('Dismiss hides it but keeps the Settings entry',
        (WidgetTester tester) async {
      await seed(12);
      await pumpApp(tester);
      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.byType(WrappedBanner), findsNothing);

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Your 2026 Wrapped'), findsOneWidget);
      await teardownTree(tester);
    });

    testWidgets("last year's dismissal does not hide this year's banner",
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{'wrapped_dismissed_year': 2025},
      );
      await seed(12);
      await pumpApp(tester);
      expect(find.byType(WrappedBanner), findsOneWidget);
      await teardownTree(tester);
    });

    testWidgets('opening the recap dismisses it', (WidgetTester tester) async {
      await seed(12);
      await pumpApp(tester);
      await tester.tap(find.text('See my year'));
      await tester.pumpAndSettle();
      expect(find.byType(WrappedScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('HomeBody'), findsOneWidget);
      expect(find.byType(WrappedBanner), findsNothing);
      await teardownTree(tester);
    });

    testWidgets('waits behind the stale-sync banner',
        (WidgetTester tester) async {
      await seed(12);
      await DriftSyncStateRepository(db).set(
        kLastSyncAtKey,
        DateTime.now()
            .toUtc()
            .subtract(const Duration(days: 5))
            .toIso8601String(),
      );
      await pumpApp(tester);
      expect(find.byType(SyncStalenessBanner), findsOneWidget);
      expect(find.byType(WrappedBanner), findsNothing);

      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.byType(SyncStalenessBanner), findsNothing);
      expect(find.byType(WrappedBanner), findsOneWidget);
      await teardownTree(tester);
    });
  });

  // The nested navigator's modal barrier blocks the semantics of whatever was
  // painted before it, which used to hide both banners from screen readers.
  group('banner semantics', () {
    testWidgets('the wide rail is reachable without a banner',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpApp(tester, size: const Size(1200, 800));
      expect(find.semantics.byLabel(RegExp('Reports')), findsOne);
      handle.dispose();
      await teardownTree(tester);
    });

    for (final (String layout, Size size) in <(String, Size)>[
      ('narrow', const Size(400, 800)),
      ('wide', const Size(1200, 800)),
    ]) {
      testWidgets('Wrapped buttons are reachable, $layout',
          (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await seed(12);
        await pumpApp(tester, size: size);
        expect(find.semantics.byLabel(_bannerText), findsOne);
        expect(find.semantics.byLabel('See my year'), findsOne);
        expect(find.semantics.byLabel('Dismiss'), findsOne);
        // The navigation beside or below the banner must survive too.
        expect(find.semantics.byLabel(RegExp('Reports')), findsOne);
        handle.dispose();
        await teardownTree(tester);
      });

      testWidgets('stale-sync buttons are reachable, $layout',
          (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await DriftSyncStateRepository(db).set(
          kLastSyncAtKey,
          DateTime.now()
              .toUtc()
              .subtract(const Duration(days: 5))
              .toIso8601String(),
        );
        await pumpApp(tester, size: size);
        expect(find.semantics.byLabel('Sync now'), findsOne);
        expect(find.semantics.byLabel('Later'), findsOne);
        expect(find.semantics.byLabel(RegExp('Reports')), findsOne);
        handle.dispose();
        await teardownTree(tester);
      });
    }
  });

  testWidgets('Settings has no entry out of season',
      (WidgetTester tester) async {
    await seed(12);
    await pumpApp(
      tester,
      today: DateTime(2027, 2),
      location: AppRoutes.settings,
    );
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Your 2026 Wrapped'), findsNothing);
    await teardownTree(tester);
  });

  group('screen', () {
    testWidgets('walks every card without overflow or private details',
        (WidgetTester tester) async {
      await seed(12);
      await seed(4, firstDay: DateTime(2025, 3));
      await pumpApp(tester, location: AppRoutes.wrapped);

      for (final WrappedCardKind kind in WrappedCardKind.values) {
        expect(shownCard(tester), kind);
        expect(tester.takeException(), isNull);
        expect(find.textContaining('private note'), findsNothing);
        expect(find.textContaining('lood'), findsNothing);
        if (kind != WrappedCardKind.values.last) {
          await tester.tap(find.byTooltip('Next card'));
          await tester.pumpAndSettle();
        }
      }
      expect(find.text('12'), findsOneWidget);
      await teardownTree(tester);
    });

    testWidgets('skips cards without data', (WidgetTester tester) async {
      await seed(12, dateOnly: true);
      await pumpApp(tester, location: AppRoutes.wrapped);

      final List<WrappedCardKind> shown = <WrappedCardKind>[shownCard(tester)];
      for (int i = 0; i < 7; i++) {
        await tester.tap(find.byTooltip('Next card'));
        await tester.pumpAndSettle();
        shown.add(shownCard(tester));
      }
      expect(shown, isNot(contains(WrappedCardKind.time)));
      expect(shown, isNot(contains(WrappedCardKind.versus)));
      expect(shown.last, WrappedCardKind.recap);
      await teardownTree(tester);
    });

    testWidgets('moves by tap zones, swipe and arrow keys; Esc closes',
        (WidgetTester tester) async {
      await seed(12);
      await pumpApp(tester, location: AppRoutes.wrapped);

      await tester.tapAt(const Offset(350, 400));
      await tester.pumpAndSettle();
      expect(shownCard(tester), WrappedCardKind.total);

      await tester.tapAt(const Offset(40, 400));
      await tester.pumpAndSettle();
      expect(shownCard(tester), WrappedCardKind.intro);

      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(shownCard(tester), WrappedCardKind.total);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(shownCard(tester), WrappedCardKind.type);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(shownCard(tester), WrappedCardKind.total);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('HomeBody'), findsOneWidget);
      await teardownTree(tester);
    });

    testWidgets('reduced motion shows the finished card at once',
        (WidgetTester tester) async {
      await seed(12);
      await pumpApp(
        tester,
        location: AppRoutes.wrapped,
        reduceMotion: true,
      );
      await tester.tap(find.byTooltip('Next card'));
      await tester.pump();
      await tester.pump();
      expect(shownCard(tester), WrappedCardKind.total);
      expect(find.text('12'), findsOneWidget);
      await teardownTree(tester);
    });

    testWidgets('exports a 1080x1920 PNG even from a wide window',
        (WidgetTester tester) async {
      await seed(12);
      await pumpApp(
        tester,
        location: AppRoutes.wrapped,
        size: const Size(1200, 700),
      );
      final WrappedScreenState state =
          tester.state(find.byType(WrappedScreen));
      final Uint8List bytes = (await tester.runAsync(
        () => state.captureCurrentCard(WrappedCardKind.intro),
      ))!;
      expect(bytes.sublist(0, 4), <int>[0x89, 0x50, 0x4E, 0x47]);
      // PNG IHDR: width and height as big-endian uint32 at offsets 16 and 20.
      final ByteData header = ByteData.sublistView(bytes);
      expect(header.getUint32(16), 1080);
      expect(header.getUint32(20), 1920);
      await teardownTree(tester);
    });

    testWidgets('says so when there is too little to show',
        (WidgetTester tester) async {
      await seed(3);
      await pumpApp(tester, location: AppRoutes.wrapped);
      expect(find.textContaining('Nothing to wrap up yet'), findsOneWidget);
      await teardownTree(tester);
    });
  });
}
