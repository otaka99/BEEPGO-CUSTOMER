import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' hide TextDirection;

/// A-11: refund of the unused part of a subscription. Shows the latest request's status
/// (review → finance → paid to the wallet) or lets the customer ask for one.
class SubscriptionRefundCard extends StatefulWidget {
  final WaitlistApi api;
  final String passId;

  const SubscriptionRefundCard({super.key, required this.api, required this.passId});

  @override
  State<SubscriptionRefundCard> createState() => _SubscriptionRefundCardState();
}

class _SubscriptionRefundCardState extends State<SubscriptionRefundCard> {
  Map<String, dynamic>? _data;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await widget.api.passRefund(widget.passId);
      if (mounted) setState(() => _data = d);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  String _money(num v, bool ar) {
    final s = NumberFormat('#,##0.00', 'en').format(v);
    return ar ? '$s جنيه' : 'EGP $s';
  }

  Future<void> _ask(bool ar) async {
    final controller = TextEditingController();
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24.r))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, MediaQuery.of(ctx).viewInsets.bottom + 16.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(ar ? 'طلب استرداد الاشتراك' : 'Refund this subscription',
                style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
            SizedBox(height: 6.h),
            Text(
              ar
                  ? 'تتم مراجعة الطلب من خدمة العملاء ثم المالية، وعند الموافقة يُضاف المبلغ لرصيدك ويتوقف الاشتراك.'
                  : 'Customer service then finance review it. If approved, the amount goes to your balance and the subscription stops.',
              style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey, height: 1.4),
            ),
            SizedBox(height: 12.h),
            TextField(
              controller: controller,
              maxLines: 3,
              maxLength: 1000,
              decoration: InputDecoration(
                hintText: ar ? 'سبب طلب الاسترداد' : 'Reason for the refund',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
              ),
            ),
            SizedBox(height: 8.h),
            SizedBox(
              height: 50.h,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.gold,
                  foregroundColor: AppTheme.primary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                ),
                child: Text(ar ? 'إرسال الطلب' : 'Send request', style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
    if (reason == null) return;
    if (reason.length < 3) {
      InAppBanner.show(title: ar ? 'اكتب سبب الطلب.' : 'Please write a reason.', type: InAppBannerType.info);
      return;
    }
    try {
      await widget.api.requestPassRefund(widget.passId, reason);
      InAppBanner.show(
        title: ar ? 'تم إرسال طلب الاسترداد وهو قيد المراجعة.' : 'Refund request sent for review.',
        type: InAppBannerType.success,
      );
      _load();
    } catch (e) {
      InAppBanner.show(title: Tools.friendlyError(e), type: InAppBannerType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    if (_failed || _data == null) return const SizedBox.shrink();
    final req = _data!['request'] as Map?;
    final canRequest = _data!['can_request'] == true;
    final refundable = num.tryParse('${_data!['refundable_amount']}') ?? 0;
    if (req == null && !canRequest) return const SizedBox.shrink();

    final status = '${req?['status'] ?? ''}';
    final done = status == 'refunded' || status == 'customer_notified';
    final rejected = status == 'finance_rejected' || status == 'rejected_by_customer_service';
    final Color chipBg = done ? const Color(0xFFEAF7EF) : (rejected ? const Color(0xFFFDECEC) : const Color(0xFFFFF6E5));
    final Color chipFg = done ? const Color(0xFF15803D) : (rejected ? const Color(0xFFB91C1C) : const Color(0xFF92400E));

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18.r)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.assignment_return_rounded, color: AppTheme.primary, size: 20.sp),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(ar ? 'استرداد الاشتراك' : 'Subscription refund',
                    style: TextStyle(fontSize: 14.5.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
              ),
              if (req != null)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
                  decoration: BoxDecoration(color: chipBg, borderRadius: BorderRadius.circular(20.r)),
                  child: Text('${req['status_label']}',
                      style: TextStyle(fontSize: 11.5.sp, fontWeight: FontWeight.w800, color: chipFg)),
                ),
            ],
          ),
          SizedBox(height: 10.h),
          if (req != null) ...[
            Text('${ar ? 'رقم الطلب' : 'Request'}: ${req['request_code']}',
                style: TextStyle(fontSize: 12.5.sp, color: AppTheme.darkGrey)),
            Text(
              '${ar ? 'المبلغ المطلوب' : 'Requested'}: ${_money(num.tryParse('${req['requested_amount']}') ?? 0, ar)}'
              '${req['approved_amount'] != null ? '  ·  ${ar ? 'المعتمد' : 'Approved'}: ${_money(num.tryParse('${req['approved_amount']}') ?? 0, ar)}' : ''}',
              style: TextStyle(fontSize: 12.5.sp, color: AppTheme.darkGrey),
            ),
            if (rejected && (req['rejection_reason'] ?? '').toString().isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: 4.h),
                child: Text('${ar ? 'السبب' : 'Reason'}: ${req['rejection_reason']}',
                    style: TextStyle(fontSize: 12.sp, color: const Color(0xFFB91C1C))),
              ),
            if (done)
              Padding(
                padding: EdgeInsets.only(top: 4.h),
                child: Text(ar ? 'تمت إضافة المبلغ لرصيدك.' : 'The amount was added to your balance.',
                    style: TextStyle(fontSize: 12.sp, color: const Color(0xFF15803D))),
              ),
          ],
          if (canRequest) ...[
            if (req != null) SizedBox(height: 10.h),
            Text(
              ar
                  ? 'قيمة الرحلات غير المستخدمة: ${_money(refundable, ar)}'
                  : 'Unused rides value: ${_money(refundable, ar)}',
              style: TextStyle(fontSize: 12.5.sp, color: AppTheme.normalGrey),
            ),
            SizedBox(height: 10.h),
            OutlinedButton.icon(
              onPressed: () => _ask(ar),
              icon: Icon(Icons.assignment_return_outlined, size: 18.sp, color: AppTheme.primary),
              label: Text(ar ? 'طلب استرداد' : 'Request a refund',
                  style: TextStyle(color: AppTheme.primary, fontSize: 13.5.sp, fontWeight: FontWeight.w800)),
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 11.h),
                side: const BorderSide(color: AppTheme.gold, width: 1.4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
