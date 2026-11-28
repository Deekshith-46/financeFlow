import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../models/account_model.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/account_selector_sheet.dart';
import '../../../shared/widgets/category_selector_sheet.dart';
import '../../../shared/widgets/glass_button.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/glass_input_field.dart';
import '../../accounts/providers/account_provider.dart';
import '../providers/expense_provider.dart';
import '../widgets/expense_icons.dart';

class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({this.categoryId, this.transaction, super.key});

  final String?           categoryId;
  final TransactionModel? transaction;

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _notesCtrl;

  String?       _categoryId;
  late DateTime _date;
  AccountModel? _account;
  bool          _accountTouched = false;
  bool          _saving = false;
  bool          _accountResolved = false;

  @override
  void initState() {
    super.initState();
    final tx = widget.transaction;
    _nameCtrl   = TextEditingController(text: tx?.name   ?? '');
    _amountCtrl = TextEditingController(
        text: tx == null ? '' : tx.amount.toStringAsFixed(2));
    _descCtrl   = TextEditingController(text: tx?.description ?? '');
    _notesCtrl  = TextEditingController(text: tx?.notes        ?? '');
    _categoryId = tx?.categoryId ?? widget.categoryId;
    _date       = tx?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _nameCtrl.dispose(); _amountCtrl.dispose();
    _descCtrl.dispose(); _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context   : context,
      initialDate: _date,
      firstDate : DateTime(2000),
      lastDate  : DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickAccount() async {
    setState(() => _accountTouched = true);
    final picked = await AccountSelectorSheet.show(
      context,
      label  : 'Paid from account',
      current: _account,
    );
    if (picked != null) setState(() => _account = picked);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _accountTouched = true);
    if (_saving || !_formKey.currentState!.validate()) return;
    final editingLegacyOrArchivedSnapshot = widget.transaction != null;
    if (_account == null && !editingLegacyOrArchivedSnapshot) return;

    final amount = CurrencyFormatter.parseMinorUnits(_amountCtrl.text);
    if (amount == null || amount <= 0) return;

    setState(() => _saving = true);
    try {
      await ref.read(expenseProvider.notifier).saveTransaction(
        transactionId      : widget.transaction?.id,
        categoryId         : _categoryId!,
        name               : _nameCtrl.text,
        amountMinorUnits   : amount,
        date               : _date,
        description        : _descCtrl.text,
        notes              : _notesCtrl.text,
        accountId          : _account?.id,
        accountClientId    : _account?.stableClientId,
        accountServerId    : _account?.serverId,
        accountSnapshotName: _account?.accountName,
        currency           : _account?.currency,
      );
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
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final accent = isDark ? AppColors.darkRosePink : AppColors.expense;
      return Dialog(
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
                    color: isDark ? AppColors.darkExpenseTint : AppColors.expenseTint,
                    shape: BoxShape.circle,
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Icon(Icons.check_rounded, color: accent, size: 36),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                widget.transaction == null ? 'Expense saved!' : 'Expense updated!',
                style: Theme.of(ctx).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Your totals have been updated.',
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark
                        ? AppColors.darkExpenseTint
                        : AppColors.expenseTint,
                    foregroundColor: accent,
                    side: BorderSide(color: accent.withValues(alpha: 0.40)),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child    : const Text('Continue')),
            ],
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final theme      = Theme.of(context);
    final isDark     = theme.brightness == Brightness.dark;
    final categories = ref.watch(expenseProvider).asData?.value.categories
        ?? const <CategoryModel>[];
    final accountState = ref.watch(accountProvider).asData?.value;

    if (_categoryId == null && categories.isNotEmpty) {
      _categoryId = categories.first.id;
    }

    // Restore account from existing transaction once accounts load;
    // never fall back to an arbitrary account.
    if (!_accountResolved &&
        widget.transaction?.accountId != null &&
        accountState != null) {
      _accountResolved = true;
      AccountModel? match;
      for (final a in accountState.accounts) {
        if (a.id == widget.transaction!.accountId ||
            (widget.transaction!.accountClientId != null &&
                a.stableClientId == widget.transaction!.accountClientId)) {
          match = a;
          break;
        }
      }
      if (match != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _account == null) setState(() => _account = match);
        });
      }
    }

    final editing      = widget.transaction != null;
    final accountError = _accountTouched && _account == null && !editing;
    final selectedBalance = _account == null
        ? null
        : ref
            .read(accountRepositoryProvider)
            .balanceSummary(_account!)
            .currentBalanceMinorUnits;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title  : Text(editing ? 'Edit expense' : 'Add expense'),
        leading: IconButton(
          icon   : const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
                children: [

                  // ── Banner ──────────────────────────────────────────
                  GlassCard(
                    tint   : isDark ? AppColors.darkExpenseTint : AppColors.expenseTint,
                    padding: const EdgeInsets.all(18),
                    child  : Row(
                      children: [
                        Container(
                          width: 48, height: 48,
                          decoration: BoxDecoration(
                            color       : AppColors.expense.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(Icons.north_east_rounded,
                              color: isDark
                                  ? AppColors.darkRosePink
                                  : AppColors.expense,
                              size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(editing ? 'Update expense' : 'Record expense',
                                  style: theme.textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text('Track every rupee that leaves your account.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Account selector (MANDATORY) ───────────────────
                  AccountSelectorField(
                    account            : _account,
                    label              : 'Paid from account',
                    hasError           : accountError,
                    enabled            : !_saving,
                    balanceMinorUnits  : selectedBalance,
                    snapshotName       : widget.transaction?.accountSnapshotName,
                    isLegacyUnassigned : editing && widget.transaction?.hasAccount == false,
                    onTap              : _pickAccount,
                  ),

                  const SizedBox(height: 14),

                  // ── Category ────────────────────────────────────────
                  CategorySelectorField(
                    label: 'Expense category',
                    sheetTitle: 'Choose expense category',
                    selectedCategory: categories
                        .where((c) => c.id == _categoryId)
                        .firstOrNull,
                    categories: categories,
                    enabled: !_saving,
                    themeAccent:
                        isDark ? AppColors.darkRosePink : AppColors.expense,
                    resolveIcon: ExpenseIcons.resolve,
                    onSelected: (c) => setState(() => _categoryId = c.id),
                    validator: (v) => v == null ? 'Choose a category.' : null,
                  ),

                  const SizedBox(height: 14),

                  // ── Name ────────────────────────────────────────────
                  GlassInputField(
                    controller        : _nameCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction   : TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText : 'Expense name',
                      hintText  : 'e.g. Dinner at restaurant',
                      prefixIcon: Icon(Icons.edit_note_rounded),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Enter a name.' : null,
                  ),

                  const SizedBox(height: 14),

                  // ── Amount ───────────────────────────────────────────
                  GlassInputField(
                    controller    : _amountCtrl,
                    keyboardType  : const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText : 'Amount',
                      hintText  : '0.00',
                      prefixText: '${CurrencyFormatter.currentCurrency.$3} ',
                      prefixIcon: const Icon(Icons.payments_rounded),
                    ),
                    validator: (v) {
                      final p = CurrencyFormatter.parseMinorUnits(v ?? '');
                      if (p == null) return 'Enter a valid amount.';
                      if (p <= 0)   return 'Amount must be greater than zero.';
                      return null;
                    },
                  ),

                  const SizedBox(height: 14),

                  // ── Date picker ──────────────────────────────────────
                  InkWell(
                    onTap        : _saving ? null : _pickDate,
                    borderRadius : BorderRadius.circular(AppTheme.radiusControl),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText : 'Date',
                        prefixIcon: Icon(Icons.calendar_month_rounded),
                      ),
                      child: Text(
                        MaterialLocalizations.of(context).formatMediumDate(_date),
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ── Description ──────────────────────────────────────
                  GlassInputField(
                    controller        : _descCtrl,
                    minLines          : 2,
                    maxLines          : 3,
                    maxLength         : 180,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText         : 'Description (optional)',
                      hintText          : 'Add a note',
                      prefixIcon        : Icon(Icons.notes_rounded),
                      alignLabelWithHint: true,
                    ),
                  ),

                  const SizedBox(height: 4),

                  // ── Notes ────────────────────────────────────────────
                  GlassInputField(
                    controller        : _notesCtrl,
                    minLines          : 2,
                    maxLines          : 3,
                    maxLength         : 300,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText         : 'Private notes (optional)',
                      prefixIcon        : Icon(Icons.bookmark_border_rounded),
                      alignLabelWithHint: true,
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Save + Cancel ────────────────────────────────────
                  Row(children: [
                    Expanded(
                      child: GlassButton(
                        primary  : false,
                        onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
                        label    : const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GlassButton(
                        onPressed : _saving || categories.isEmpty ? null : _save,
                        isLoading : _saving,
                        gradientColors: isDark
                            ? const [Color(0xFF3E1626), AppColors.darkExpenseTint]
                            : const [AppColors.expenseTint, Color(0xFFFADAE7)],
                        foregroundColor: isDark
                            ? AppColors.darkRosePink
                            : AppColors.expense,
                        borderColor: AppColors.expense.withValues(
                          alpha: isDark ? 0.45 : 0.35,
                        ),
                        shadowColor: AppColors.expense,
                        label     : Text(editing ? 'Save changes' : 'Save expense'),
                        leading   : const Icon(Icons.check_rounded),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
