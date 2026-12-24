import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

enum CardPaymentOutcome { paid, failed, refunded, needsSupport, cancelled }

/// Subscriptions are paid by card only (PayTabs hosted page).
/// Opens the payment page in an in-app browser tab, then waits for the backend to confirm the
/// payment with PayTabs (it checks on every return to the app and every few seconds).
class CardPaymentFlow {
  /// TEMPORARY, for testing: subscription checkouts also offer the BeepGo wallet.
  /// Set to false to go back to card only (management decision 2026-12-14).
  /// The server must allow it too: PAYMENTS_SUBSCRIPTIONS_CARD_ONLY=false.
  static const bool walletForSubscriptionsTesting = true;

  /// Throws if the payment page cannot be opened (message is shown to the customer as is).
  static Future<CardPaymentOutcome> payPass(BuildContext context, {required String passId, bool policyAccepted = false}) async {
    final vm = serviceLocator<ThisApplicationViewModel>();
    final bool isAr = Localizations.localeOf(context).languageCode == 'ar';
    final start = await vm.startPassCardPaymentDirect(passId, policyAccepted: policyAccepted, lang: isAr ? 'ar' : 'en');
    final int paymentId = int.parse(start['payment_id'].toString());
    final Uri url = Uri.parse(start['redirect_url'].toString());

    await _open(url);
    if (!context.mounted) return CardPaymentOutcome.cancelled;

    final outcome = await showDialog<CardPaymentOutcome>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CardPaymentWaitDialog(paymentId: paymentId, url: url),
    );
    return outcome ?? CardPaymentOutcome.cancelled;
  }

  static Future<void> _open(Uri url) async {
    final opened = await launchUrl(url, mode: LaunchMode.inAppBrowserView);
    if (!opened) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  /// What to tell the customer when the payment did not end with an active subscription.
  static String messageFor(CardPaymentOutcome outcome, bool isAr) {
    switch (outcome) {
      case CardPaymentOutcome.failed:
        return isAr ? 'لم تكتمل عملية الدفع ولم يتم خصم أي مبلغ. حاول مرة أخرى.' : 'The payment was not completed and nothing was charged. Please try again.';
      case CardPaymentOutcome.refunded:
        return isAr
            ? 'تعذّر تفعيل الاشتراك بعد الدفع (تغيّر توفر المقاعد)، فتم رد المبلغ إلى بطاقتك.'
            : 'The subscription could not be activated after payment (seat availability changed), so the amount was refunded to your card.';
      case CardPaymentOutcome.needsSupport:
        return isAr
            ? 'تم الدفع لكن تعذّر تفعيل الاشتراك. سيتواصل معك فريق خدمة العملاء لرد المبلغ.'
            : 'Payment went through but the subscription could not be activated. Customer service will contact you about the refund.';
      case CardPaymentOutcome.cancelled:
        return isAr
            ? 'لم يتم تأكيد الدفع بعد. إذا أكملت الدفع سيظهر الاشتراك في "اشتراكاتي" فور تأكيده.'
            : "The payment isn't confirmed yet. If you completed it, the subscription will appear in My Subscriptions once confirmed.";
      case CardPaymentOutcome.paid:
        return isAr ? 'تم الدفع وتفعيل الاشتراك.' : 'Paid. Your subscription is active.';
    }
  }
}

class _CardPaymentWaitDialog extends StatefulWidget {
  final int paymentId;
  final Uri url;
  const _CardPaymentWaitDialog({required this.paymentId, required this.url});

  @override
  State<_CardPaymentWaitDialog> createState() => _CardPaymentWaitDialogState();
}

class _CardPaymentWaitDialogState extends State<_CardPaymentWaitDialog> with WidgetsBindingObserver {
  final ThisApplicationViewModel vm = serviceLocator<ThisApplicationViewModel>();
  Timer? _timer;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _check());
    _check();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // back from the payment page: check right away
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    if (_checking || !mounted) return;
    _checking = true;
    try {
      final s = await vm.getCardPaymentDirect(widget.paymentId);
      final outcome = switch (s['state']?.toString()) {
        'paid' => CardPaymentOutcome.paid,
        'failed' => CardPaymentOutcome.failed,
        'refunded' => CardPaymentOutcome.refunded,
        'needs_support' => CardPaymentOutcome.needsSupport,
        _ => null,
      };
      if (outcome != null && mounted) {
        _timer?.cancel();
        Navigator.of(context).pop(outcome);
      }
    } catch (_) {
      // network hiccup: the next tick retries
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAr = Localizations.localeOf(context).languageCode == 'ar';
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: 8.h),
          const CircularProgressIndicator(color: AppTheme.primary),
          SizedBox(height: 18.h),
          Text(
            isAr ? 'أكمل الدفع بالبطاقة' : 'Complete the card payment',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800, color: AppTheme.primary),
          ),
          SizedBox(height: 8.h),
          Text(
            isAr
                ? 'أكمل الدفع في صفحة الدفع الآمنة، ثم ارجع إلى التطبيق. سيُفعَّل اشتراكك فور تأكيد الدفع.'
                : 'Finish paying on the secure payment page, then come back to the app. Your subscription starts as soon as the payment is confirmed.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey, height: 1.45),
          ),
          SizedBox(height: 18.h),
          SizedBox(
            width: double.infinity,
            height: 46.h,
            child: ElevatedButton(
              onPressed: () => CardPaymentFlow._open(widget.url),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.gold,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
              ),
              child: Text(isAr ? 'فتح صفحة الدفع' : 'Open payment page',
                  style: TextStyle(color: Colors.white, fontSize: 14.sp, fontWeight: FontWeight.bold)),
            ),
          ),
          SizedBox(height: 4.h),
          TextButton(
            onPressed: () => Navigator.of(context).pop(CardPaymentOutcome.cancelled),
            child: Text(isAr ? 'إغلاق' : 'Close',
                style: TextStyle(color: AppTheme.normalGrey, fontSize: 13.sp, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
