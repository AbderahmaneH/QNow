import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

const supportedLanguages = ['en', 'fr', 'ar'];

/// The app language. null = follow the phone (used before sign-in); after
/// sign-in it comes from the user's profile so it follows them across devices.
class LocaleCubit extends Cubit<Locale?> {
  LocaleCubit() : super(null);

  void setLanguage(String? code) => emit(code != null && supportedLanguages.contains(code) ? Locale(code) : null);
}

/// The phone's language if the app supports it, else English.
String deviceLanguage() {
  final code = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  return supportedLanguages.contains(code) ? code : 'en';
}
