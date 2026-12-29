import 'package:flutter/material.dart';

/// Color tokens — hex value in the name; role in the comment.
class ThemeColor {
  /// Standard alpha used when tinting a surface with a semantic accent color.
  static const double tintAlpha = 0.16;

  // ────────────────────────────────────────────
  // 舊語意色票（Legacy — 保留待 §P49b 遷移）
  // ────────────────────────────────────────────
  static const Color color9E9E9E = Color(0xFF9E9E9E); // grey — muted text
  static const Color colorF44336 = Color(0xFFF44336); // red — error
  static const Color colorFF9800 = Color(0xFFFF9800); // orange — warning
  static const Color color2196F3 = Color(0xFF2196F3); // blue — info
  static const Color color4CAF50 = Color(0xFF4CAF50); // green — success

  // ────────────────────────────────────────────
  // 表面與邊框（Graphite Surfaces & Borders）
  // ────────────────────────────────────────────
  static const Color color13161B = Color(0xFF13161B); // panel bg / on-accent
  static const Color color1B1F25 = Color(0xFF1B1F25); // card, dialog, input bg
  static const Color color2C323B = Color(0xFF2C323B); // 1px border / divider

  // ────────────────────────────────────────────
  // 文字層級（Typography）
  // ────────────────────────────────────────────
  static const Color colorE6E9EE = Color(0xFFE6E9EE); // primary text
  static const Color colorA0A8B4 = Color(0xFFA0A8B4); // secondary / unselected
  static const Color color8A93A0 = Color(0xFF8A93A0); // hint (never on tint)

  // ────────────────────────────────────────────
  // 強調與語意色（Accent & Semantic）
  // ────────────────────────────────────────────
  static const Color color2BB5A3 = Color(0xFF2BB5A3); // primary teal accent
  static const Color color62CF8C = Color(0xFF62CF8C); // success (2xx)
  static const Color colorEDB13A = Color(0xFFEDB13A); // warning / slow
  static const Color colorEE8C48 = Color(0xFFEE8C48); // client error (4xx)
  static const Color colorF07676 = Color(0xFFF07676); // error / 5xx / badge
  static const Color color62A8EC = Color(0xFF62A8EC); // info / 3xx

  /// Maps an HTTP status code to its display color. [hasError] distinguishes
  /// a transport failure (no status code) from a plain pending/unknown request.
  static Color statusColor(int? statusCode, {bool hasError = false}) {
    if (hasError && statusCode == null) return colorF44336;
    if (statusCode == null) return color9E9E9E;
    if (statusCode >= 500) return colorF44336;
    if (statusCode >= 400) return colorFF9800;
    if (statusCode >= 300) return color2196F3;
    if (statusCode >= 200) return color4CAF50;
    return color9E9E9E;
  }
}
