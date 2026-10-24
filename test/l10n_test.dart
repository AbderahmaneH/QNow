import 'dart:convert';
import 'dart:io';

import 'package:booking_app/core/formatters.dart';
import 'package:booking_app/l10n/gen/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> arb(String lang) => jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;

Set<String> placeholders(String text) => RegExp(r'\{([A-Za-z_]\w*)[,}]').allMatches(text).map((m) => m[1]!).toSet();

void main() {
  test('French and Arabic translate every English string with the same placeholders', () {
    final en = arb('en');
    final keys = en.keys.where((k) => !k.startsWith('@')).toSet();
    for (final lang in ['fr', 'ar']) {
      final other = arb(lang);
      expect(other.keys.where((k) => !k.startsWith('@')).toSet(), keys, reason: lang);
      for (final key in keys) {
        expect((other[key] as String).trim(), isNotEmpty, reason: '$lang.$key');
        expect(placeholders(other[key] as String), placeholders(en[key] as String), reason: '$lang.$key');
      }
    }
  });

  test('plurals work in each language', () async {
    final ar = await AppLocalizations.delegate.load(const Locale('ar'));
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    expect(en.todayCount(1), '1 appointment today');
    expect(en.todayCount(3), '3 appointments today');
    expect(fr.todayCount(0), 'Aucun rendez-vous aujourd’hui');
    expect(ar.todayCount(2), 'موعدان اليوم');
    expect(ar.todayCount(5), '5 مواعيد اليوم');
  });

  test('durations read naturally', () async {
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(formatDuration(45, en), '45 min');
    expect(formatDuration(60, en), '1 hour');
    expect(formatDuration(90, fr), '1 heure 30 min');
    expect(formatOffset(1440, en), '1 day');
    expect(formatOffset(120, en), '2 hours');
  });
}
