import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../models/category_model.dart';
import '../../../shared/widgets/glass_button.dart';
import '../../../shared/widgets/glass_input_field.dart';
import 'income_icons.dart';

class IncomeCategoryEditor extends StatefulWidget {
  const IncomeCategoryEditor({this.category, required this.onSave, super.key});

  final CategoryModel? category;
  final Future<void> Function(String name, int iconCodePoint, int colorValue)
  onSave;

  @override
  State<IncomeCategoryEditor> createState() => _IncomeCategoryEditorState();
}

class _IncomeCategoryEditorState extends State<IncomeCategoryEditor> {
  static const _icons = IncomeIcons.choices;
  static const _colors = AppColors.categoryPalette;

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
        : IncomeIcons.resolve(category.iconCodePoint);
    _selectedColor = category == null
        ? _colors.first
        : Color(category.colorValue);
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
              const SizedBox(height: 22),
              Text(
                isEditing ? 'Edit category' : 'Add income category',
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
              const SizedBox(height: 10),
              Text(
                'Choose an icon',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 9,
                runSpacing: 9,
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
              Row(
                children: [
                  for (final color in _colors)
                    Expanded(
                      child: Center(
                        child: InkWell(
                          onTap: () => setState(() => _selectedColor = color),
                          borderRadius: BorderRadius.circular(20),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: color == _selectedColor ? 34 : 29,
                            height: color == _selectedColor ? 34 : 29,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.white,
                                width: 3,
                              ),
                              boxShadow: [
                                if (color == _selectedColor)
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.75),
                                    blurRadius: 9,
                                  ),
                              ],
                            ),
                            child: color == _selectedColor
                                ? const Icon(Icons.check_rounded, size: 17)
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 22),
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
