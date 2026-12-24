import 'package:dejapoo/features/wrapped/wrapped_preferences.dart';
import 'package:dejapoo/ui/routing/app_router.dart';
import 'package:dejapoo/ui/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Announces the [year] recap. Shown by the shell above every tab; whether to
/// show it is decided by `wrappedBannerYearProvider`.
class WrappedBanner extends ConsumerWidget {
  const WrappedBanner({required this.year, super.key});

  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final Color foreground = theme.colorScheme.onPrimaryContainer;

    return MaterialBanner(
      backgroundColor: theme.colorScheme.primaryContainer,
      contentTextStyle: theme.textTheme.bodyMedium?.copyWith(color: foreground),
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: Spacing.sm,
      ),
      leading: Icon(Icons.celebration_outlined, color: foreground),
      content: Text("Your $year Wrapped is here. It's been a movement."),
      actions: <Widget>[
        TextButton(
          style: TextButton.styleFrom(foregroundColor: foreground),
          onPressed: () => context.push(AppRoutes.wrapped),
          child: const Text('See my year'),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: foreground),
          onPressed: () =>
              ref.read(wrappedDismissedYearProvider.notifier).dismiss(year),
          child: const Text('Dismiss'),
        ),
      ],
    );
  }
}
