import 'package:flutter/material.dart';

import '../../core/theme/theme_extensions.dart';
import 'glass_sheet.dart';

/// Descriptor for a selectable option inside [FilterSelectorSheet].
class FilterOption<T> {
  const FilterOption({
    required this.value,
    required this.label,
    required this.icon,
    this.subtitle,
    this.accent,
  });

  final T value;
  final String label;
  final IconData icon;
  final String? subtitle;
  final Color? accent;
}

/// Sleek Liquid Glass filter trigger card replacing Material dropdown fields.
class FilterSelectorField<T> extends StatelessWidget {
  const FilterSelectorField({
    required this.label,
    required this.selectedLabel,
    required this.selectedIcon,
    required this.accent,
    required this.onTap,
    this.isActive = false,
    this.compact = false,
    super.key,
  });

  final String label;
  final String selectedLabel;
  final IconData selectedIcon;
  final Color accent;
  final bool isActive;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isActive
        ? Color.lerp(tokens.surface, accent, isDark ? 0.12 : 0.08)!
        : tokens.surface;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(compact ? 13 : 15),
        splashColor: accent.withValues(alpha: 0.10),
        highlightColor: accent.withValues(alpha: 0.05),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 12,
            vertical: compact ? 7 : 10,
          ),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(compact ? 13 : 15),
            border: Border.all(
              color: isActive
                  ? accent.withValues(alpha: isDark ? 0.45 : 0.35)
                  : tokens.border,
              width: isActive ? 1.2 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
            children: [
              Container(
                width: compact ? 26 : 32,
                height: compact ? 26 : 32,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.13),
                  borderRadius: BorderRadius.circular(compact ? 8 : 10),
                ),
                child: Icon(
                  selectedIcon,
                  color: accent,
                  size: compact ? 15 : 17,
                ),
              ),
              SizedBox(width: compact ? 8 : 10),
              if (compact)
                Flexible(
                  child: Text(
                    selectedLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: tokens.textPrimary,
                    ),
                  ),
                )
              else
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: isActive ? accent : tokens.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        selectedLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(width: 6),
              Container(
                width: compact ? 22 : 26,
                height: compact ? 22 : 26,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.12 : 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: accent,
                  size: compact ? 16 : 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal Liquid Glass selector sheet supporting both 2-column bento cards
/// and rich single-column option tiles with optional live search.
class FilterSelectorSheet<T> extends StatefulWidget {
  const FilterSelectorSheet._({
    required this.title,
    required this.subtitle,
    required this.headerIcon,
    required this.themeAccent,
    required this.options,
    required this.selectedValue,
    required this.bentoGrid,
  });

  final String title;
  final String subtitle;
  final IconData headerIcon;
  final Color themeAccent;
  final List<FilterOption<T>> options;
  final T selectedValue;
  final bool bentoGrid;

  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData headerIcon,
    required Color themeAccent,
    required List<FilterOption<T>> options,
    required T selectedValue,
    bool bentoGrid = false,
  }) => showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => FilterSelectorSheet._(
      title: title,
      subtitle: subtitle,
      headerIcon: headerIcon,
      themeAccent: themeAccent,
      options: options,
      selectedValue: selectedValue,
      bentoGrid: bentoGrid,
    ),
  );

  @override
  State<FilterSelectorSheet<T>> createState() => _FilterSelectorSheetState<T>();
}

class _FilterSelectorSheetState<T> extends State<FilterSelectorSheet<T>> {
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
        ? widget.options
        : widget.options
            .where((o) =>
                o.label.toLowerCase().contains(query) ||
                (o.subtitle?.toLowerCase().contains(query) ?? false))
            .toList(growable: false);
    final showSearch = widget.options.length > 7;
    final maxHeight = MediaQuery.sizeOf(context).height *
        (widget.options.length <= 5 ? 0.46 : 0.68);

    return GlassSheet(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 0),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
                      widget.headerIcon,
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
                          widget.subtitle,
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
                    hintText: 'Filter options...',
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

            // ── Options ───────────────────────────────────────────
            Flexible(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(28),
                      child: Center(
                        child: Text(
                          'No matching options.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      child: widget.bentoGrid
                          ? LayoutBuilder(
                              builder: (ctx, constraints) {
                                const gap = 10.0;
                                final cols =
                                    constraints.maxWidth >= 460 ? 3 : 2;
                                final tileW =
                                    (constraints.maxWidth - gap * (cols - 1)) /
                                        cols;
                                return Wrap(
                                  spacing: gap,
                                  runSpacing: gap,
                                  children: [
                                    for (final opt in filtered)
                                      _BentoOptionCard<T>(
                                        width: tileW,
                                        option: opt,
                                        fallbackAccent: widget.themeAccent,
                                        isSelected:
                                            opt.value == widget.selectedValue,
                                        onTap: () => Navigator.of(context)
                                            .pop(opt.value),
                                      ),
                                  ],
                                );
                              },
                            )
                          : Column(
                              children: [
                                for (var i = 0; i < filtered.length; i++) ...[
                                  _ListOptionCard<T>(
                                    option: filtered[i],
                                    fallbackAccent: widget.themeAccent,
                                    isSelected: filtered[i].value ==
                                        widget.selectedValue,
                                    onTap: () => Navigator.of(context)
                                        .pop(filtered[i].value),
                                  ),
                                  if (i < filtered.length - 1)
                                    const SizedBox(height: 9),
                                ],
                              ],
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BentoOptionCard<T> extends StatelessWidget {
  const _BentoOptionCard({
    required this.width,
    required this.option,
    required this.fallbackAccent,
    required this.isSelected,
    required this.onTap,
  });

  final double width;
  final FilterOption<T> option;
  final Color fallbackAccent;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final accent = option.accent ?? fallbackAccent;
    final cardBg = Color.lerp(
      tokens.surface,
      accent,
      isSelected ? (isDark ? 0.22 : 0.16) : (isDark ? 0.09 : 0.07),
    )!;

    return SizedBox(
      width: width,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          splashColor: accent.withValues(alpha: 0.12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? accent.withValues(alpha: isDark ? 0.78 : 0.65)
                    : tokens.border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.22 : 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(option.icon, color: accent, size: 17),
                    ),
                    const Spacer(),
                    Icon(
                      isSelected
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color: isSelected
                          ? accent
                          : tokens.textMuted.withValues(alpha: 0.45),
                      size: 18,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                  ),
                ),
                if (option.subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    option.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isSelected ? accent : tokens.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ListOptionCard<T> extends StatelessWidget {
  const _ListOptionCard({
    required this.option,
    required this.fallbackAccent,
    required this.isSelected,
    required this.onTap,
  });

  final FilterOption<T> option;
  final Color fallbackAccent;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.finora;
    final isDark = theme.brightness == Brightness.dark;
    final accent = option.accent ?? fallbackAccent;
    final cardBg = Color.lerp(
      tokens.surface,
      accent,
      isSelected ? (isDark ? 0.20 : 0.14) : (isDark ? 0.07 : 0.05),
    )!;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        splashColor: accent.withValues(alpha: 0.12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? accent.withValues(alpha: isDark ? 0.78 : 0.65)
                  : tokens.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.22 : 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(option.icon, color: accent, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: tokens.textPrimary,
                      ),
                    ),
                    if (option.subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        option.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                isSelected
                    ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
                color: isSelected
                    ? accent
                    : tokens.textMuted.withValues(alpha: 0.45),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
