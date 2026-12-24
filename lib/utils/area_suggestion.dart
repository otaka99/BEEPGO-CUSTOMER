import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_theme.dart';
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

/// Pops up when a route / area search finds nothing: invites the customer to the questionnaire.
Future<void> showAreaSuggestionPrompt(BuildContext context) async {
  final isArabic = Localizations.localeOf(context).languageCode == 'ar';
  final open = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24.r))),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 16.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(14.r),
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.06),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.add_location_alt_rounded, color: AppTheme.primary, size: 30.sp),
            ),
            SizedBox(height: 14.h),
            Text(
              isArabic ? "مش لاقي اللي بتدور عليه؟" : "Can't find what you're looking for?",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w800, color: AppTheme.primary),
            ),
            SizedBox(height: 8.h),
            Text(
              isArabic
                  ? "قولنا على الخط أو المنطقة أو المحطة اللي محتاجها في استبيان قصير، وهنضيفها لخططنا."
                  : "Tell us the route, area or stop you need in a short questionnaire and we'll add it to our plans.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.sp, height: 1.5, color: AppTheme.normalGrey),
            ),
            SizedBox(height: 20.h),
            SizedBox(
              width: double.infinity,
              height: 50.h,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.gold,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                ),
                onPressed: () => Navigator.of(sheetContext).pop(true),
                child: Text(
                  isArabic ? "املأ الاستبيان" : "Fill the questionnaire",
                  style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ),
            SizedBox(height: 6.h),
            TextButton(
              onPressed: () => Navigator.of(sheetContext).pop(false),
              child: Text(
                isArabic ? "ليس الآن" : "Not now",
                style: TextStyle(fontSize: 13.5.sp, fontWeight: FontWeight.w700, color: AppTheme.primary),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (open == true && context.mounted) {
    await openAreaSuggestionForm(context);
  }
}
