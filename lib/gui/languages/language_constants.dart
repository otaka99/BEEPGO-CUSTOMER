import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/app_localizations.dart';

const String LAGUAGE_CODE = 'languageCode';

//languages code
const String ENGLISH = 'en';
const String ARABIC = 'ar';

Future<Locale> setLocale(String languageCode) async {
  SharedPreferences _prefs = await SharedPreferences.getInstance();
  await _prefs.setString(LAGUAGE_CODE, languageCode);
  return _locale(languageCode);
}

Future<Locale> getLocale() async {
  SharedPreferences _prefs = await SharedPreferences.getInstance();
  String languageCode = _prefs.getString(LAGUAGE_CODE) ?? ARABIC;
  return _locale(languageCode);
}

/// The app ships in Arabic and English only; any other saved code falls back to Arabic.
const List<Locale> appLocales = [Locale(ARABIC, ''), Locale(ENGLISH, '')];

/// True once the customer picked a language (first step of onboarding).
Future<bool> hasChosenLanguage() async {
  SharedPreferences _prefs = await SharedPreferences.getInstance();
  final code = _prefs.getString(LAGUAGE_CODE);
  return code == ARABIC || code == ENGLISH;
}

Locale _locale(String languageCode) {
  return languageCode == ENGLISH ? const Locale(ENGLISH, '') : const Locale(ARABIC, '');
}

AppLocalizations? translation(BuildContext context) {
  return AppLocalizations.of(context);
}
