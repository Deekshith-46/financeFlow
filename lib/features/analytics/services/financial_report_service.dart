import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/user_date_formatter.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import 'analytics_service.dart';

class FinancialReportService {
  const FinancialReportService();

  String buildCsv({
    required Iterable<TransactionModel> transactions,
    required Map<String, CategoryModel> categories,
    AnalyticsDateRange? range,
    String type = 'all',
  }) {
    final rows = <List<String>>[
      [
        'Transaction ID',
        'Date',
        'Transaction Type',
        'Category',
        'Transaction Name',
        'Amount',
        'Currency',
        'Description',
        'Notes',
      ],
    ];
    final filtered = transactions.where((transaction) {
      if (range != null && !range.contains(transaction.date)) return false;
      if (type != 'all' && transaction.type != type) return false;
      return true;
    }).toList()..sort((a, b) => a.date.compareTo(b.date));
    for (final transaction in filtered) {
      rows.add([
        transaction.id,
        '${transaction.date.year.toString().padLeft(4, '0')}-${transaction.date.month.toString().padLeft(2, '0')}-${transaction.date.day.toString().padLeft(2, '0')}',
        transaction.type,
        categories[transaction.categoryId]?.name ?? 'Uncategorised',
        transaction.name,
        CurrencyFormatter.format(transaction.amountMinorUnits / 100),
        CurrencyFormatter.currencyCode,
        transaction.description,
        transaction.notes,
      ]);
    }
    return rows.map((row) => row.map(_escapeCsv).join(',')).join('\r\n');
  }

  Future<File> saveCsv(
    String csv, {
    String filename = 'finora_transactions.csv',
  }) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/$filename');
    await file.writeAsString(csv, flush: true);
    return file;
  }

  Future<void> shareCsv(File file) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Finora transaction report'),
    );
  }

  Future<Uint8List> buildPdf({
    required AnalyticsSnapshot snapshot,
    required Map<String, CategoryModel> categories,
    required String reportTitle,
  }) async {
    final document = pw.Document();
    final generatedAt =
        '${UserDateFormatter.format(DateTime.now())} ${DateFormat('HH:mm').format(DateTime.now())}';
    String dateFormat(DateTime date) => UserDateFormatter.format(date);
    String money(int minor) =>
        '${CurrencyFormatter.currencyCode} ${NumberFormat(CurrencyFormatter.numberLocale == 'en_IN' ? '#,##,##0.00' : '#,##0.00', CurrencyFormatter.numberLocale).format(minor / 100)}';
    final incomeRows = snapshot.incomeCategories
        .where((item) => item.total > 0)
        .toList();
    final expenseRows = snapshot.expenseCategories
        .where((item) => item.total > 0)
        .toList();
    final transactionRows = snapshot.transactions;

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(34),
        header: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 12),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.deepPurple100),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'FINORA',
                style: pw.TextStyle(
                  fontSize: 17,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.deepPurple700,
                ),
              ),
              pw.Text(
                'Personal finance report',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          ),
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 12),
          child: pw.Text(
            '${CurrencyFormatter.currencyCode} - Generated $generatedAt - Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ),
        build: (context) => [
          pw.SizedBox(height: 18),
          pw.Text(
            reportTitle,
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 5),
          pw.Text(
            '${dateFormat(snapshot.range.start)} - ${dateFormat(snapshot.range.end)}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 18),
          _section('Financial summary'),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: .5),
            children: [
              _tableRow([
                'Total income',
                money(snapshot.totals.income),
                'Total expenses',
                money(snapshot.totals.expenses),
              ], header: true),
              _tableRow([
                'Net savings',
                money(snapshot.totals.netSavings),
                'Savings rate',
                snapshot.totals.savingsRate == null
                    ? 'N/A (no income)'
                    : '${snapshot.totals.savingsRate!.toStringAsFixed(1)}%',
              ]),
            ],
          ),
          pw.SizedBox(height: 16),
          _section('Income breakdown'),
          _categoryTable(incomeRows, money),
          pw.SizedBox(height: 16),
          _section('Expense breakdown'),
          _categoryTable(expenseRows, money),
          pw.SizedBox(height: 16),
          _section('Cashflow trend summary'),
          pw.TableHelper.fromTextArray(
            headers: const ['Period', 'Income', 'Expenses', 'Net savings'],
            data: snapshot.buckets
                .map(
                  (bucket) => [
                    bucket.label,
                    money(bucket.income),
                    money(bucket.expenses),
                    money(bucket.net),
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              fontSize: 8,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.blueGrey700,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellPadding: const pw.EdgeInsets.all(5),
            border: pw.TableBorder.all(color: PdfColors.grey300, width: .4),
          ),
          pw.SizedBox(height: 16),
          _section('Transaction history (${transactionRows.length})'),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Date',
              'Transaction',
              'Category',
              'Type',
              'Amount',
            ],
            data: transactionRows
                .map(
                  (transaction) => [
                    dateFormat(transaction.date),
                    transaction.name,
                    categories[transaction.categoryId]?.name ?? 'Uncategorised',
                    transaction.type,
                    '${transaction.type == 'expense' ? '-' : '+'}${money(transaction.amountMinorUnits)}',
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              fontSize: 8,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.deepPurple700,
            ),
            cellStyle: const pw.TextStyle(fontSize: 7),
            cellPadding: const pw.EdgeInsets.all(5),
            border: pw.TableBorder.all(color: PdfColors.grey300, width: .4),
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            'Totals reflect recorded income and expense transactions in this period.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );
    return document.save();
  }

  Future<void> previewPdf(Uint8List bytes) async {
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  Future<File> savePdf(
    Uint8List bytes, {
    String filename = 'finora_financial_report.pdf',
  }) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/$filename');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<void> sharePdf(File file) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Finora financial report'),
    );
  }

  String _escapeCsv(String value) {
    if (!value.contains(',') &&
        !value.contains('"') &&
        !value.contains('\n') &&
        !value.contains('\r')) {
      return value;
    }
    return '"${value.replaceAll('"', '""')}"';
  }

  pw.Widget _section(String title) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 7),
    child: pw.Text(
      title,
      style: pw.TextStyle(
        fontSize: 13,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.deepPurple800,
      ),
    ),
  );

  pw.TableRow _tableRow(List<String> cells, {bool header = false}) =>
      pw.TableRow(
        decoration: header
            ? const pw.BoxDecoration(color: PdfColors.deepPurple50)
            : null,
        children: cells
            .map(
              (cell) => pw.Padding(
                padding: const pw.EdgeInsets.all(7),
                child: pw.Text(
                  cell,
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: header
                        ? pw.FontWeight.bold
                        : pw.FontWeight.normal,
                  ),
                ),
              ),
            )
            .toList(),
      );

  pw.Widget _categoryTable(
    List<CategoryAnalytics> rows,
    String Function(int) money,
  ) {
    if (rows.isEmpty) {
      return pw.Text(
        'No transactions in this period.',
        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
      );
    }
    return pw.TableHelper.fromTextArray(
      headers: const ['Category', 'Transactions', 'Total', 'Share'],
      data: rows
          .map(
            (item) => [
              item.category.name,
              '${item.count}',
              money(item.total),
              '${item.percentage.toStringAsFixed(1)}%',
            ],
          )
          .toList(),
      headerStyle: pw.TextStyle(
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
        fontSize: 8,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey700),
      cellStyle: const pw.TextStyle(fontSize: 8),
      cellPadding: const pw.EdgeInsets.all(5),
      border: pw.TableBorder.all(color: PdfColors.grey300, width: .4),
    );
  }
}
