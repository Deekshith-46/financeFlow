import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_extensions.dart';

/// Solid-surface bottom sheet — no backdrop blur.
class GlassSheet extends StatelessWidget {
  const GlassSheet({
    required this.child,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final Widget             child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = context.finora;
    return Container(
      decoration: BoxDecoration(
        color       : tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border      : Border(
          top: BorderSide(color: tokens.border, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color      : tokens.cardShadowColor
                .withValues(alpha: tokens.cardShadowOpacity * 2),
            blurRadius : 32,
            offset     : const Offset(0, -8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              width : 40,
              height: 4,
              decoration: BoxDecoration(
                color        : tokens.border,
                borderRadius : BorderRadius.circular(AppTheme.radiusChip),
              ),
            ),
          ),
          Flexible(
            child: Padding(padding: padding, child: child),
          ),
        ],
      ),
    );
  }
}
