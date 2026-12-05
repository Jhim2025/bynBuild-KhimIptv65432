import 'package:flutter/material.dart';

class Brand {
  static const Color primary = Color(0xFFFF3B5C);
  static const Color violet = Color(0xFF6D28D9);
  static const LinearGradient gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF4D6D), Color(0xFF6D28D9)],
  );
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final bg = dark ? const Color(0xFF0D1016) : const Color(0xFFF5F6FA);
  final scheme = ColorScheme.fromSeed(seedColor: Brand.primary, brightness: brightness).copyWith(
    primary: dark ? const Color(0xFFFF5A76) : const Color(0xFFE11D48),
    onPrimary: Colors.white,
    surface: bg,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
  );
}

extension Pal on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get cardBg => isDark ? const Color(0xFF161A23) : Colors.white;
  Color get borderCol => isDark ? const Color(0xFF242A36) : const Color(0xFFE6E8EF);
  Color get muted => isDark ? const Color(0xFF8B93A5) : const Color(0xFF6B7385);
}

InputDecoration fieldDecoration(BuildContext context, String label, {String? hint, Widget? suffix}) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    suffixIcon: suffix,
    filled: true,
    fillColor: context.cardBg,
    border: border(context.borderCol),
    enabledBorder: border(context.borderCol),
    focusedBorder: border(Theme.of(context).colorScheme.primary, 1.6),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  );
}
