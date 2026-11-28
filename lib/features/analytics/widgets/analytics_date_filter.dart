import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../shared/widgets/glass_card.dart';
import '../services/analytics_service.dart';

class AnalyticsDateFilter extends StatelessWidget {
  const AnalyticsDateFilter({
    required this.preset,
    required this.customRange,
    required this.onChanged,
    super.key,
  });

  final AnalyticsPreset preset;
  final DateTimeRangeValue? customRange;
  final ValueChanged<(AnalyticsPreset, DateTimeRangeValue?)> onChanged;

  AnalyticsDateRange get range =>
      AnalyticsDateRange.forPreset(preset, custom: customRange);

  Future<void> _select(BuildContext context, AnalyticsPreset value) async {
    if (value != AnalyticsPreset.custom) {
      onChanged((value, customRange));
      return;
    }

    final today = DateTime.now();
    final current = customRange;
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDateRange: current == null
          ? DateTimeRange(
              start: DateTime(today.year, today.month, 1),
              end: today,
            )
          : DateTimeRange(start: current.start, end: current.end),
    );
    if (selected == null || !context.mounted) return;
    if (selected.end.isBefore(selected.start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('End date must be on or after the start date.'),
        ),
      );
      return;
    }
    onChanged((
      AnalyticsPreset.custom,
      DateTimeRangeValue(start: selected.start, end: selected.end),
    ));
  }

  @override
  Widget build(BuildContext context) => GlassCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: Row(
      children: [
        const Icon(Icons.calendar_month_rounded, color: AppColors.primaryCoral),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                analyticsPresetLabel(preset),
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                '${UserDateFormatter.format(range.start)} – ${UserDateFormatter.format(range.end)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        DropdownButtonHideUnderline(
          child: DropdownButton<AnalyticsPreset>(
            value: preset,
            icon: const Icon(Icons.expand_more_rounded),
            items: AnalyticsPreset.values
                .map(
                  (item) => DropdownMenuItem(
                    value: item,
                    child: Text(analyticsPresetLabel(item)),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) _select(context, value);
            },
          ),
        ),
      ],
    ),
  );
}

String analyticsPresetLabel(AnalyticsPreset preset) => switch (preset) {
  AnalyticsPreset.today => 'Today',
  AnalyticsPreset.yesterday => 'Yesterday',
  AnalyticsPreset.last7Days => 'Last 7 days',
  AnalyticsPreset.last30Days => 'Last 30 days',
  AnalyticsPreset.thisWeek => 'This week',
  AnalyticsPreset.lastWeek => 'Last week',
  AnalyticsPreset.thisMonth => 'This month',
  AnalyticsPreset.lastMonth => 'Last month',
  AnalyticsPreset.last3Months => 'Last 3 months',
  AnalyticsPreset.last6Months => 'Last 6 months',
  AnalyticsPreset.thisQuarter => 'This quarter',
  AnalyticsPreset.lastQuarter => 'Last quarter',
  AnalyticsPreset.thisYear => 'This year',
  AnalyticsPreset.lastYear => 'Last year',
  AnalyticsPreset.custom => 'Custom range',
};
