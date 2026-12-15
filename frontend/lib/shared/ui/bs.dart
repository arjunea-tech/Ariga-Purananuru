import 'package:material_ui/material_ui.dart';

/// The Bootstrap 5 palette the Ionic templates use through utility classes
/// (`text-primary`, `bg-success-subtle`, `text-muted`, ...).
class Bs {
  Bs._();

  static const primary = Color(0xFF0D6EFD);
  static const secondary = Color(0xFF6C757D);
  static const success = Color(0xFF198754);
  static const danger = Color(0xFFDC3545);
  static const warning = Color(0xFFFFC107);
  static const info = Color(0xFF0DCAF0);
  static const dark = Color(0xFF212529);
  static const muted = Color(0xFF6C757D);
  static const light = Color(0xFFF8F9FA);
  static const border = Color(0xFFDEE2E6);
  static const purple = Color(0xFF6F42C1);

  static const primarySubtle = Color(0xFFCFE2FF);
  static const successSubtle = Color(0xFFD1E7DD);
  static const dangerSubtle = Color(0xFFF8D7DA);
  static const warningSubtle = Color(0xFFFFF3CD);
  static const infoSubtle = Color(0xFFCFF4FC);
  static const purpleSubtle = Color(0xFFE2D9F3);

  static const warningEmphasis = Color(0xFF664D03);

  // Tailwind-style slate tones used in the custom CSS.
  static const slate50 = Color(0xFFF8FAFC);
  static const slate100 = Color(0xFFF1F5F9);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate300 = Color(0xFFCBD5E1);
  static const slate400 = Color(0xFF94A3B8);
  static const slate500 = Color(0xFF64748B);
  static const slate600 = Color(0xFF475569);
  static const slate700 = Color(0xFF334155);
  static const slate800 = Color(0xFF1E293B);
  static const slate900 = Color(0xFF0F172A);

  /// Parses a CSS hex colour such as `#F59E0B`, `#fff` or `#F59E0B1F`.
  static Color hex(String? css, [Color fallback = primary]) {
    if (css == null) return fallback;
    var h = css.trim().replaceFirst('#', '');
    if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
    if (h.length == 6) h = 'FF$h';
    if (h.length == 8 && css.trim().length == 9) {
      // #RRGGBBAA → AARRGGBB
      h = h.substring(6) + h.substring(0, 6);
    }
    final v = int.tryParse(h, radix: 16);
    return v == null ? fallback : Color(v);
  }
}

/// Soft drop shadow like Bootstrap's `shadow-sm`.
const shadowSm = [BoxShadow(color: Color(0x13000000), blurRadius: 4, offset: Offset(0, 2))];

/// Bootstrap `shadow`.
const shadowMd = [BoxShadow(color: Color(0x26000000), blurRadius: 16, offset: Offset(0, 8))];

/// Bootstrap `shadow-lg`.
const shadowLg = [BoxShadow(color: Color(0x2D000000), blurRadius: 48, offset: Offset(0, 16))];

BoxShadow softShadow(Color color, {double blur = 20, double y = 8}) =>
    BoxShadow(color: color, blurRadius: blur, offset: Offset(0, y));
