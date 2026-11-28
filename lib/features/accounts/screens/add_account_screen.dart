import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../models/account_model.dart';
import '../../../shared/widgets/glass_button.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/glass_input_field.dart';
import '../providers/account_provider.dart';

// ── Predefined icon palette ───────────────────────────────────────────────────

const _iconOptions = <(int, IconData, String)>[
  (0xe559, Icons.account_balance_wallet_rounded, 'Wallet'),
  (0xe84f, Icons.savings_rounded,                'Savings'),
  (0xe227, Icons.account_balance_rounded,        'Bank'),
  (0xe263, Icons.credit_card_rounded,            'Card'),
  (0xe595, Icons.phone_android_rounded,          'Phone'),
  (0xea3c, Icons.trending_up_rounded,            'Investment'),
  (0xf05c, Icons.lock_clock_rounded,             'FD'),
  (0xe5f3, Icons.wallet_rounded,                 'Cash'),
  (0xe88a, Icons.home_rounded,                   'Home'),
  (0xe2bd, Icons.shopping_bag_rounded,           'Shopping'),
  (0xe534, Icons.directions_car_rounded,         'Vehicle'),
  (0xe88e, Icons.local_hospital_rounded,         'Health'),
];

// ── Predefined colour palette ─────────────────────────────────────────────────

const _colorOptions = <(int, String)>[
  (0xFF6EADE5, 'Sky Blue'),
  (0xFF43B78B, 'Mint Green'),
  (0xFFEB7895, 'Rose Pink'),
  (0xFFA58BE8, 'Lavender'),
  (0xFFFFB347, 'Amber'),
  (0xFFFF8F87, 'Coral'),
  (0xFF7EC8F5, 'Ice Blue'),
  (0xFF7EF5B8, 'Seafoam'),
  (0xFFF5879A, 'Blush'),
  (0xFFB09AF5, 'Violet'),
  (0xFFF5D87E, 'Butter'),
  (0xFFF5A87E, 'Peach'),
];

// ── Screen ────────────────────────────────────────────────────────────────────

class AddAccountScreen extends ConsumerStatefulWidget {
  const AddAccountScreen({this.account, super.key});

  /// When non-null, the form pre-populates for editing.
  final AccountModel? account;

  @override
  ConsumerState<AddAccountScreen> createState() => _AddAccountScreenState();
}

class _AddAccountScreenState extends ConsumerState<AddAccountScreen> {
  final _formKey     = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _institutionCtrl;
  late final TextEditingController _lastFourCtrl;
  late final TextEditingController _descCtrl;

  late AccountType _accountType;
  late String      _currency;
  late int         _iconCodePoint;
  late int         _colorValue;
  bool _saving = false;

  bool get _isEditing => widget.account != null;

  @override
  void initState() {
    super.initState();
    final a = widget.account;
    _nameCtrl        = TextEditingController(text: a?.accountName ?? '');
    _institutionCtrl = TextEditingController(text: a?.institutionName ?? '');
    _lastFourCtrl    = TextEditingController(text: a?.accountNumberLastFour ?? '');
    _descCtrl        = TextEditingController(text: a?.description ?? '');
    _accountType     = a?.accountType ?? AccountType.savings;
    _currency        = a?.currency ?? CurrencyFormatter.currentCurrency.$1;
    _iconCodePoint   = a?.iconCodePoint ?? _iconOptions.first.$1;
    _colorValue      = a?.colorValue    ?? _colorOptions.first.$1;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _institutionCtrl.dispose();
    _lastFourCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (_saving || !_formKey.currentState!.validate()) return;

    final lastFour = _lastFourCtrl.text.trim().isEmpty
        ? null
        : _lastFourCtrl.text.trim();

    setState(() => _saving = true);
    try {
      final notifier = ref.read(accountProvider.notifier);
      if (_isEditing) {
        await notifier.updateAccount(
          widget.account!.id,
          accountName           : _nameCtrl.text.trim(),
          accountType           : _accountType,
          institutionName       : _institutionCtrl.text.trim(),
          accountNumberLastFour : lastFour,
          currency              : _currency,
          iconCodePoint         : _iconCodePoint,
          colorValue            : _colorValue,
          description           : _descCtrl.text.trim(),
        );
      } else {
        await notifier.createAccount(
          accountName           : _nameCtrl.text.trim(),
          accountType           : _accountType,
          currency              : _currency,
          institutionName       : _institutionCtrl.text.trim(),
          accountNumberLastFour : lastFour,
          iconCodePoint         : _iconCodePoint,
          colorValue            : _colorValue,
          description           : _descCtrl.text.trim(),
        );
      }
      if (!mounted) return;
      await _showSuccess();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showSuccess() => showDialog<void>(
    context           : context,
    barrierDismissible: false,
    builder: (ctx) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween  : Tween(begin: 0.3, end: 1.0),
              duration: const Duration(milliseconds: 450),
              curve  : Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 68, height: 68,
                decoration: BoxDecoration(
                  color: AppColors.balanceTint, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded,
                    color: AppColors.balance, size: 36),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              _isEditing ? 'Account updated!' : 'Account created!',
              style: Theme.of(ctx).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              _isEditing
                  ? 'Your account details have been updated.'
                  : 'Your new account is ready to use.',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Continue')),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme  = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit account' : 'Add account'),
        leading: IconButton(
          icon   : const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 40),
                children: [

                  // ── Banner ─────────────────────────────────────────
                  GlassCard(
                    tint   : isDark ? AppColors.darkBalanceTint : AppColors.balanceTint,
                    padding: const EdgeInsets.all(18),
                    child  : Row(
                      children: [
                        Container(
                          width: 48, height: 48,
                          decoration: BoxDecoration(
                            color      : Color(_colorValue).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            _iconOptions.firstWhere(
                              (o) => o.$1 == _iconCodePoint,
                              orElse: () => _iconOptions.first,
                            ).$2,
                            color: Color(_colorValue), size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isEditing ? 'Update account' : 'New account',
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                'All values are entered manually.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Account type ───────────────────────────────────
                  Text('Account type',
                      style: theme.textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8, runSpacing: 8,
                    children: AccountType.values.map((type) {
                      final selected = _accountType == type;
                      return FilterChip(
                        label   : Text(type.label),
                        avatar  : Icon(type.icon, size: 16),
                        selected: selected,
                        onSelected: (_) => setState(() => _accountType = type),
                        selectedColor: isDark
                            ? AppColors.darkBalanceTint
                            : AppColors.balanceTint,
                        checkmarkColor: AppColors.balance,
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 18),

                  // ── Account name ───────────────────────────────────
                  GlassInputField(
                    controller        : _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    textInputAction   : TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText : 'Account name',
                      hintText  : 'e.g. HDFC Savings, Paytm Wallet',
                      prefixIcon: Icon(Icons.label_outline_rounded),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Enter an account name.' : null,
                  ),

                  const SizedBox(height: 14),

                  // ── Institution name ───────────────────────────────
                  GlassInputField(
                    controller        : _institutionCtrl,
                    textCapitalization: TextCapitalization.words,
                    textInputAction   : TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText : 'Bank / Institution (optional)',
                      hintText  : 'e.g. HDFC Bank, PhonePe',
                      prefixIcon: Icon(Icons.account_balance_rounded),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ── Last four digits ────────────────────────────────
                  GlassInputField(
                    controller    : _lastFourCtrl,
                    keyboardType  : TextInputType.number,
                    textInputAction: TextInputAction.next,
                    maxLength     : 4,
                    decoration: const InputDecoration(
                      labelText  : 'Last 4 account digits (optional)',
                      hintText   : '1234',
                      prefixIcon : Icon(Icons.pin_rounded),
                      helperText : 'Only the last 4 digits — never store full numbers.',
                      counterText: '',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      if (!RegExp(r'^\d{4}$').hasMatch(v.trim())) {
                        return 'Must be exactly 4 digits.';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 14),

                  // ── Currency ───────────────────────────────────────
                  DropdownButtonFormField<String>(
                    initialValue: _currency,
                    decoration: const InputDecoration(
                      labelText : 'Currency',
                      prefixIcon: Icon(Icons.currency_exchange_rounded),
                    ),
                    items: [
                      for (final c in CurrencyFormatter.supportedCurrencies)
                        DropdownMenuItem(
                          value: c.$1,
                          child: Text('${c.$1} — ${c.$2} (${c.$3})'),
                        ),
                    ],
                    onChanged: _saving
                        ? null
                        : (v) {
                            if (v != null) setState(() => _currency = v);
                          },
                  ),

                  const SizedBox(height: 20),

                  // ── Icon picker ────────────────────────────────────
                  Text('Account icon',
                      style: theme.textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  _IconPicker(
                    selected: _iconCodePoint,
                    accentColor: Color(_colorValue),
                    onSelect: (cp) => setState(() => _iconCodePoint = cp),
                  ),

                  const SizedBox(height: 18),

                  // ── Colour picker ──────────────────────────────────
                  Text('Account colour',
                      style: theme.textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  _ColorPicker(
                    selected: _colorValue,
                    onSelect: (cv) => setState(() => _colorValue = cv),
                  ),

                  const SizedBox(height: 18),

                  // ── Description ────────────────────────────────────
                  GlassInputField(
                    controller        : _descCtrl,
                    minLines          : 2,
                    maxLines          : 3,
                    maxLength         : 180,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText         : 'Description (optional)',
                      prefixIcon        : Icon(Icons.notes_rounded),
                      alignLabelWithHint: true,
                    ),
                  ),

                  const SizedBox(height: 22),

                  // ── Save ───────────────────────────────────────────
                  GlassButton(
                    onPressed : _saving ? null : _save,
                    isLoading : _saving,
                    label     : Text(_isEditing ? 'Save changes' : 'Create account'),
                    leading   : const Icon(Icons.check_rounded),
                  ),

                  const SizedBox(height: 10),

                  GlassButton(
                    primary  : false,
                    onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
                    label    : const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Icon picker widget ────────────────────────────────────────────────────────

class _IconPicker extends StatelessWidget {
  const _IconPicker({
    required this.selected,
    required this.accentColor,
    required this.onSelect,
  });

  final int      selected;
  final Color    accentColor;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = context.finora;
    return Wrap(
      spacing: 8, runSpacing: 8,
      children: _iconOptions.map((o) {
        final isSelected = selected == o.$1;
        return GestureDetector(
          onTap: () => onSelect(o.$1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 48, height: 48,
            decoration: BoxDecoration(
              color       : isSelected
                  ? accentColor.withValues(alpha: 0.18)
                  : tokens.surface2,
              borderRadius: BorderRadius.circular(14),
              border      : Border.all(
                color: isSelected ? accentColor : tokens.border,
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Icon(o.$2,
                size : 22,
                color: isSelected ? accentColor : tokens.textSecondary),
          ),
        );
      }).toList(),
    );
  }
}

// ── Colour picker widget ──────────────────────────────────────────────────────

class _ColorPicker extends StatelessWidget {
  const _ColorPicker({
    required this.selected,
    required this.onSelect,
  });

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = context.finora;
    return Wrap(
      spacing: 8, runSpacing: 8,
      children: _colorOptions.map((o) {
        final isSelected = selected == o.$1;
        final color = Color(o.$1);
        return GestureDetector(
          onTap: () => onSelect(o.$1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 36, height: 36,
            decoration: BoxDecoration(
              color : color,
              shape : BoxShape.circle,
              border: Border.all(
                color: isSelected ? tokens.textPrimary : Colors.transparent,
                width: 2.5,
              ),
            ),
            child: isSelected
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                : null,
          ),
        );
      }).toList(),
    );
  }
}
