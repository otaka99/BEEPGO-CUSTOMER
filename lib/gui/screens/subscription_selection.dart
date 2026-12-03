import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';

SubscriptionSelectionState? initialSubscriptionState({required SubscriptionRoute route}) {
  if (route.plans.isEmpty) return null;
  return SubscriptionSelectionState(
    selectedRoute: route,
    selectedTime: route.displayStartTime,
    selectedPlan: route.plans.first,
    startDate: DateTime.now(),
  );
}

String getLocalizedValue(BuildContext context, String value) {
  final t = translation(context);
  final isAr = Localizations.localeOf(context).languageCode == 'ar';
  if (t == null && !isAr) return value;
  switch (value) {
    case "Weekly Subscription":
    case "Weekly Package":
      return isAr ? "اشتراك أسبوعي" : "Weekly Subscription";
    case "Monthly Subscription":
    case "Monthly Package":
      return isAr ? "اشتراك شهري" : "Monthly Subscription";
    case "Weekly":
    case "weekly":
      return isAr ? "أسبوعي" : "Weekly";
    case "Monthly":
    case "monthly":
      return isAr ? "شهري" : "Monthly";
    case "10 rides valid for 7 days":
      return isAr ? "10 رحلات صالحة لمدة 7 أيام" : "10 rides valid for 7 days";
    case "44 rides valid for 30 days":
      return isAr ? "44 رحلة صالحة لمدة 30 يوم" : "44 rides valid for 30 days";
    case "Active Now":
      return isAr ? "نشط الآن" : "Active Now";
    case "Popular":
      return isAr ? "شائع" : "Popular";
    default:
      return value;
  }
}
