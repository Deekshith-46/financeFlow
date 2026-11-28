import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../models/category_model.dart';
import '../../../shared/widgets/glass_button.dart';
import '../../../shared/widgets/glass_input_field.dart';
import 'expense_icons.dart';

class ExpenseCategoryEditor extends StatefulWidget {
  const ExpenseCategoryEditor({this.category, required this.onSave, super.key});

  final CategoryModel? category;
  final Future<void> Function(String name, int iconCodePoint, int colorValue)
  onSave;

  @override
  State<ExpenseCategoryEditor> createState() => _ExpenseCategoryEditorState();
}

class _ExpenseCategoryEditorState extends State<ExpenseCategoryEditor> {
  static final _icons = ExpenseIcons.choices;
  static const _colors = <Color>[
    AppColors.darkViolet,
    AppColors.darkIceBlue,
    AppColors.darkRosePink,
    AppColors.primaryPeach,
    AppColors.chartExpense,
    AppColors.darkMint,
    AppColors.catRental,
    AppColors.chartBalance,
    AppColors.chartIncome,
    AppColors.catBusiness,
    AppColors.catSponsorship,
    AppColors.darkPeach,
    AppColors.catFreelance,
    AppColors.catInvestment,
    AppColors.catOther,
  ];

  late final TextEditingController _nameController;
  late IconData _selectedIcon;
  late Color _selectedColor;
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final category = widget.category;
    _nameController = TextEditingController(text: category?.name ?? '');
    _selectedIcon = category == null
        ? _icons.first
        : ExpenseIcons.resolve(category.iconCodePoint);
    _selectedColor = category == null
        ? _colors.first
        : AppColors.resolveCategoryAccent(category.colorValue);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(
        _nameController.text.trim(),
        _selectedIcon.codePoint,
        _selectedColor.toARGB32(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.category != null;
    final tokens = context.finora;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        12,
        22,
        22 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                isEditing ? 'Edit category' : 'Add expense category',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 18),
              GlassInputField(
                controller: _nameController,
                maxLength: 32,
                autofocus: !isEditing,
                decoration: const InputDecoration(
                  labelText: 'Category name',
                  prefixIcon: Icon(Icons.folder_open_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter a category name.';
                  }
                  if (value.trim().length > 32) {
                    return 'Use 32 characters or fewer.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              Text(
                'Choose an icon',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final icon in _icons)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _selectedIcon = icon),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: icon == _selectedIcon
                              ? _selectedColor.withValues(
                                  alpha: isDark ? 0.22 : 0.16,
                                )
                              : tokens.surface2,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: icon == _selectedIcon
                                ? _selectedColor
                                : tokens.border,
                          ),
                        ),
                        child: Icon(
                          icon,
                          size: 20,
                          color: icon == _selectedIcon
                              ? _selectedColor
                              : tokens.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Choose a colour',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final color in _colors)
                    InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => setState(() => _selectedColor = color),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: color == _selectedColor ? 34 : 28,
                        height: color == _selectedColor ? 34 : 28,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            if (color == _selectedColor)
                              BoxShadow(
                                color: color.withValues(alpha: 0.75),
                                blurRadius: 10,
                              ),
                          ],
                        ),
                        child: color == _selectedColor
                            ? const Icon(Icons.check_rounded, size: 16)
                            : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: GlassButton(
                      primary: false,
                      label: const Text('Cancel'),
                      onPressed: _saving ? null : () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassButton(
                      onPressed: _saving ? null : _save,
                      isLoading: _saving,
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
                      leading: const Icon(Icons.check_rounded),
                      label: Text(
                        isEditing ? 'Save changes' : 'Create category',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
