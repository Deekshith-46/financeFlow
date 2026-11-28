import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_extensions.dart';

/// Solid-surface card — no backdrop blur, no transparency.
///
/// [tint] overrides the surface colour with a fully opaque pastel.
/// Animated press-scale fires when [onTap] is provided.
class GlassCard extends StatefulWidget {
  const GlassCard({
    required this.child,
    this.tint,
    this.padding = const EdgeInsets.all(18),
    this.radius = AppTheme.radiusCard,
    this.onTap,
    this.border = true,
    this.shadow = true,
    super.key,
  });

  final Widget             child;
  final Color?             tint;
  final EdgeInsetsGeometry padding;
  final double             radius;
  final VoidCallback?      onTap;
  final bool               border;
  final bool               shadow;

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.finora;
    final isDark  = Theme.of(context).brightness == Brightness.dark;

    final surface = widget.tint ?? tokens.surface;
    final radius  = BorderRadius.circular(widget.radius);

    return AnimatedScale(
      scale   : _pressed && widget.onTap != null ? 0.975 : 1.0,
      duration: AppTheme.micro,
      curve   : Curves.easeOut,
      child: Container(
        decoration: BoxDecoration(
          color       : surface,
          borderRadius: radius,
          border: widget.border
              ? Border.all(
                  color: isDark ? tokens.border : tokens.border,
                  width: 1,
                )
              : null,
          boxShadow: widget.shadow
              ? [
                  BoxShadow(
                    color      : tokens.cardShadowColor
                        .withValues(alpha: tokens.cardShadowOpacity),
                    blurRadius : isDark ? 20 : 12,
                    spreadRadius: isDark ? -2 : -1,
                    offset     : const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Material(
          color           : Colors.transparent,
          borderRadius    : radius,
          child: InkWell(
            onTap           : widget.onTap,
            borderRadius    : radius,
            splashColor     : tokens.textPrimary.withValues(alpha: 0.04),
            highlightColor  : tokens.textPrimary.withValues(alpha: 0.03),
            onHighlightChanged: widget.onTap != null
                ? (v) => setState(() => _pressed = v)
                : null,
            child: Padding(
              padding: widget.padding,
              child  : widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
