import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static Brightness brightness = Brightness.light;
  static bool get _dark => brightness == Brightness.dark;

  static const Color primary = Color(0xFF2563EB);
  static const Color primaryDark = Color(0xFF1D4ED8);

  static Color get background =>
      _dark ? const Color(0xFF0B1220) : const Color(0xFFF6F8FB);
  static Color get surface =>
      _dark ? const Color(0xFF161E2C) : const Color(0xFFFFFFFF);
  static Color get divider =>
      _dark ? const Color(0xFF273140) : const Color(0xFFE6EAF0);

  static Color get fieldFill =>
      _dark ? const Color(0xFF1E2736) : const Color(0xFFF1F4F9);

  static Color get chipSelected =>
      _dark ? const Color(0xFF223152) : const Color(0xFFE3EDFF);
  static Color get chipSelectedText =>
      _dark ? const Color(0xFF93B4FF) : primary;

  static Color get textPrimary =>
      _dark ? const Color(0xFFE7ECF3) : const Color(0xFF0F172A);
  static Color get textSecondary =>
      _dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  static Color get bubbleOutgoing => primary;
  static const Color bubbleOutgoingText = Colors.white;
  static Color get bubbleIncoming =>
      _dark ? const Color(0xFF222C3B) : const Color(0xFFEDF1F7);
  static Color get bubbleIncomingText => textPrimary;

  static const Color online = Color(0xFF22C55E);
  static const Color danger = Color(0xFFEF4444);
  static Color get unreadBadge => primary;
}
