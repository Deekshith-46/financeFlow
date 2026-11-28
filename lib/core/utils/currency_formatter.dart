import 'package:intl/intl.dart';

abstract final class CurrencyFormatter {
  static const supportedCurrencies = <(String, String, String, String)>[
    ('INR', 'Indian Rupee', '₹', 'en_IN'),
    ('USD', 'US Dollar', r'$', 'en_US'),
    ('GBP', 'British Pound', '£', 'en_GB'),
    ('EUR', 'Euro', '€', 'de_DE'),
    ('AUD', 'Australian Dollar', r'A$', 'en_AU'),
    ('CAD', 'Canadian Dollar', r'C$', 'en_CA'),
    ('AED', 'UAE Dirham', 'د.إ', 'ar_AE'),
    ('SGD', 'Singapore Dollar', r'S$', 'en_SG'),
    ('NZD', 'New Zealand Dollar', r'NZ$', 'en_NZ'),
    ('JPY', 'Japanese Yen', '¥', 'ja_JP'),
    ('CHF', 'Swiss Franc', 'CHF', 'de_CH'),
  ];

  static String currencyCode = 'INR';
  static String numberLocale = 'en_IN';

  static (String, String, String, String) get currentCurrency =>
      supportedCurrencies.firstWhere(
        (currency) => currency.$1 == currencyCode,
        orElse: () => supportedCurrencies.first,
      );

  static void configure({String? code, String? locale}) {
    if (code != null && supportedCurrencies.any((item) => item.$1 == code)) {
      currencyCode = code;
    }
    numberLocale = locale ?? currentCurrency.$4;
  }

  static String format(num amount, {bool compact = false, String? code}) {
    final targetCode = code != null &&
            supportedCurrencies.any((item) => item.$1 == code)
        ? code
        : currencyCode;
    final currency = supportedCurrencies.firstWhere(
      (item) => item.$1 == targetCode,
      orElse: () => currentCurrency,
    );
    final symbol = currency.$3;
    final locale = targetCode == currencyCode ? numberLocale : currency.$4;
    final absolute = amount.abs();
    if (compact && targetCode == 'INR' && absolute >= 10000000) {
      return '${amount < 0 ? '-' : ''}$symbol${(absolute / 10000000).toStringAsFixed(1)}Cr';
    }
    if (compact && targetCode == 'INR' && absolute >= 100000) {
      return '${amount < 0 ? '-' : ''}$symbol${(absolute / 100000).toStringAsFixed(1)}L';
    }
    final decimals = targetCode == 'JPY' ? 0 : (amount % 1 == 0 ? 0 : 2);
    return NumberFormat.currency(
      locale: locale,
      name: targetCode,
      symbol: symbol,
      decimalDigits: decimals,
    ).format(amount);
  }

  static String formatMinorUnits(
    int minorUnits, {
    bool compact = false,
    String? code,
  }) => format(minorUnits / 100, compact: compact, code: code);

  static String inr(num amount, {bool compact = false}) =>
      format(amount, compact: compact);

  static int? parseMinorUnits(String raw) {
    final value = raw
        .trim()
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .replaceAll(currentCurrency.$3, '');
    if (!RegExp(r'^-?\d+(?:\.\d{1,2})?$').hasMatch(value)) return null;
    final amount = double.tryParse(value);
    return amount == null ? null : (amount * 100).round();
  }
}
