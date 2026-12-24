import 'dart:async';
import 'dart:math';

import 'package:dejapoo/data/export/file_delivery.dart';
import 'package:dejapoo/domain/wrapped.dart';
import 'package:dejapoo/features/wrapped/widgets/wrapped_cards.dart';
import 'package:dejapoo/features/wrapped/wrapped_preferences.dart';
import 'package:dejapoo/features/wrapped/wrapped_providers.dart';
import 'package:dejapoo/ui/routing/app_router.dart';
import 'package:dejapoo/ui/theme/tokens.dart';
import 'package:dejapoo/ui/widgets/capture_png.dart';
import 'package:dejapoo/ui/widgets/error_retry_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Full-screen end-of-year recap: one stat per card, moved through by tapping,
/// swiping, the arrow keys or the buttons. Never advances by itself.
class WrappedScreen extends ConsumerStatefulWidget {
  const WrappedScreen({super.key});

  @override
  ConsumerState<WrappedScreen> createState() => WrappedScreenState();
}

/// State for [WrappedScreen]. Public so tests can drive [captureCurrentCard]
/// directly instead of going through the platform share sheet.
class WrappedScreenState extends ConsumerState<WrappedScreen>
    with SingleTickerProviderStateMixin {
  final PageController _pages = PageController();
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  final Map<WrappedCardKind, GlobalKey> _cardKeys =
      <WrappedCardKind, GlobalKey>{
    for (final WrappedCardKind kind in WrappedCardKind.values)
      kind: GlobalKey(),
  };

  /// Cards whose entrance has been started; they stay complete afterwards.
  final Set<WrappedCardKind> _entered = <WrappedCardKind>{};
  int _index = 0;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    // Opening the recap counts as having seen the banner.
    ref.listenManual<AsyncValue<WrappedStats?>>(
      wrappedStatsProvider,
      (_, AsyncValue<WrappedStats?> next) {
        final WrappedStats? stats = next.value;
        if (stats == null || !stats.hasEnoughData) return;
        // Deferred: providers must not be modified while widgets build.
        Future<void>.microtask(() {
          if (!mounted) return;
          ref.read(wrappedDismissedYearProvider.notifier).dismiss(stats.year);
        });
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _pages.dispose();
    _entrance.dispose();
    super.dispose();
  }

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  void _goTo(int index, int count) {
    if (index < 0 || index >= count) return;
    if (_reduceMotion) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  /// Rasterises the card on screen, in its final state, to PNG bytes.
  Future<Uint8List> captureCurrentCard(WrappedCardKind kind) async {
    if (_entrance.value < 1) {
      _entrance.value = 1;
      await WidgetsBinding.instance.endOfFrame;
    }
    return capturePng(_cardKeys[kind]!);
  }

  Future<void> _share(WrappedCardKind kind, int year) async {
    setState(() => _sharing = true);
    try {
      final Uint8List bytes = await captureCurrentCard(kind);
      await deliverFile(
        bytes,
        'dejapoo_wrapped_${year}_${kind.name}.png',
        'image/png',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ref.watch(wrappedStatsProvider).when(
          loading: () => _message(const CircularProgressIndicator()),
          error: (Object error, _) => _message(
            ErrorRetryWidget(
              error: error,
              onRetry: () => ref.invalidate(wrappedStatsProvider),
            ),
          ),
          data: (WrappedStats? stats) {
            if (stats == null || !stats.hasEnoughData) {
              return _message(
                const Text(
                  'Nothing to wrap up yet. Log a few more and check back.',
                  textAlign: TextAlign.center,
                ),
              );
            }
            return _story(stats);
          },
        );
  }

  Widget _message(Widget child) => Scaffold(
        appBar: AppBar(leading: CloseButton(onPressed: _close)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(Spacing.lg),
            child: child,
          ),
        ),
      );

  Widget _story(WrappedStats stats) {
    final List<WrappedCardKind> cards = wrappedCardsFor(stats);
    // A sync can remove a card while the recap is open.
    final int index = min(_index, cards.length - 1);
    final WrappedCardKind current = cards[index];
    if (_entered.add(current)) {
      if (_reduceMotion) {
        _entrance.value = 1;
      } else {
        _entrance.forward(from: 0);
      }
    }

    final Color foreground = current.foreground;
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _goTo(index + 1, cards.length),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _goTo(index - 1, cards.length),
        const SingleActivator(LogicalKeyboardKey.escape): _close,
      },
      child: Focus(
        autofocus: true,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: ThemeData.estimateBrightnessForColor(current.background) ==
                  Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: Scaffold(
            // Same color as the card, so the letterboxing around it vanishes.
            backgroundColor: current.background,
            body: SafeArea(
              child: IconTheme.merge(
                data: IconThemeData(color: foreground),
                child: Column(
                  children: <Widget>[
                    _topBar(index, cards.length, foreground),
                    Expanded(child: _pageView(stats, cards, current)),
                    _controls(stats, index, cards, foreground),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(int index, int count, Color foreground) => Padding(
        padding: const EdgeInsets.only(left: Spacing.md),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Semantics(
                label: 'Card ${index + 1} of $count',
                child: Row(
                  children: <Widget>[
                    for (int i = 0; i < count; i++)
                      Expanded(
                        child: Container(
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: foreground.withValues(
                              alpha: i <= index ? 1 : 0.3,
                            ),
                            borderRadius: BorderRadius.circular(Radii.full),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close),
              color: foreground,
              tooltip: 'Close',
              onPressed: _close,
            ),
          ],
        ),
      );

  Widget _pageView(
    WrappedStats stats,
    List<WrappedCardKind> cards,
    WrappedCardKind current,
  ) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) =>
          GestureDetector(
        // The previous/next buttons serve assistive tech instead.
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTapUp: (TapUpDetails details) {
          final bool back =
              details.localPosition.dx < constraints.maxWidth / 3;
          _goTo(cards.indexOf(current) + (back ? -1 : 1), cards.length);
        },
        child: PageView.builder(
          controller: _pages,
          itemCount: cards.length,
          onPageChanged: (int index) => setState(() => _index = index),
          itemBuilder: (BuildContext context, int i) {
            final WrappedCardKind kind = cards[i];
            return ColoredBox(
              color: kind.background,
              child: Center(
                child: FittedBox(
                  child: RepaintBoundary(
                    key: _cardKeys[kind],
                    child: WrappedCard(
                      kind: kind,
                      stats: stats,
                      progress: kind == current
                          ? _entrance
                          : AlwaysStoppedAnimation<double>(
                              _entered.contains(kind) ? 1 : 0,
                            ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _controls(
    WrappedStats stats,
    int index,
    List<WrappedCardKind> cards,
    Color foreground,
  ) {
    final Color disabled = foreground.withValues(alpha: 0.3);
    return Padding(
      padding: const EdgeInsets.all(Spacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          IconButton(
            icon: const Icon(Icons.arrow_back),
            color: foreground,
            disabledColor: disabled,
            tooltip: 'Previous card',
            onPressed:
                index == 0 ? null : () => _goTo(index - 1, cards.length),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: foreground,
              disabledForegroundColor: disabled,
            ),
            onPressed: _sharing
                ? null
                : () => unawaited(_share(cards[index], stats.year)),
            icon: const Icon(kIsWeb ? Icons.download : Icons.ios_share),
            label: const Text(kIsWeb ? 'Download image' : 'Share image'),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward),
            color: foreground,
            disabledColor: disabled,
            tooltip: 'Next card',
            onPressed: index == cards.length - 1
                ? null
                : () => _goTo(index + 1, cards.length),
          ),
        ],
      ),
    );
  }
}
