import 'package:flutter/material.dart';

abstract final class IncomeIcons {
  static const List<IconData> choices = [
    Icons.work_rounded,
    Icons.laptop_mac_rounded,
    Icons.storefront_rounded,
    Icons.show_chart_rounded,
    Icons.star_rounded,
    Icons.home_work_rounded,
    Icons.savings_rounded,
    Icons.card_giftcard_rounded,
    Icons.payments_rounded,
    Icons.handshake_rounded,
    Icons.lightbulb_rounded,
    Icons.favorite_rounded,
  ];

  static IconData resolve(int codePoint) => choices.firstWhere(
    (icon) => icon.codePoint == codePoint,
    orElse: () => Icons.savings_rounded,
  );
}
