import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../income/providers/income_provider.dart';
import '../../expense/providers/expense_provider.dart';
import '../services/analytics_service.dart';

final analyticsServiceProvider = Provider<AnalyticsService>(
  (ref) => const AnalyticsService(),
);

final analyticsSnapshotProvider = Provider.autoDispose
    .family<AnalyticsSnapshot?, AnalyticsRequest>((ref, request) {
      final income = ref.watch(incomeProvider).asData?.value;
      final expenses = ref.watch(expenseProvider).asData?.value;
      if (income == null || expenses == null) return null;

      final transactions = [...income.transactions, ...expenses.transactions];
      return ref
          .read(analyticsServiceProvider)
          .compute(
            transactions: transactions,
            incomeCategories: income.categories,
            expenseCategories: expenses.categories,
            range: request.range,
            chartPeriod: request.chartPeriod,
          );
    });
