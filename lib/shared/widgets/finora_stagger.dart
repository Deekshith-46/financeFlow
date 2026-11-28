import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';

/// Applies a staggered fade + slide entrance to [child].
class FinoraStaggerItem extends StatelessWidget {
  const FinoraStaggerItem({required this.index, required this.child, super.key});

  final int    index;
  final Widget child;

  @override
  Widget build(BuildContext context) => child
      .animate()
      .fadeIn(
        delay   : AppTheme.staggerStep * index,
        duration: AppTheme.medium,
        curve   : AppTheme.entryCurve,
      )
      .slideY(
        begin   : 0.06,
        end     : 0,
        delay   : AppTheme.staggerStep * index,
        duration: AppTheme.medium,
        curve   : AppTheme.entryCurve,
      );
}
