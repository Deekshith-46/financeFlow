import 'package:flutter/material.dart';

/// Plain scaffold background wrapper — no blur, no orbs, no transparency.
///
/// Simply fills the screen with the scaffold background colour and
/// wraps the child in a SafeArea so callers don't have to repeat it.
class FinoraBackdrop extends StatelessWidget {
  const FinoraBackdrop({required this.child, this.padding, super.key});

  final Widget                  child;
  final EdgeInsetsGeometry?     padding;

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return ColoredBox(
      color: bg,
      child: SafeArea(
        child: padding == null
            ? child
            : Padding(padding: padding!, child: child),
      ),
    );
  }
}
