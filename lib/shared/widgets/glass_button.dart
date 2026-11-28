import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_extensions.dart';

/// Solid-surface button — no backdrop blur.
///
/// [primary] = true  → coral gradient fill with shadow.
/// [primary] = false → outlined/surface style.
class GlassButton extends StatefulWidget {
  const GlassButton({
    required this.label,
    required this.onPressed,
    this.leading,
    this.trailing,
    this.isLoading = false,
    this.primary = true,
    this.expand = true,
    this.height = 52,
    this.gradientColors,
    this.foregroundColor,
    this.shadowColor,
    this.borderColor,
    super.key,
  });

  final Widget         label;
  final VoidCallback?  onPressed;
  final Widget?        leading;
  final Widget?        trailing;
  final bool           isLoading;
  final bool           primary;
  final bool           expand;
  final double         height;
  final List<Color>?   gradientColors;
  final Color?         foregroundColor;
  final Color?         shadowColor;
  final Color?         borderColor;

  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens     = context.finora;
    final isDark     = Theme.of(context).brightness == Brightness.dark;
    final isDisabled = widget.onPressed == null || widget.isLoading;

    final fg = widget.foregroundColor ??
        (widget.primary
            ? Colors.white
            : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary));

    Widget content = Row(
      mainAxisSize      : widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment : MainAxisAlignment.center,
      children: [
        if (widget.leading != null) ...[
          IconTheme.merge(data: IconThemeData(color: fg, size: 20), child: widget.leading!),
          const SizedBox(width: 8),
        ],
        if (widget.isLoading)
          SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
          )
        else
          DefaultTextStyle.merge(
            style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 15),
            child: widget.label,
          ),
        if (widget.trailing != null && !widget.isLoading) ...[
          const SizedBox(width: 8),
          IconTheme.merge(data: IconThemeData(color: fg, size: 20), child: widget.trailing!),
        ],
      ],
    );

    return AnimatedScale(
      scale   : _pressed && !isDisabled ? 0.975 : 1.0,
      duration: AppTheme.micro,
      curve   : Curves.easeOut,
      child: GestureDetector(
        onTapDown   : (_) { if (!isDisabled) setState(() => _pressed = true); },
        onTapUp     : (_) => setState(() => _pressed = false),
        onTapCancel : ()  => setState(() => _pressed = false),
        onTap       : isDisabled ? null : widget.onPressed,
        child: Opacity(
          opacity: isDisabled ? 0.52 : 1.0,
          child: Container(
            width : widget.expand ? double.infinity : null,
            height: widget.height,
            decoration: widget.primary
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    gradient    : LinearGradient(
                      begin : Alignment.topLeft,
                      end   : Alignment.bottomRight,
                      colors: widget.gradientColors ??
                          const [Color(0xFFFF8C6B), AppColors.primaryCoral],
                    ),
                    border: widget.borderColor == null
                        ? null
                        : Border.all(color: widget.borderColor!),
                    boxShadow: [
                      BoxShadow(
                        color      : (widget.shadowColor ?? AppColors.primaryCoral)
                            .withValues(alpha: 0.24),
                        blurRadius : 16,
                        offset     : const Offset(0, 6),
                        spreadRadius: -2,
                      ),
                    ],
                  )
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    color       : tokens.surface,
                    border      : Border.all(color: tokens.border),
                  ),
            child: Center(child: content),
          ),
        ),
      ),
    );
  }
}
