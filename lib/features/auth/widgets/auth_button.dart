import 'package:flutter/material.dart';

import '../../../shared/widgets/glass_button.dart';

class AuthButton extends StatelessWidget {
  const AuthButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return GlassButton(
      label: Text(label),
      onPressed: onPressed,
      isLoading: isLoading,
      height: 56,
    );
  }
}
