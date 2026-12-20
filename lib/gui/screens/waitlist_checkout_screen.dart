import 'dart:async';

import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/gui/screens/regular_subscription_pass_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_flow_scaffold.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/model/waitlist.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/gui/widgets/card_payment_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Review & pay inside the hold window (spec p.35): the usual review/payment layout plus
/// the deadline bar. REQ becomes an active subscription only after this payment.
class WaitlistCheckoutScreen extends StatefulWidget {
  final WaitlistApi api;
  final WaitlistRequest request;

  const WaitlistCheckoutScreen({super.key, required this.api, required this.request});

  @override
  State<WaitlistCheckoutScreen> createState() => _WaitlistCheckoutScreenState();
}

class _WaitlistCheckoutScreenState extends State<WaitlistCheckoutScreen> {
  Map<String, dynamic>? _pass;
  String? _error;
  bool _paying = false;
  bool _payByWallet = true; // wallet preselected (no cash), see CardPaymentFlow.walletForSubscriptionsTesting
  // the cancellation & compensation policy must be accepted before paying
  bool _policyAccepted = false;
  Timer? _ticker;
  Duration _left = Duration.zero;

  WaitlistRequest get req => widget.request;

  @override
  void initState() {
    super.initState();
    _startTicker();
    _prepare();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _startTicker() {
    final expires = req.holdExpiresAt;
    if (expires == null) return;
    void tick() {
      final left = expires.difference(DateTime.now());
      if (!mounted) return;
      setState(() => _left = left.isNegative ? Duration.zero : left);
    }

    tick();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  Future<void> _prepare() async {
    try {
      final result = await widget.api.checkout(req.id);
      if (!mounted) return;
      setState(() {
        _pass = result['pass'] is Map ? Map<String, dynamic>.from(result['pass']) : null;
        _error = _pass == null ? 'تعذر تجهيز الاشتراك.' : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = Tools.friendlyError(e));
    }
  }

  double get _total => double.tryParse(_pass?['total_price']?.toString() ?? '') ?? 0;

  Future<void> _pay() async {
    final passId = _pass?['id']?.toString();
    if (passId == null || _paying) return;
    final vm = serviceLocator<ThisApplicationViewModel>();
    setState(() => _paying = true);
    try {
      // subscriptions are paid by card (PayTabs payment page); wallet only while testing
      final outcome = (CardPaymentFlow.walletForSubscriptionsTesting && _payByWallet)
          ? await widget.api.payPass(passId, policyAccepted: _policyAccepted).then((_) => CardPaymentOutcome.paid)
          : await CardPaymentFlow.payPass(context, passId: passId, policyAccepted: _policyAccepted);
      if (outcome != CardPaymentOutcome.paid) {
        if (!mounted) return;
        setState(() => _paying = false);
        InAppBanner.show(
          title: CardPaymentFlow.messageFor(outcome, true),
          type: outcome == CardPaymentOutcome.cancelled ? InAppBannerType.info : InAppBannerType.warning,
        );
        return;
      }
      final passes = await AllApis().getMySubscriptionPasses(vm.apiToken!);
      vm.getMySubscriptionPassesEndpoint();
      vm.getReservationsEndpoint();
      if (!mounted) return;
      InAppBanner.show(title: 'تم تفعيل اشتراكك', message: 'ويظهر في الاشتراكات ورحلاتي.', type: InAppBannerType.success);
      final pass = passes.firstWhere(
        (p) => p.id.toString() == passId,
        orElse: () => AllApis.enrichPassFromCatalog(SubscriptionPass.fromJson(_pass!)),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => RegularSubscriptionPassScreen(pass: pass)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _paying = false);
      InAppBanner.show(title: e.toString(), type: InAppBannerType.error);
    }
  }

  String _two(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final expired = _left <= Duration.zero;
    final ridesLimit = _pass?['rides_limit']?.toString() ?? '${req.requiredTrips}';

    return BeepGoFlowScaffold(
      title: 'مراجعة الاشتراك والدفع',
      subtitle: 'راجع المسار والجدول ونقطتي الصعود والنزول',
      canPop: !_paying,
      headerCard: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // deadline bar
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: (expired ? AppTheme.error : AppTheme.gold).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Row(
              children: [
                Icon(Icons.timer_outlined, size: 18.sp, color: expired ? AppTheme.error : AppTheme.gold),
                SizedBox(width: 8.w),
                Text(expired ? 'انتهت المهلة' : 'المهلة المتبقية',
                    style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w700, color: AppTheme.darkGrey)),
                const Spacer(),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text('${_two(_left.inHours)}:${_two(_left.inMinutes % 60)}:${_two(_left.inSeconds % 60)}',
                      style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w900, color: AppTheme.primary)),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          FlowInfoRow('الخط', req.routeName ?? '—'),
          FlowInfoRow('الفترة', '${waitlistDayLabel(_pass?['starts_at']?.toString() ?? req.startsAt)} ← ${waitlistDayLabel(_pass?['ends_at']?.toString())}'),
          FlowInfoRow('عدد الرحلات', '$ridesLimit رحلة · ${req.planLabel}'),
          FlowInfoRow('الميعاد', '${req.departureTime ?? '—'}${req.returnDepartureTime != null ? ' / عودة ${req.returnDepartureTime}' : ''}'),
          if (req.pickupStopName != null) FlowInfoRow('الصعود / النزول', '${req.pickupStopName} · ${req.dropoffStopName ?? ''}'),
          SizedBox(height: 6.h),
          Row(
            children: [
              Icon(Icons.lock_clock_outlined, size: 16.sp, color: AppTheme.success),
              SizedBox(width: 6.w),
              Expanded(
                child: Text('كل الرحلات متاحة ومحجوزة مؤقتاً باسمك.',
                    style: TextStyle(fontSize: 12.sp, color: AppTheme.success, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
      bottomBar: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('الإجمالي', style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey, fontWeight: FontWeight.w600)),
              SizedBox(height: 2.h),
              Text(_pass == null ? '—' : '${_total.toStringAsFixed(2)} ج.م',
                  style: TextStyle(fontSize: 19.sp, fontWeight: FontWeight.w900, color: AppTheme.primary)),
            ],
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: FlowActions(
              primaryLabel: 'ادفع وفعّل الاشتراك',
              busy: _paying || (_pass == null && _error == null),
              onPrimary: (_pass != null && !expired && _policyAccepted) ? _pay : null,
            ),
          ),
        ],
      ),
      children: [
        if (_error != null) ...[
          FlowCard(
            color: AppTheme.error.withValues(alpha: 0.06),
            borderColor: AppTheme.error.withValues(alpha: 0.3),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: AppTheme.error, size: 20.sp),
                SizedBox(width: 10.w),
                Expanded(child: Text(_error!, style: TextStyle(fontSize: 13.sp, color: AppTheme.error, fontWeight: FontWeight.w700))),
              ],
            ),
          ),
          SizedBox(height: 16.h),
        ],
        FlowCard(
          child: Row(
            children: [
              Checkbox(
                value: _policyAccepted,
                activeColor: AppTheme.primary,
                checkColor: Colors.white,
                onChanged: (v) => setState(() => _policyAccepted = v ?? false),
              ),
              Expanded(
                child: Text(
                  'قرأت سياسة الإلغاء والتعويض وأوافق عليها: رحلات الاشتراك لا تُلغى حالياً، وعدم الحضور يُحسب رحلة مستخدمة.',
                  style: TextStyle(fontSize: 12.sp, color: AppTheme.darkGrey, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 16.h),
        const FlowSectionTitle('طريقة الدفع'),
        // subscriptions are paid by card; the wallet is offered only while testing
        if (!CardPaymentFlow.walletForSubscriptionsTesting)
          _paymentOption(Icons.credit_card_rounded, 'بطاقة ائتمان',
              'الاشتراكات تُدفع بالبطاقة فقط عبر صفحة دفع آمنة.', selected: true)
        else ...[
          GestureDetector(
            onTap: _paying ? null : () => setState(() => _payByWallet = false),
            child: _paymentOption(Icons.credit_card_rounded, 'بطاقة ائتمان', 'صفحة دفع آمنة.',
                selected: !_payByWallet),
          ),
          SizedBox(height: 8.h),
          GestureDetector(
            onTap: _paying ? null : () => setState(() => _payByWallet = true),
            child: _paymentOption(Icons.account_balance_wallet_rounded, 'محفظة BeepGo', null,
                selected: _payByWallet),
          ),
        ],
        SizedBox(height: 16.h),
        const FlowSectionTitle('تفاصيل السعر'),
        Container(
          padding: EdgeInsets.all(16.r),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7FA),
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(color: const Color(0xFFEFF2F6)),
          ),
          child: Column(
            children: [
              _priceRow('السعر قبل الخصم', _pass?['subtotal_price']),
              SizedBox(height: 10.h),
              _priceRow('الخصم', _pass?['discount_amount'], discount: true),
              const Divider(color: Color(0xFFDCDFE6), height: 24, thickness: 1),
              Row(
                children: [
                  Text('سعر الاشتراك', style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                  const Spacer(),
                  Text(_pass == null ? '—' : '${_total.toStringAsFixed(2)} ج.م',
                      style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 12.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline_rounded, color: AppTheme.normalGrey, size: 14.sp),
            SizedBox(width: 6.w),
            Flexible(child: Text('الطلب لا يصبح اشتراكاً إلا بعد الدفع', style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey))),
          ],
        ),
      ],
    );
  }

  Widget _priceRow(String label, Object? amount, {bool discount = false}) {
    final value = double.tryParse(amount?.toString() ?? '');
    return Row(
      children: [
        Text(label, style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey, fontWeight: FontWeight.w500)),
        const Spacer(),
        Text(
          value == null ? '—' : '${discount && value > 0 ? '- ' : ''}${value.toStringAsFixed(2)} ج.م',
          style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: discount && (value ?? 0) > 0 ? Colors.red : AppTheme.primary),
        ),
      ],
    );
  }

  Widget _paymentOption(IconData icon, String title, String? subtitle, {bool selected = false, bool comingSoon = false}) {
    return Opacity(
      opacity: comingSoon ? 0.6 : 1,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 11.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: selected ? AppTheme.gold : const Color(0xFFEFF2F6), width: selected ? 2.w : 1.w),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(8.r),
              decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.05), shape: BoxShape.circle),
              child: Icon(icon, color: AppTheme.primary, size: 20.sp),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                  if (subtitle != null) Text(subtitle, style: TextStyle(fontSize: 10.5.sp, color: AppTheme.normalGrey)),
                ],
              ),
            ),
            if (comingSoon)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(6.r),
                  border: Border.all(color: Colors.grey.shade300, width: 0.5.w),
                ),
                child: Text('قريبًا', style: TextStyle(fontSize: 10.sp, color: Colors.grey.shade600, fontWeight: FontWeight.bold)),
              )
            else
              Container(
                width: 20.r,
                height: 20.r,
                decoration: BoxDecoration(shape: BoxShape.circle, color: AppTheme.gold),
                child: Icon(Icons.check_rounded, color: Colors.white, size: 12.sp),
              ),
          ],
        ),
      ),
    );
  }
}
