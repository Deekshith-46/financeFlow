import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../shared/widgets/finora_backdrop.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../expense/providers/expense_provider.dart';
import '../../income/providers/income_provider.dart';
import '../providers/analytics_provider.dart';
import '../services/analytics_service.dart';
import '../services/financial_report_service.dart';
import '../widgets/analytics_date_filter.dart';

class FinancialReportScreen extends ConsumerStatefulWidget {
  const FinancialReportScreen({super.key});

  @override
  ConsumerState<FinancialReportScreen> createState() =>
      _FinancialReportScreenState();
}

class _FinancialReportScreenState extends ConsumerState<FinancialReportScreen> {
  AnalyticsPreset _preset = AnalyticsPreset.thisMonth;
  DateTimeRangeValue? _customRange;
  bool _busy = false;

  AnalyticsDateRange get _range =>
      AnalyticsDateRange.forPreset(_preset, custom: _customRange);

  @override
  Widget build(BuildContext context) {
    final incomeAsync = ref.watch(incomeProvider);
    final expenseAsync = ref.watch(expenseProvider);
    final income = incomeAsync.asData?.value;
    final expenses = expenseAsync.asData?.value;
    if (income == null || expenses == null) {
      if (incomeAsync.hasError || expenseAsync.hasError) {
        return Scaffold(
          body: Center(
            child: Text('${incomeAsync.error ?? expenseAsync.error}'),
          ),
        );
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final transactions = <TransactionModel>[
      ...income.transactions,
      ...expenses.transactions,
    ];
    final categories = <String, CategoryModel>{
      for (final item in [...income.categories, ...expenses.categories])
        item.id: item,
    };
    final snapshot = ref.watch(
      analyticsSnapshotProvider(AnalyticsRequest(range: _range)),
    );
    if (snapshot == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final reportService = const FinancialReportService();

    return Scaffold(
      appBar: AppBar(title: const Text('Reports & exports')),
      body: FinoraBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Financial reports',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(
              'Generate a shareable report from your saved FINORA transactions.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            AnalyticsDateFilter(
              preset: _preset,
              customRange: _customRange,
              onChanged: (selection) => setState(() {
                _preset = selection.$1;
                _customRange = selection.$2;
              }),
            ),
            const SizedBox(height: 10),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_range.start.toLocal().toString().split(' ').first} through ${_range.end.toLocal().toString().split(' ').first} · ${snapshot.transactions.length} transactions',
                  ),
                  const SizedBox(height: 14),
                  _summaryLine(context, 'Income', snapshot.totals.income),
                  _summaryLine(context, 'Expenses', snapshot.totals.expenses),
                  _summaryLine(
                    context,
                    'Net savings',
                    snapshot.totals.netSavings,
                  ),
                  _summaryLine(
                    context,
                    'Savings rate',
                    null,
                    value: snapshot.totals.savingsRate == null
                        ? 'N/A (no income)'
                        : '${snapshot.totals.savingsRate!.toStringAsFixed(1)}%',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'PDF report',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Includes FINORA branding, range, summary, category breakdowns, transaction history and page numbering.',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _run(context, () async {
                                final bytes = await reportService.buildPdf(
                                  snapshot: snapshot,
                                  categories: categories,
                                  reportTitle:
                                      '${_reportTitle(_preset).replaceAll(' · ', ' - ')} Financial Report',
                                );
                                await reportService.previewPdf(bytes);
                              }),
                        icon: const Icon(Icons.preview_outlined),
                        label: const Text('Preview / print'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _busy
                            ? null
                            : () => _run(context, () async {
                                final bytes = await reportService.buildPdf(
                                  snapshot: snapshot,
                                  categories: categories,
                                  reportTitle:
                                      '${_reportTitle(_preset).replaceAll(' · ', ' - ')} Financial Report',
                                );
                                final file = await reportService.savePdf(
                                  bytes,
                                  filename: 'finora_${_preset.name}_report.pdf',
                                );
                                _showSaved(file);
                              }),
                        icon: const Icon(Icons.save_alt_rounded),
                        label: const Text('Save PDF'),
                      ),
                      TextButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _run(context, () async {
                                final bytes = await reportService.buildPdf(
                                  snapshot: snapshot,
                                  categories: categories,
                                  reportTitle:
                                      '${_reportTitle(_preset).replaceAll(' · ', ' - ')} Financial Report',
                                );
                                final file = await reportService.savePdf(
                                  bytes,
                                  filename: 'finora_${_preset.name}_report.pdf',
                                );
                                await reportService.sharePdf(file);
                              }),
                        icon: const Icon(Icons.share_rounded),
                        label: const Text('Share PDF'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'CSV transactions',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Export the selected date range with CSV-safe escaping and consistent INR amounts.',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _busy
                            ? null
                            : () => _run(context, () async {
                                final csv = reportService.buildCsv(
                                  transactions: transactions,
                                  categories: categories,
                                  range: _range,
                                );
                                final file = await reportService.saveCsv(
                                  csv,
                                  filename: 'finora_${_preset.name}.csv',
                                );
                                _showSaved(file);
                              }),
                        icon: const Icon(Icons.save_alt_rounded),
                        label: const Text('Save selected CSV'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _run(context, () async {
                                final csv = reportService.buildCsv(
                                  transactions: transactions,
                                  categories: categories,
                                );
                                final file = await reportService.saveCsv(
                                  csv,
                                  filename: 'finora_all_transactions.csv',
                                );
                                await reportService.shareCsv(file);
                              }),
                        icon: const Icon(Icons.share_rounded),
                        label: const Text('Share all history'),
                      ),
                      for (final type in ['all', 'income', 'expense'])
                        OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _run(context, () async {
                                  final csv = reportService.buildCsv(
                                    transactions: transactions,
                                    categories: categories,
                                    range: _range,
                                    type: type,
                                  );
                                  final file = await reportService.saveCsv(
                                    csv,
                                    filename:
                                        'finora_${type}_${_preset.name}.csv',
                                  );
                                  await reportService.shareCsv(file);
                                }),
                          icon: const Icon(Icons.table_view_rounded),
                          label: Text(
                            'Share ${type == 'all' ? 'all' : type} CSV',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const GlassCard(
              child: Text(
                'Opening and closing balances are marked unavailable in reports because this account has no opening-balance record. No balance is inferred or fabricated.',
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _run(BuildContext context, Future<void> Function() task) async {
    setState(() => _busy = true);
    try {
      await task();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not generate report: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showSaved(File file) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Saved report: ${file.path}')));
  }

  Widget _summaryLine(
    BuildContext context,
    String label,
    int? minorUnits, {
    String? value,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          value ?? CurrencyFormatter.format(minorUnits! / 100),
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );

  String _reportTitle(AnalyticsPreset preset) => switch (preset) {
    AnalyticsPreset.today => 'Daily report · Today',
    AnalyticsPreset.yesterday => 'Daily report · Yesterday',
    AnalyticsPreset.last7Days => 'Weekly report · Last 7 days',
    AnalyticsPreset.last30Days => 'Last 30 days',
    AnalyticsPreset.thisWeek => 'Weekly report · This week',
    AnalyticsPreset.lastWeek => 'Weekly report · Last week',
    AnalyticsPreset.thisMonth => 'Monthly report · This month',
    AnalyticsPreset.lastMonth => 'Monthly report · Last month',
    AnalyticsPreset.last3Months => 'Last 3 months',
    AnalyticsPreset.last6Months => 'Last 6 months',
    AnalyticsPreset.thisQuarter => 'Quarterly report · This quarter',
    AnalyticsPreset.lastQuarter => 'Quarterly report · Last quarter',
    AnalyticsPreset.thisYear => 'Yearly report · This year',
    AnalyticsPreset.lastYear => 'Yearly report · Last year',
    AnalyticsPreset.custom => 'Custom date report',
  };
}
