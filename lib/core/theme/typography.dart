import 'package:flutter/material.dart';

import 'colors.dart';

/// Fraunces for display, Geist for text, Geist Mono for small labels.
/// IBM Plex Sans Arabic is the fallback, so Arabic renders in every style.
abstract final class QFonts {
  static const display = 'Fraunces';
  static const displayItalic = 'FrauncesItalic';
  static const text = 'Geist';
  static const mono = 'GeistMono';
  static const arabic = 'IBMPlexSansArabic';
  static const fallback = [arabic];
}

abstract final class QText {
  static const _f = QFonts.fallback;

  static const displayLarge = TextStyle(
    fontFamily: QFonts.display,
    fontFamilyFallback: _f,
    fontSize: 34,
    height: 1.1,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.6,
    color: QColors.ink,
  );
  static const display = TextStyle(
    fontFamily: QFonts.display,
    fontFamilyFallback: _f,
    fontSize: 27,
    height: 1.15,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.4,
    color: QColors.ink,
  );
  static const title = TextStyle(
    fontFamily: QFonts.display,
    fontFamilyFallback: _f,
    fontSize: 21,
    height: 1.2,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.2,
    color: QColors.ink,
  );
  static const ticket = TextStyle(
    fontFamily: QFonts.display,
    fontFamilyFallback: _f,
    fontSize: 60,
    height: 1,
    fontWeight: FontWeight.w400,
    letterSpacing: -1.5,
    color: QColors.ink,
  );
  static const heading = TextStyle(
    fontFamily: QFonts.text,
    fontFamilyFallback: _f,
    fontSize: 17,
    height: 1.25,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    color: QColors.ink,
  );
  static const body = TextStyle(
    fontFamily: QFonts.text,
    fontFamilyFallback: _f,
    fontSize: 15,
    height: 1.4,
    fontWeight: FontWeight.w400,
    color: QColors.ink,
  );
  static const bodyStrong = TextStyle(
    fontFamily: QFonts.text,
    fontFamilyFallback: _f,
    fontSize: 15,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: QColors.ink,
  );
  static const secondary = TextStyle(
    fontFamily: QFonts.text,
    fontFamilyFallback: _f,
    fontSize: 13.5,
    height: 1.35,
    fontWeight: FontWeight.w400,
    color: QColors.inkSoft,
  );
  static const caption = TextStyle(
    fontFamily: QFonts.text,
    fontFamilyFallback: _f,
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w400,
    color: QColors.muted,
  );
  static const number = TextStyle(
    fontFamily: QFonts.text,
    fontFamilyFallback: _f,
    fontSize: 24,
    height: 1.1,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
    color: QColors.ink,
  );
  static const button = TextStyle(
    fontFamily: QFonts.text,
    fontFamilyFallback: _f,
    fontSize: 15.5,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
  );
  static const label = TextStyle(
    fontFamily: QFonts.mono,
    fontFamilyFallback: _f,
    fontSize: 11,
    height: 1.2,
    fontWeight: FontWeight.w500,
    letterSpacing: 2.2,
    color: QColors.inkSoft,
  );
}
