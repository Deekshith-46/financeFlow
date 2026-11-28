import 'package:flutter/material.dart';

class ExpenseIcons {
  static const List<IconData> choices = [
    Icons.add_rounded,
    Icons.school_rounded,
    Icons.account_balance_rounded,
    Icons.flight_rounded,
    Icons.home_rounded,
    Icons.shopping_bag_rounded,
    Icons.restaurant_rounded,
    Icons.directions_car_rounded,
    Icons.medical_services_rounded,
    Icons.receipt_long_rounded,
    Icons.movie_rounded,
    Icons.person_rounded,
    Icons.subscriptions_rounded,
    Icons.family_restroom_rounded,
    Icons.category_rounded,
    Icons.card_travel_rounded,
    Icons.attach_money_rounded,
    Icons.savings_rounded,
    Icons.local_grocery_store_rounded,
    Icons.electric_bolt_rounded,
    Icons.analytics_rounded,
    Icons.phone_iphone_rounded,
    Icons.pets_rounded,
    Icons.travel_explore_rounded,
    Icons.fitness_center_rounded,
    Icons.favorite_rounded,
    Icons.lightbulb_rounded,
    Icons.flight_takeoff_rounded,
  ];

  static IconData resolve(int codePoint) {
    for (final icon in choices) {
      if (icon.codePoint == codePoint) return icon;
    }
    // Fallback: codePoint not in the predefined list.
    // Using --no-tree-shake-icons is required if this branch is ever reached.
    return choices.first;
  }
}
