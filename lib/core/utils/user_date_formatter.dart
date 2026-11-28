import 'package:intl/intl.dart';

abstract final class UserDateFormatter {
  static const supportedFormats = <String>[
    'dd/MM/yyyy',
    'MM/dd/yyyy',
    'yyyy-MM-dd',
  ];
  static String pattern = 'dd/MM/yyyy';

  static void configure(String value) {
    if (supportedFormats.contains(value)) pattern = value;
  }

  static String format(DateTime date, {String? overridePattern}) =>
      DateFormat(overridePattern ?? pattern).format(date);
}
