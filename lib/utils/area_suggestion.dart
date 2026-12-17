import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';

/// Opens the "suggest an area or stop" questionnaire in an in-app browser tab.
Future<void> openAreaSuggestionForm(BuildContext context) async {
  final uri = Uri.parse(Config.areaSuggestionFormUrl);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final isArabic = Localizations.localeOf(context).languageCode == 'ar';
  bool opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
  } catch (_) {
    opened = false;
  }
  if (!opened) {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
  }
  if (!opened) {
    messenger?.showSnackBar(
      SnackBar(
        content: Text(isArabic ? "تعذر فتح النموذج، حاول مرة أخرى" : "Couldn't open the form, please try again"),
      ),
    );
  }
}
