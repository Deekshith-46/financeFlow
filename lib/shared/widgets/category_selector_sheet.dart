import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_extensions.dart';
import '../../models/category_model.dart';
import 'glass_sheet.dart';

typedef CategoryIconResolver = IconData Function(int codePoint);

/// Styled form field that opens [CategorySelectorSheet] — replacing the default
/// system dropdown menu with a Liquid Glass category bento selector.
class CategorySelectorField extends StatelessWidget {
  const CategorySelectorField({
    required this.label,
    required this.sheetTitle,
    required this.selectedCategory,
    required this.categories,
    required this.resolveIcon,
    required this.themeAccent,
    required this.onSelected,
    this.enabled = true,
    this.validator,
    super.key,
  });

  final String label;
  final String sheetTitle;
  final CategoryModel? selectedCategory;
  final List<CategoryModel> categories;
  final CategoryIconResolver resolveIcon;
  final Color themeAccent;
  final ValueChanged<CategoryModel> onSelected;
  final bool enabled;
  final FormFieldValidator<String>? validator;

  Future<void> _openSheet(
    BuildContext context,
    FormFieldState<String> field,
  ) async {
    final picked = await CategorySelectorSheet.show(
      context,
      title: sheetTitle,
      categories: categories,
      selectedId: selectedCategory?.id,
      resolveIcon: resolveIcon,
      themeAccent: themeAccent,
    );
    if (picked != null) {
      field.didChange(picked.id);
      onSelected(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final selected = selectedCategory;
    final accent = selected == null
        ? themeAccent
        : AppColors.resolveCategoryAccent(selected.colorValue);

    return FormField<String>(
      key: ValueKey(selected?.id),
      initialValue: selected?.id,
      validator: validator,
      builder: (field) {
        final hasError = field.hasError;
        final surfaceTint = selected == null
            ? tokens.surface
            : Color.lerp(tokens.surface, accent, isDark ? 0.08 : 0.06)!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: enabled && categories.isNotEmpty
                  ? () => _openSheet(context, field)
                  : null,
              borderRadius: BorderRadius.circular(16),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: surfaceTint,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: hasError
                        ? AppColors.error
                        : selected != null
                            ? accent.withValues(alpha: isDark ? 0.38 : 0.30)
                            : tokens.border,
                    width: hasError ? 1.8 : 1.1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.18 : 0.13),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: accent.withValues(alpha: isDark ? 0.28 : 0.20),
                        ),
                      ),
                      child: Icon(
                        selected == null
                            ? Icons.category_rounded
                            : resolveIcon(selected.iconCodePoint),
                        color: accent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: hasError
                                  ? AppColors.error
                                  : tokens.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            selected?.name ??
                                (categories.isEmpty
                                    ? 'No categories available'
                                    : 'Choose category'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: selected == null
                                  ? tokens.textMuted
                                  : tokens.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.14 : 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: accent,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (hasError && field.errorText != null) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Text(
                  field.errorText!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Modal bottom sheet displaying categories as soft accented bento cards
/// with instant search when many categories are present.
class CategorySelectorSheet extends StatefulWidget {
  const CategorySelectorSheet._({
    required this.title,
    required this.categories,
    required this.selectedId,
    required this.resolveIcon,
    required this.themeAccent,
  });

  final String title;
  final List<CategoryModel> categories;
  final String? selectedId;
  final CategoryIconResolver resolveIcon;
  final Color themeAccent;

  static Future<CategoryModel?> show(
    BuildContext context, {
    required String title,
    required List<CategoryModel> categories,
    required CategoryIconResolver resolveIcon,
    required Color themeAccent,
    String? selectedId,
  }) => showModalBottomSheet<CategoryModel>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => CategorySelectorSheet._(
      title: title,
      categories: categories,
      selectedId: selectedId,
      resolveIcon: resolveIcon,
      themeAccent: themeAccent,
    ),
  );

  @override
  State<CategorySelectorSheet> createState() => _CategorySelectorSheetState();
}

class _CategorySelectorSheetState extends State<CategorySelectorSheet> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.categories
        : widget.categories
            .where((c) => c.name.toLowerCase().contains(query))
            .toList(growable: false);
    final showSearch = widget.categories.length > 6;

    return GlassSheet(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 0),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 14, 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: widget.themeAccent.withValues(
                        alpha: isDark ? 0.18 : 0.14,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.grid_view_rounded,
                      color: widget.themeAccent,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${widget.categories.length} categories available',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            if (showSearch)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Filter categories...',
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          ),
                  ),
                ),
              ),

            Divider(height: 1, color: tokens.divider),

            // ── Category bento grid ───────────────────────────────
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No matching categories.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
                      child: LayoutBuilder(
                        builder: (ctx, constraints) {
                          const gap = 10.0;
                          final cols = constraints.maxWidth >= 460 ? 3 : 2;
                          final tileW =
                              (constraints.maxWidth - gap * (cols - 1)) / cols;
                          return Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: [
                              for (final cat in filtered)
                                _CategoryOptionTile(
                                  width: tileW,
                                  category: cat,
                                  icon: widget.resolveIcon(cat.iconCodePoint),
                                  isSelected: cat.id == widget.selectedId,
                                  onTap: () => Navigator.of(context).pop(cat),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryOptionTile extends StatelessWidget {
  const _CategoryOptionTile({
    required this.width,
    required this.category,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final double width;
  final CategoryModel category;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppColors.resolveCategoryAccent(category.colorValue);
    final cardBg = Color.lerp(
      tokens.surface,
      accent,
      isSelected ? (isDark ? 0.22 : 0.16) : (isDark ? 0.10 : 0.08),
    )!;

    return SizedBox(
      width: width,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          splashColor: accent.withValues(alpha: 0.12),
          highlightColor: accent.withValues(alpha: 0.06),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 13),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isSelected
                    ? accent.withValues(alpha: isDark ? 0.78 : 0.65)
                    : tokens.border,
                width: isSelected ? 1.5 : 1,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: isDark ? 0.16 : 0.14),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.22 : 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: accent, size: 19),
                    ),
                    const Spacer(),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 150),
                      child: isSelected
                          ? Icon(
                              Icons.check_circle_rounded,
                              key: const ValueKey('checked'),
                              color: accent,
                              size: 20,
                            )
                          : Icon(
                              Icons.circle_outlined,
                              key: const ValueKey('unchecked'),
                              color: tokens.textMuted.withValues(alpha: 0.45),
                              size: 18,
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                Text(
                  category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isSelected ? 'Selected' : 'Tap to choose',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isSelected ? accent : tokens.textMuted,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
