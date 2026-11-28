import 'package:flutter/material.dart';

/// Thin wrapper around [TextFormField] — no backdrop blur.
/// Animated focus border is handled by the theme's focusedBorder.
class GlassInputField extends StatelessWidget {
  const GlassInputField({
    required this.controller,
    required this.decoration,
    this.validator,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.minLines = 1,
    this.maxLines = 1,
    this.maxLength,
    this.enabled = true,
    this.autofocus = false,
    this.autocorrect = false,
    this.enableSuggestions = false,
    this.onChanged,
    super.key,
  });

  final TextEditingController      controller;
  final InputDecoration            decoration;
  final String? Function(String?)? validator;
  final bool                       obscureText;
  final TextInputType?             keyboardType;
  final TextInputAction?           textInputAction;
  final ValueChanged<String>?      onSubmitted;
  final Iterable<String>?          autofillHints;
  final TextCapitalization         textCapitalization;
  final int                        minLines;
  final int?                       maxLines;
  final int?                       maxLength;
  final bool                       enabled;
  final bool                       autofocus;
  final bool                       autocorrect;
  final bool                       enableSuggestions;
  final ValueChanged<String>?      onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller          : controller,
    decoration          : decoration,
    validator           : validator,
    obscureText         : obscureText,
    keyboardType        : keyboardType,
    textInputAction     : textInputAction,
    onFieldSubmitted    : onSubmitted,
    autofillHints       : autofillHints,
    textCapitalization  : textCapitalization,
    minLines            : minLines,
    maxLines            : maxLines,
    maxLength           : maxLength,
    enabled             : enabled,
    autofocus           : autofocus,
    autocorrect         : autocorrect,
    enableSuggestions   : enableSuggestions,
    onChanged           : onChanged,
  );
}
