import 'package:flutter/widgets.dart';

import 'strings_ar.dart';
import 'strings_en.dart';
import 'strings_fr.dart';

/// Tiny lookup-based localisation for English, French and Arabic.
/// `context.t('key', {'n': 3})` replaces `{n}` in the string.
abstract final class L10n {
  static const supported = [Locale('en'), Locale('fr'), Locale('ar')];

  static const tables = <String, Map<String, String>>{'en': stringsEn, 'fr': stringsFr, 'ar': stringsAr};

  /// Native names, shown in every language picker.
  static const languageNames = {'fr': 'Français', 'en': 'English', 'ar': 'العربية'};

  static String translate(String lang, String key, [Map<String, Object?>? args]) {
    var s = tables[lang]?[key] ?? stringsEn[key] ?? key;
    if (args != null) {
      for (final e in args.entries) {
        s = s.replaceAll('{${e.key}}', '${e.value ?? ''}');
      }
    }
    return s;
  }

  /// Picks the "one" or "other" form: keys `<key>_one` / `<key>_other`.
  static String plural(String lang, String key, int n, [Map<String, Object?>? args]) =>
      translate(lang, n == 1 ? '${key}_one' : '${key}_other', {'n': n, ...?args});
}

extension L10nContext on BuildContext {
  String get lang => Localizations.maybeLocaleOf(this)?.languageCode ?? 'en';
  String t(String key, [Map<String, Object?>? args]) => L10n.translate(lang, key, args);
  String tp(String key, int n, [Map<String, Object?>? args]) => L10n.plural(lang, key, n, args);
  bool get isRtl => Directionality.of(this) == TextDirection.rtl;
}
