import 'package:flutter/material.dart';

import 'superhands_colors.dart';
import 'superhands_spacing.dart';

/// Standard screen status variants required across every SuperHands screen.
enum ScreenStatusKind {
  loading,
  error,
  disconnected,
  success,
}

/// Borderless OLED status card used for loading, error, disconnected, and success states.
class StatePanel extends StatelessWidget {
  const StatePanel({
    required this.kind,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final ScreenStatusKind kind;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (Color background, Color foreground, IconData icon) = switch (kind) {
      ScreenStatusKind.loading => (
          SuperHandsColors.card,
          SuperHandsColors.accent,
          Icons.sync_rounded,
        ),
      ScreenStatusKind.error => (
          SuperHandsColors.errorSurface,
          SuperHandsColors.error,
          Icons.error_rounded,
        ),
      ScreenStatusKind.disconnected => (
          SuperHandsColors.warningSurface,
          SuperHandsColors.warning,
          Icons.wifi_off_rounded,
        ),
      ScreenStatusKind.success => (
          SuperHandsColors.accentSurface,
          SuperHandsColors.accent,
          Icons.check_circle_rounded,
        ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(SuperHandsSpacing.lg),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusLarge),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (kind == ScreenStatusKind.loading)
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: foreground,
                  ),
                )
              else
                Icon(icon, color: foreground, size: 28),
              const SizedBox(width: SuperHandsSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: SuperHandsSpacing.sm),
          Text(
            message,
            style: textTheme.bodyMedium,
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: SuperHandsSpacing.md),
            FilledButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
