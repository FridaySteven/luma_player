import 'package:flutter/material.dart';

final class AppColors {
  const AppColors._();

  static const canvas = Color(0xFF0C0E12);
  static const sheet = Color(0xFF1B1E24);
  static const panel = Color(0xFF171A20);
  static const raised = Color(0xFF272B32);
  static const divider = Color(0xFF30343E);
  static const secondaryText = Color(0xFFA4AAB8);
  static const white = Color(0xFFF5F6F8);
  static const ink = Color(0xFF082922);
  static const primary = Color(0xFF5CE5C3);
  static const modalScrim = Color.fromRGBO(0, 0, 0, 0.68);
  static const appGradientStart = Color(0xFF9AF7D5);
  static const appGradientMiddle = Color(0xFF5CE5C3);
  static const appGradientEnd = Color(0xFF21BDB0);
  static const success = Color(0xFF5DD6B0);
  static const warning = Color(0xFFF4B740);
  static const destructive = Color(0xFFE84A4A);

  static const appGradient = [
    appGradientStart,
    appGradientMiddle,
    appGradientEnd,
  ];
}
