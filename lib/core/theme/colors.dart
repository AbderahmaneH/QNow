import 'package:flutter/material.dart';

/// QNow palette: soft grey canvas, white cards, charcoal ink, one teal accent.
abstract final class QColors {
  // Surfaces
  static const canvas = Color(0xFFF3F4F5);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFF6F7F8);
  static const track = Color(0xFFECEEF0);
  static const line = Color(0xFFE6E8EA);
  static const lineStrong = Color(0xFFD5D9DC);

  // Ink
  static const ink = Color(0xFF26282B);
  static const inkSoft = Color(0xFF5E646A);
  static const muted = Color(0xFF9AA0A6);
  static const onInk = Color(0xFFFFFFFF);

  // Accent
  static const teal = Color(0xFF3DBDB1);
  static const tealDeep = Color(0xFF1F8A80);
  static const tealSoft = Color(0xFFE4F6F3);
  static const tealTrack = Color(0xFFE3E6E8);

  // Status
  static const activeBg = Color(0xFFDDF3E6);
  static const activeFg = Color(0xFF2B8A57);
  static const pausedBg = Color(0xFFFFF1D6);
  static const pausedFg = Color(0xFF9A6A00);
  static const calledBg = Color(0xFFE4F6F3);
  static const calledFg = Color(0xFF1F8A80);
  static const danger = Color(0xFFD14B4B);
  static const dangerBg = Color(0xFFFBE9E9);

  // Map
  static const userDot = Color(0xFF3B82F6);
}

/// Tint + foreground per business category (icon circles and map pins).
class CategoryPalette {
  const CategoryPalette(this.background, this.foreground);
  final Color background;
  final Color foreground;
}
