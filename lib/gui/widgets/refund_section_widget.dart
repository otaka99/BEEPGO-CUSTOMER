import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/refund_request_details_screen.dart';
import 'package:beepgo_customer/gui/screens/refund_request_wizard_screen.dart';
import 'package:beepgo_customer/model/refund_request.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

class RefundSectionWidget extends StatefulWidget {
  final Reservation reservation;

  /// True while the booking is still active & cancellable. In that state the refund
  /// CTA is hidden (Cancellation must happen first); only an existing request is shown.
  final bool bookingActive;

  /// Notifies the parent whether an ACTIVE RefundRequest exists (used to hide "إلغاء الرحلة").
  final ValueChanged<bool>? onActiveRequestChanged;

  const RefundSectionWidget({
    super.key,
    required this.reservation,
    this.bookingActive = false,
    this.onActiveRequestChanged,
  });

  @override
  State<RefundSectionWidget> createState() => _RefundSectionWidgetState();
}

class _RefundSectionWidgetState extends State<RefundSectionWidget> {
  final ThisApplicationViewModel _thisAppModel = serviceLocator<ThisApplicationViewModel>();
  RefundEligibility? _eligibility;
  RefundRequest? _existingRequest;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  dynamic get _bookingId => widget.reservation.bookingGroupId ??
      (widget.reservation.ticketNumber != null && widget.reservation.ticketNumber!.isNotEmpty
          ? widget.reservation.ticketNumber
          : widget.reservation.id);

  Future<void> _checkStatus() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    // 1. Always refresh the customer's refund requests (avoid stale cache after submit/cancel)
    await _thisAppModel.getRefundRequestsEndpoint(forceRefresh: true);

    // 2. Backend-authoritative eligibility (sequential flow + duplicate guard live in backend)
    final elig = await _thisAppModel.checkRefundEligibility(_bookingId);

    if (!mounted) return;
    final match = _findMatchingRequest();
    setState(() {
      _eligibility = elig;
      _existingRequest = match;
      _isLoading = false;
    });
    widget.onActiveRequestChanged?.call(match != null && match.isActive);
  }

  /// Exact booking-ref match (backend format: "GRP-" + first 8 chars of group id, or "BKG-%06d").
  /// Prefers an active request, then a completed one.
  RefundRequest? _findMatchingRequest() {
    final String? grp = widget.reservation.bookingGroupId;
    final String? grpRef = (grp != null && grp.isNotEmpty)
        ? 'GRP-${grp.length >= 8 ? grp.substring(0, 8) : grp}'
        : null;
    final String bkgRef = 'BKG-${widget.reservation.id.toString().padLeft(6, '0')}';

    final matches = _thisAppModel.refundRequests.where((r) {
      final ref = r.bookingRef;
      if (ref == null) return false;
      return (grpRef != null && ref == grpRef) || ref == bkgRef;
    }).toList();

    for (final r in matches) {
      if (r.isActive) return r;
    }
    for (final r in matches) {
      if (r.isCompleted) return r;
    }
    return null;
  }

  String _getStatusText(BuildContext context, String status) {
    switch (status) {
      case RefundRequest.statusSubmitted:
        return translation(context)?.refundStatusSubmitted ?? 'تم تقديم الطلب';
      case RefundRequest.statusCustomerServiceReview:
        return translation(context)?.refundStatusCsReview ?? 'قيد مراجعة خدمة العملاء';
      case RefundRequest.statusSentToFinance:
        return translation(context)?.refundStatusSentToFinance ?? 'قيد المراجعة المالية';
      case RefundRequest.statusFinanceApproved:
        return translation(context)?.refundStatusFinanceApproved ?? 'تمت الموافقة على الاسترداد';
      case RefundRequest.statusFinanceRejected:
      case RefundRequest.statusRejectedByCustomerService:
        return translation(context)?.refundStatusRejected ?? 'تم رفض طلب الاسترداد';
      case RefundRequest.statusRefunded:
        return translation(context)?.refundStatusRefunded ?? 'تم تنفيذ الاسترداد';
      case RefundRequest.statusCustomerNotified:
        return translation(context)?.refundStatusCustomerNotified ?? 'مكتمل';
      default:
        return status;
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case RefundRequest.statusSubmitted:
        return const Color(0xFFC2410C);
      case RefundRequest.statusCustomerServiceReview:
        return const Color(0xFF082C69);
      case RefundRequest.statusSentToFinance:
        return const Color(0xFF4338CA);
      case RefundRequest.statusFinanceApproved:
        return const Color(0xFF0F766E);
      case RefundRequest.statusFinanceRejected:
      case RefundRequest.statusRejectedByCustomerService:
        return const Color(0xFFB91C1C);
      case RefundRequest.statusRefunded:
        return const Color(0xFF15803D);
      case RefundRequest.statusCustomerNotified:
        return const Color(0xFF047857);
      default:
        return AppTheme.primary;
    }
  }

  Color _getStatusBgColor(String status) {
    switch (status) {
      case RefundRequest.statusSubmitted:
        return const Color(0xFFFFF7ED);
      case RefundRequest.statusCustomerServiceReview:
        return const Color(0xFFEFF6FF);
      case RefundRequest.statusSentToFinance:
        return const Color(0xFFEEF2FF);
      case RefundRequest.statusFinanceApproved:
        return const Color(0xFFF0FDFA);
      case RefundRequest.statusFinanceRejected:
      case RefundRequest.statusRejectedByCustomerService:
        return const Color(0xFFFEF2F2);
      case RefundRequest.statusRefunded:
        return const Color(0xFFF0FDF4);
      case RefundRequest.statusCustomerNotified:
        return const Color(0xFFECFDF5);
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  // Backend constants: RefundRequest::PAYMENT_WALLET = 0, PAYMENT_CASH = 1, PAYMENT_PASS = 2
  String _formatPaymentMethod(int? method, bool isArabic) {
    switch (method) {
      case 0:
        return isArabic ? 'محفظة بيب جو' : 'BeepGo Wallet';
      case 1:
        return isArabic ? 'نقدي' : 'Cash';
      case 2:
        return isArabic ? 'رصيد اشتراك' : 'Route Pass';
      default:
        return isArabic ? 'دفع إلكتروني' : 'Electronic';
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    // STATE 1 (active booking): nothing to show while checking for a pre-existing request.
    if (_isLoading && widget.bookingActive) {
      return const SizedBox.shrink();
    }

    if (_isLoading) {
      return Container(
        margin: EdgeInsets.symmetric(vertical: 8.h),
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 18.r,
              height: 18.r,
              child: const CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12.w),
            Text(
              isArabic ? 'جاري التحقق من إمكانية الاسترداد...' : 'Checking refund eligibility...',
              style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
            ),
          ],
        ),
      );
    }

    // STATE B: Active Request exists for this booking
    if (_existingRequest != null && _existingRequest!.isActive) {
      return Container(
        margin: EdgeInsets.symmetric(vertical: 8.h),
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: Row(
                  children: [
                    Icon(Icons.hourglass_top_rounded, color: const Color(0xFFD97706), size: 20.sp),
                    SizedBox(width: 8.w),
                    Flexible(child: Text(
                      translation(context)?.refundRequestUnderReview ??
                          (isArabic ? 'طلب الاسترداد قيد المتابعة' : 'Refund Request in Progress'),
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF92400E),
                      ),
                    )),
                  ],
                )),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: _getStatusBgColor(_existingRequest!.status),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: _getStatusColor(_existingRequest!.status).withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    _getStatusText(context, _existingRequest!.status),
                    style: TextStyle(
                      color: _getStatusColor(_existingRequest!.status),
                      fontSize: 11.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            Text(
              "${translation(context)?.requestCode ?? (isArabic ? 'كود الطلب' : 'Request Code')}: ${_existingRequest!.requestCode}",
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF78350F),
              ),
            ),
            SizedBox(height: 12.h),
            SizedBox(
              width: double.infinity,
              height: 42.h,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => RefundRequestDetailsScreen(
                        requestId: _existingRequest!.id,
                        initialData: _existingRequest,
                      ),
                    ),
                  );
                },
                icon: Icon(Icons.arrow_forward_rounded, size: 16.sp, color: Colors.white),
                label: Text(
                  isArabic ? 'متابعة طلب الاسترداد' : 'Track Refund Request',
                  style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.gold,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // STATE C: Completed Refund exists
    if (_existingRequest != null && _existingRequest!.isCompleted) {
      return Container(
        margin: EdgeInsets.symmetric(vertical: 8.h),
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFF86EFAC), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle_outline_rounded, color: const Color(0xFF16A34A), size: 20.sp),
                SizedBox(width: 8.w),
                Flexible(child: Text(
                  translation(context)?.refundCompleted ?? (isArabic ? 'تم تنفيذ الاسترداد' : 'Refund Completed'),
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF166534),
                  ),
                )),
              ],
            ),
            SizedBox(height: 8.h),
            if (_existingRequest!.approvedAmount != null)
              Text(
                "${isArabic ? 'المبلغ المسترد: ' : 'Refunded Amount: '}${_existingRequest!.approvedAmount!.toStringAsFixed(2)} ${isArabic ? 'جنيه' : 'EGP'}",
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF15803D),
                ),
              ),
            if (_existingRequest!.refundedAt != null)
              Padding(
                padding: EdgeInsets.only(top: 4.h),
                child: Text(
                  "${isArabic ? 'تاريخ التنفيذ: ' : 'Date: '}${_existingRequest!.refundedAt!}",
                  style: TextStyle(fontSize: 11.5.sp, color: AppTheme.normalGrey),
                ),
              ),
            SizedBox(height: 12.h),
            SizedBox(
              width: double.infinity,
              height: 42.h,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => RefundRequestDetailsScreen(
                        requestId: _existingRequest!.id,
                        initialData: _existingRequest,
                      ),
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF16A34A)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
                child: Text(
                  translation(context)?.viewRefundDetails ??
                      (isArabic ? 'عرض تفاصيل الاسترداد' : 'View Refund Details'),
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF166534),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // STATE 1: Active / cancellable booking with no existing request -> no refund UI at all.
    // The customer must cancel first ("إلغاء الرحلة"); backend also enforces this.
    if (widget.bookingActive) {
      return const SizedBox.shrink();
    }

    // STATE 3: Cancelled (or otherwise finished) + backend says refundable -> "طلب استرداد"
    if (_eligibility != null && _eligibility!.isEligible) {
      final isCash = (_eligibility!.paymentMethod ?? widget.reservation.paymentMethod) == 1;
      final isPass = (_eligibility!.paymentMethod ?? widget.reservation.paymentMethod) == 2;

      return Container(
        margin: EdgeInsets.symmetric(vertical: 8.h),
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(6.r),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Icon(Icons.assignment_return_outlined, color: AppTheme.primary, size: 18.sp),
                ),
                SizedBox(width: 8.w),
                Text(
                  translation(context)?.refund ?? (isArabic ? 'الاسترداد' : 'Refund'),
                  style: TextStyle(
                    fontSize: 14.5.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.5.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: Text(
                    translation(context)?.eligibleForRefund ??
                        (isArabic ? 'مؤهل لطلب الاسترداد' : 'Eligible for Refund'),
                    style: TextStyle(
                      color: const Color(0xFF16A34A),
                      fontSize: 11.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),

            // Financial details if returned
            if (!isCash && !isPass && _eligibility!.maxRefundableAmount > 0) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: Text(
                    translation(context)?.maxExpectedRefundAmount ??
                        (isArabic ? 'المبلغ المتوقع للاسترداد' : 'Expected Refund Amount'),
                    style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
                  )),
                  Text(
                    "${_eligibility!.maxRefundableAmount.toStringAsFixed(2)} ${isArabic ? 'جنيه' : 'EGP'}",
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF15803D),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 6.h),
            ],

            if (isPass) ...[
              Container(
                padding: EdgeInsets.all(10.r),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  translation(context)?.passRefundNotice ??
                      (isArabic
                          ? 'سيتم إعادة الرحلة إلى رصيد اشتراكك بعد اعتماد الطلب.'
                          : 'The trip will be restored to your subscription quota after approval.'),
                  style: TextStyle(fontSize: 11.5.sp, color: const Color(0xFF334155)),
                ),
              ),
              SizedBox(height: 8.h),
            ],

            if (isCash && _eligibility!.maxRefundableAmount <= 0) ...[
              Container(
                padding: EdgeInsets.all(10.r),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  translation(context)?.cashRefundNotice ??
                      (isArabic
                          ? 'لم يتم تحصيل مبلغ نقدي لهذا الحجز، لذلك لا توجد قيمة مالية لإعادتها.'
                          : 'No cash was collected for this booking, so there is no monetary refund amount.'),
                  style: TextStyle(fontSize: 11.5.sp, color: const Color(0xFF92400E)),
                ),
              ),
              SizedBox(height: 8.h),
            ],

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  translation(context)?.paymentMethod ?? (isArabic ? 'طريقة الدفع' : 'Payment Method'),
                  style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
                ),
                Text(
                  _formatPaymentMethod(
                    _eligibility!.paymentMethod ?? widget.reservation.paymentMethod,
                    isArabic,
                  ),
                  style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)),
                ),
              ],
            ),

            SizedBox(height: 14.h),

            // Primary CTA: طلب استرداد
            SizedBox(
              width: double.infinity,
              height: 46.h,
              child: ElevatedButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => RefundRequestWizardScreen(
                        reservation: widget.reservation,
                        eligibility: _eligibility!,
                      ),
                    ),
                  );
                  _checkStatus();
                },
                icon: Icon(Icons.assignment_return_outlined, size: 18.sp, color: Colors.white),
                label: Text(
                  translation(context)?.requestRefund ?? (isArabic ? 'طلب استرداد' : 'Request Refund'),
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.gold,
          foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // STATE D: Ineligible for Refund
    return Container(
      margin: EdgeInsets.symmetric(vertical: 8.h),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: const Color(0xFF94A3B8), size: 18.sp),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  translation(context)?.notEligibleForRefund ??
                      (isArabic ? 'غير مؤهل للاسترداد حالياً' : 'Not Eligible for Refund'),
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF475569),
                  ),
                ),
                if (_eligibility?.reason != null && _eligibility!.reason!.trim().isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Text(
                    _eligibility!.reason!,
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      color: const Color(0xFF64748B),
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
