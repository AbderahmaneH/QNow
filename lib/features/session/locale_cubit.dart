import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/l10n.dart';

/// The app language: saved on the device, first guessed from the phone.
class LocaleCubit extends Cubit<Locale> {
  LocaleCubit(this._prefs) : super(_initial(_prefs));

  final SharedPreferences? _prefs;
  static const _key = 'qnow.locale';

  static Locale _initial(SharedPreferences? prefs) {
    final saved = prefs?.getString(_key);
    if (saved != null && L10n.tables.containsKey(saved)) return Locale(saved);
    final device = PlatformDispatcher.instance.locale.languageCode;
    return Locale(L10n.tables.containsKey(device) ? device : 'fr');
  }

  Future<void> set(String languageCode) async {
    if (!L10n.tables.containsKey(languageCode)) return;
    emit(Locale(languageCode));
    await _prefs?.setString(_key, languageCode);
  }
}
