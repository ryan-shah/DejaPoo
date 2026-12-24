import 'package:dejapoo/domain/wrapped.dart';
import 'package:dejapoo/ui/theme/app_colors.dart';
import 'package:dejapoo/ui/theme/tokens.dart';
import 'package:dejapoo/ui/widgets/bristol_icon.dart';
import 'package:flutter/material.dart';

/// Logical size every card is laid out at. Fixed so the exported PNG (1080 x
/// 1920 at 3x) matches what is on screen whatever the device.
const Size wrappedCardSize = Size(360, 640);

const Color _ink = Color(0xFF16301F);

/// The recap's cards, in the order they are shown.
enum WrappedCardKind {
  intro(AppColors.forestGreen, AppColors.offWhite, AppColors.amber),
  total(AppColors.amber, _ink, AppColors.forestGreen),
  type(Color(0xFF4B2E83), AppColors.offWhite, AppColors.freshMint),
  time(Color(0xFF1F2A52), AppColors.offWhite, AppColors.amber),
  month(AppColors.freshMint, _ink, AppColors.forestGreen),
  record(Color(0xFF9C3B3B), AppColors.offWhite, AppColors.amber),
  streak(Color(0xFF1F5C60), AppColors.offWhite, AppColors.freshMint),
  healthy(AppColors.warmSand, _ink, AppColors.forestGreen),
  versus(Color(0xFF2F4A8A), AppColors.offWhite, AppColors.amber),
  recap(Color(0xFF1A1F1A), AppColors.offWhite, AppColors.freshMint);

  const WrappedCardKind(this.background, this.foreground, this.accent);

  final Color background;
  final Color foreground;
  final Color accent;
}

/// The cards [stats] has enough data for.
List<WrappedCardKind> wrappedCardsFor(WrappedStats stats) => <WrappedCardKind>[
      for (final WrappedCardKind kind in WrappedCardKind.values)
        if (switch (kind) {
          WrappedCardKind.time => stats.daypart != null,
          WrappedCardKind.record => stats.recordDayCount > 1,
          WrappedCardKind.versus => stats.previousTotal > 0,
          _ => true,
        })
          kind,
    ];

/// One recap card at [wrappedCardSize].
///
/// Purely presentational and opaque, so it can be rasterised as-is.
/// [progress] (0-1) drives the entrance animation; at 1 the card is final.
class WrappedCard extends StatelessWidget {
  const WrappedCard({
    required this.kind,
    required this.stats,
    this.progress = const AlwaysStoppedAnimation<double>(1),
    super.key,
  });

  final WrappedCardKind kind;
  final WrappedStats stats;
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    final _CardContent content = _contentFor(kind, stats);
    final TextTheme text = Theme.of(context).textTheme.apply(
          bodyColor: kind.foreground,
          displayColor: kind.foreground,
        );

    return Semantics(
      container: true,
      label: content.semantics,
      child: ExcludeSemantics(
        // The canvas is a fixed size, so its text cannot grow; the semantics
        // label above carries the content for assistive tech.
        child: MediaQuery.withNoTextScaling(
          child: Material(
            color: kind.background,
            child: SizedBox.fromSize(
              size: wrappedCardSize,
              child: ClipRect(
                child: Stack(
                  children: <Widget>[
                    ..._decorations(),
                    Padding(
                      padding: const EdgeInsets.all(Spacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            content.headline,
                            style: text.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                          Expanded(
                            child: Center(
                              child: AnimatedBuilder(
                                animation: progress,
                                builder: (BuildContext context, _) {
                                  final double t = Curves.easeOutCubic
                                      .transform(progress.value);
                                  return Opacity(
                                    opacity: t,
                                    child: Transform.scale(
                                      scale: 0.8 + 0.2 * t,
                                      child: content.hero(text, t),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          if (content.footer.isNotEmpty)
                            Text(content.footer, style: text.titleMedium),
                          const SizedBox(height: Spacing.lg),
                          Text(
                            'DejaPoo Wrapped ${stats.year}',
                            style: text.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Two translucent circles, mirrored on alternate cards. Both sit wholly
  /// inside the card: a cut-off one would show a hard edge wherever the screen
  /// around the card shares its color.
  List<Widget> _decorations() {
    final bool flip = kind.index.isOdd;
    Widget circle(double diameter) => DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: kind.accent.withValues(alpha: 0.14),
          ),
          child: SizedBox.square(dimension: diameter),
        );
    const double inset = Spacing.sm;
    return <Widget>[
      Positioned(
        top: 120,
        left: flip ? inset : null,
        right: flip ? null : inset,
        child: circle(300),
      ),
      Positioned(
        bottom: inset,
        left: flip ? null : inset,
        right: flip ? inset : null,
        child: circle(100),
      ),
    ];
  }
}

class _CardContent {
  const _CardContent({
    required this.headline,
    required this.hero,
    required this.footer,
    required this.semantics,
  });

  final String headline;

  /// Builds the centerpiece at entrance progress `t` (0-1).
  final Widget Function(TextTheme text, double t) hero;
  final String footer;
  final String semantics;
}

_CardContent _contentFor(WrappedCardKind kind, WrappedStats s) {
  final bool soFar = s.lastDay.month != 12 || s.lastDay.day != 31;

  /// Content whose hero is one big number with a caption.
  _CardContent number({
    required String headline,
    required int value,
    required String caption,
    required String footer,
    String prefix = '',
    String suffix = '',
  }) {
    return _CardContent(
      headline: headline,
      footer: footer,
      semantics: '$headline. $prefix$value$suffix $caption. $footer',
      hero: (TextTheme text, double t) => Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _BigText(
            '$prefix${(value * t).round()}$suffix',
            color: kind.accent,
          ),
          Text(
            caption,
            style: text.titleLarge,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  switch (kind) {
    case WrappedCardKind.intro:
      return _CardContent(
        headline: 'Your ${s.year} in review',
        footer: soFar
            ? "It's been a movement. And it's not over yet."
            : "It's been a movement.",
        semantics: "Your ${s.year} in review. It's been a movement.",
        hero: (TextTheme text, double t) => BristolIcon(
          type: BristolType.type4,
          size: 200,
          color: kind.accent,
        ),
      );

    case WrappedCardKind.total:
      return number(
        headline: soFar ? 'Dropped so far' : 'What you dropped',
        value: s.total,
        caption: 'number twos',
        footer: "That's ${s.averagePerDay.toStringAsFixed(1)} a day. "
            'You really put in the work.',
      );

    case WrappedCardKind.type:
      final BristolType? type = s.topType;
      if (type == null) return _emptyContent;
      final String footer =
          '${_percent(s.topTypePercentage)} of your year. Stick with what works.';
      return _CardContent(
        headline: 'Your #1 number two',
        footer: footer,
        semantics:
            'Your number one number two: type ${type.number}, ${type.label}. '
            '$footer',
        hero: (TextTheme text, double t) => Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            BristolIcon(type: type, size: 170, color: kind.accent),
            const SizedBox(height: Spacing.md),
            Text(
              'Type ${type.number}',
              style: text.displaySmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(
              type.label,
              style: text.titleLarge,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );

    case WrappedCardKind.time:
      final WrappedDaypart? daypart = s.daypart;
      final int? hour = s.peakHour;
      if (daypart == null || hour == null) return _emptyContent;
      final (IconData icon, String name, String line) = switch (daypart) {
        WrappedDaypart.earlyBird => (
            Icons.wb_twilight,
            'Early bird',
            'You rise, you shine, you go.',
          ),
        WrappedDaypart.nineToFiver => (
            Icons.work_outline,
            'Nine-to-fiver',
            'Doing your business during business hours.',
          ),
        WrappedDaypart.eveningRegular => (
            Icons.weekend_outlined,
            'Evening regular',
            'You like to end the day with a clean slate.',
          ),
        WrappedDaypart.nightOwl => (
            Icons.nightlight_outlined,
            'Night owl',
            'Things that go plop in the night.',
          ),
      };
      final String footer = 'Rush hour: ${_hourLabel(hour)}. $line';
      return _CardContent(
        headline: 'When nature calls',
        footer: footer,
        semantics: 'When nature calls. $name. $footer',
        hero: (TextTheme text, double t) => Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 150, color: kind.accent),
            const SizedBox(height: Spacing.md),
            _FitText(
              name,
              style: text.displaySmall?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      );

    case WrappedCardKind.month:
      final String month = _monthNames[s.busiestMonth - 1];
      final int count = s.monthCounts[s.busiestMonth - 1];
      final String footer = '$count in one month. Your plumbing remembers.';
      return _CardContent(
        headline: 'You were on a real run in',
        footer: footer,
        semantics: 'You were on a real run in $month. $footer',
        hero: (TextTheme text, double t) => Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _FitText(
              month,
              style: text.displayMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: kind.foreground,
              ),
            ),
            const SizedBox(height: Spacing.lg),
            _MonthBars(
              counts: s.monthCounts,
              highlighted: s.busiestMonth - 1,
              color: kind.accent,
              labelStyle: text.labelLarge,
              t: t,
            ),
          ],
        ),
      );

    case WrappedCardKind.record:
      final DateTime? day = s.recordDay;
      if (day == null) return _emptyContent;
      return number(
        headline: 'Your personal best',
        value: s.recordDayCount,
        caption: 'in a single day',
        footer: '${_monthNames[day.month - 1]} ${day.day}. '
            'We salute you, and your seat.',
      );

    case WrappedCardKind.streak:
      final int gap = s.longestGapDays;
      return number(
        headline: 'On a roll',
        value: s.longestStreakDays,
        caption: s.longestStreakDays == 1 ? 'day streak' : 'days in a row',
        footer: gap == 0
            ? 'Not one day off. Clockwork.'
            : 'Then there was the great drought: '
                '$gap ${gap == 1 ? 'day' : 'days'} without a log.',
      );

    case WrappedCardKind.healthy:
      return number(
        headline: s.healthyPercentage >= 50
            ? 'Smooth operator'
            : 'You like to mix it up',
        value: s.healthyPercentage.round(),
        suffix: '%',
        caption: 'were types 3 to 5',
        footer: 'The middle of the Bristol chart.',
      );

    case WrappedCardKind.versus:
      final int difference = s.total - s.previousTotal;
      final int lastYear = s.year - 1;
      final String period =
          soFar ? 'by this date in $lastYear' : 'in all of $lastYear';
      return number(
        headline: difference > 0
            ? 'You outdid yourself'
            : difference < 0
                ? 'You held it together'
                : 'Same old, same old',
        prefix: difference > 0
            ? '+'
            : difference < 0
                ? '-'
                : '',
        value: difference.abs(),
        caption: 'compared with $lastYear',
        footer: '${s.total} this year, ${s.previousTotal} $period.',
      );

    case WrappedCardKind.recap:
      final BristolType? type = s.topType;
      final List<(String, String)> rows = <(String, String)>[
        ('Total', '${s.total}'),
        ('Daily average', s.averagePerDay.toStringAsFixed(1)),
        if (type != null) ('Top type', 'Type ${type.number}'),
        ('Types 3 to 5', _percent(s.healthyPercentage)),
        ('Busiest month', _monthNames[s.busiestMonth - 1]),
        ('Longest streak', _days(s.longestStreakDays)),
      ];
      return _CardContent(
        headline: "That's a wrap. Don't forget to flush.",
        footer: '',
        semantics: 'Your ${s.year} recap. '
            '${rows.map(((String, String) r) => '${r.$1}: ${r.$2}').join('. ')}',
        hero: (TextTheme text, double t) => Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final (String label, String value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
                child: Row(
                  children: <Widget>[
                    Expanded(child: Text(label, style: text.titleMedium)),
                    Text(
                      value,
                      style: text.titleLarge?.copyWith(
                        color: kind.accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
  }
}

/// Stand-in for cards [wrappedCardsFor] never returns.
final _CardContent _emptyContent = _CardContent(
  headline: '',
  footer: '',
  semantics: '',
  hero: (_, _) => const SizedBox.shrink(),
);

String _percent(double value) => '${value.round()}%';

String _days(int count) => '$count ${count == 1 ? 'day' : 'days'}';

String _hourLabel(int hour) {
  final int twelve = hour % 12 == 0 ? 12 : hour % 12;
  return '$twelve ${hour < 12 ? 'AM' : 'PM'}';
}

const List<String> _monthNames = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Single-line text that shrinks to the available width.
class _FitText extends StatelessWidget {
  const _FitText(this.data, {this.style});

  final String data;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(data, style: style, maxLines: 1),
      );
}

class _BigText extends StatelessWidget {
  const _BigText(this.data, {required this.color});

  final String data;
  final Color color;

  @override
  Widget build(BuildContext context) => _FitText(
        data,
        style: Theme.of(context).textTheme.displayLarge?.copyWith(
              fontSize: 140,
              height: 1.1,
              fontWeight: FontWeight.w900,
              color: color,
            ),
      );
}

class _MonthBars extends StatelessWidget {
  const _MonthBars({
    required this.counts,
    required this.highlighted,
    required this.color,
    required this.labelStyle,
    required this.t,
  });

  static const double _maxHeight = 150;

  final List<int> counts;
  final int highlighted;
  final Color color;
  final TextStyle? labelStyle;
  final double t;

  @override
  Widget build(BuildContext context) {
    final int max = counts[highlighted] == 0 ? 1 : counts[highlighted];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        for (int i = 0; i < counts.length; i++)
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  height: _maxHeight * counts[i] / max * t,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color:
                        i == highlighted ? color : color.withValues(alpha: 0.4),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(Spacing.xs),
                    ),
                  ),
                ),
                const SizedBox(height: Spacing.xs),
                Text(_monthNames[i][0], style: labelStyle),
              ],
            ),
          ),
      ],
    );
  }
}
