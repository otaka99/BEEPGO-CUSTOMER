import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/model/refund_request.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

class RefundRequestDetailsScreen extends StatefulWidget {
  final int requestId;
  final RefundRequest? initialData;

  const RefundRequestDetailsScreen({
    super.key,
    required this.requestId,
    this.initialData,
  });

  @override
  State<RefundRequestDetailsScreen> createState() => _RefundRequestDetailsScreenState();
}

class _RefundRequestDetailsScreenState extends State<RefundRequestDetailsScreen> {
  final ThisApplicationViewModel _thisAppModel = serviceLocator<ThisApplicationViewModel>();
  RefundRequest? _request;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _request = widget.initialData;
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    setState(() {
      _isLoading = _request == null;
      _errorMessage = null;
    });

    final res = await _thisAppModel.getRefundRequestDetailsEndpoint(widget.requestId);
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      if (res != null) {
        _request = res;
      } else if (_request == null) {
        _errorMessage = 'تعذر تحميل تفاصيل طلب الاسترداد';
      }
    });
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
        return const Color(0xFF1D4ED8);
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

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
    Widget? trailing,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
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
                padding: EdgeInsets.all(7.r),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(icon, color: AppTheme.primary, size: 17.sp),
              ),
              SizedBox(width: 10.w),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              if (trailing != null) ...[
                const Spacer(),
                trailing,
              ],
            ],
          ),
          SizedBox(height: 12.h),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          SizedBox(height: 12.h),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor, bool isBold = false}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.5.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5.sp,
              color: AppTheme.normalGrey,
            ),
          ),
          SizedBox(width: 12.w),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
                color: valueColor ?? const Color(0xFF1E293B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline(BuildContext context, RefundRequest request) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    if (request.isRejected) {
      return Container(
        margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFFCA5A5), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.r),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFEE2E2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.cancel_rounded, color: const Color(0xFFDC2626), size: 24.sp),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        translation(context)?.refundStatusRejected ?? 'تم رفض طلب الاسترداد',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF991B1B),
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        isArabic
                            ? 'نأسف، لم تتم الموافقة على طلب الاسترداد'
                            : 'Refund request was not approved',
                        style: TextStyle(fontSize: 12.sp, color: const Color(0xFFB91C1C)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (request.rejectionReason != null && request.rejectionReason!.trim().isNotEmpty) ...[
              SizedBox(height: 14.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(12.r),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      translation(context)?.rejectionReason ?? 'سبب الرفض:',
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF991B1B),
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      request.rejectionReason!,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: const Color(0xFF450A0A),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }

    final currentStep = request.timelineStep; // 1 to 5

    final stages = [
      translation(context)?.refundStage1 ?? 'تم تقديم الطلب',
      translation(context)?.refundStage2 ?? 'مراجعة خدمة العملاء',
      translation(context)?.refundStage3 ?? 'المراجعة المالية',
      translation(context)?.refundStage4 ?? 'تنفيذ الاسترداد',
      translation(context)?.refundStage5 ?? 'مكتمل',
    ];

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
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
                padding: EdgeInsets.all(7.r),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(Icons.timeline_rounded, color: AppTheme.primary, size: 17.sp),
              ),
              SizedBox(width: 10.w),
              Text(
                translation(context)?.requestTimeline ?? 'مسار الطلب',
                style: TextStyle(
                  fontSize: 14.5.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: stages.length,
            itemBuilder: (context, index) {
              final stageNum = index + 1;
              final isCompleted = stageNum < currentStep || (stageNum == 5 && currentStep == 5);
              final isCurrent = stageNum == currentStep && currentStep != 5;
              final isLast = index == stages.length - 1;

              Color circleBg;
              Color circleFg;
              Color lineColor;

              if (isCompleted) {
                circleBg = const Color(0xFF10B981);
                circleFg = Colors.white;
                lineColor = const Color(0xFF10B981);
              } else if (isCurrent) {
                circleBg = AppTheme.primary;
                circleFg = Colors.white;
                lineColor = const Color(0xFFE2E8F0);
              } else {
                circleBg = const Color(0xFFF1F5F9);
                circleFg = const Color(0xFF94A3B8);
                lineColor = const Color(0xFFE2E8F0);
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 28.r,
                        height: 28.r,
                        decoration: BoxDecoration(
                          color: circleBg,
                          shape: BoxShape.circle,
                          border: isCurrent
                              ? Border.all(color: AppTheme.colorSecondary, width: 2.5)
                              : null,
                        ),
                        child: Center(
                          child: isCompleted
                              ? Icon(Icons.check_rounded, size: 16.sp, color: circleFg)
                              : Text(
                                  "$stageNum",
                                  style: TextStyle(
                                    fontSize: 11.5.sp,
                                    fontWeight: FontWeight.bold,
                                    color: circleFg,
                                  ),
                                ),
                        ),
                      ),
                      if (!isLast)
                        Container(
                          width: 2.w,
                          height: 30.h,
                          color: lineColor,
                        ),
                    ],
                  ),
                  SizedBox(width: 14.w),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: 4.h, bottom: isLast ? 0 : 20.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stages[index],
                            style: TextStyle(
                              fontSize: 13.5.sp,
                              fontWeight: (isCurrent || isCompleted) ? FontWeight.bold : FontWeight.w500,
                              color: isCurrent
                                  ? AppTheme.primary
                                  : (isCompleted ? const Color(0xFF0F172A) : const Color(0xFF94A3B8)),
                            ),
                          ),
                          if (isCurrent) ...[
                            SizedBox(height: 3.h),
                            Text(
                              isArabic ? 'الطلب في هذه المرحلة حالياً' : 'Currently at this stage',
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: AppTheme.colorSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: _request != null
            ? "${translation(context)?.refundRequest ?? 'طلب الاسترداد'} ${_request!.requestCode}"
            : (translation(context)?.refundRequest ?? 'طلب الاسترداد'),
        showBackButton: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null && _request == null
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.r),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline_rounded, size: 48.sp, color: Colors.red),
                        SizedBox(height: 16.h),
                        Text(_errorMessage!, style: TextStyle(fontSize: 14.sp)),
                        SizedBox(height: 16.h),
                        ElevatedButton(
                          onPressed: _fetchDetails,
                          child: Text(isArabic ? 'إعادة المحاولة' : 'Try Again'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchDetails,
                  color: AppTheme.primary,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(top: 8.h, bottom: 28.h),
                    child: Column(
                      children: [
                        // Top Header Card with Request Code and Status
                        Container(
                          margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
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
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    translation(context)?.requestCode ?? 'رقم الطلب',
                                    style: TextStyle(fontSize: 11.5.sp, color: AppTheme.normalGrey),
                                  ),
                                  SizedBox(height: 2.h),
                                  Text(
                                    _request!.requestCode,
                                    style: TextStyle(
                                      fontSize: 18.sp,
                                      fontWeight: FontWeight.w900,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                                decoration: BoxDecoration(
                                  color: _getStatusBgColor(_request!.status),
                                  borderRadius: BorderRadius.circular(20.r),
                                  border: Border.all(
                                    color: _getStatusColor(_request!.status).withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Text(
                                  _getStatusText(context, _request!.status),
                                  style: TextStyle(
                                    color: _getStatusColor(_request!.status),
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Timeline Section
                        _buildTimeline(context, _request!),

                        // Financial Summary Section
                        _buildSectionCard(
                          title: translation(context)?.financialSummary ?? 'الملخص المالي',
                          icon: Icons.account_balance_wallet_outlined,
                          children: [
                            _buildInfoRow(
                              translation(context)?.expectedAmount ?? 'المبلغ المطلوب / المتوقع',
                              "${_request!.requestedAmount.toStringAsFixed(2)} ${isArabic ? 'جنيه' : 'EGP'}",
                              isBold: true,
                            ),
                            if (_request!.approvedAmount != null) ...[
                              _buildInfoRow(
                                translation(context)?.approvedAmount ?? 'القيمة المعتمدة للاسترداد',
                                "${_request!.approvedAmount!.toStringAsFixed(2)} ${isArabic ? 'جنيه' : 'EGP'}",
                                valueColor: const Color(0xFF15803D),
                                isBold: true,
                              ),
                              if (_request!.refundType != null)
                                _buildInfoRow(
                                  translation(context)?.decisionType ?? 'نوع القرار',
                                  _request!.refundType == 'full'
                                      ? (translation(context)?.fullRefund ?? 'استرداد كامل')
                                      : (translation(context)?.partialRefund ?? 'استرداد جزئي'),
                                  valueColor: AppTheme.primary,
                                  isBold: true,
                                ),
                            ] else ...[
                              _buildInfoRow(
                                translation(context)?.approvedAmount ?? 'القيمة المعتمدة',
                                translation(context)?.underReview ?? 'قيد المراجعة',
                                valueColor: const Color(0xFFD97706),
                                isBold: true,
                              ),
                            ],
                            if (_request!.paymentMethodLabel != null)
                              _buildInfoRow(
                                translation(context)?.paymentMethod ?? 'طريقة الاسترداد / الدفع',
                                _request!.paymentMethodLabel!,
                              ),
                            if (_request!.refundedAt != null)
                              _buildInfoRow(
                                isArabic ? 'تاريخ تنفيذ الاسترداد' : 'Refund Date',
                                _request!.refundedAt!,
                              ),
                          ],
                        ),

                        // Booking Summary Section
                        _buildSectionCard(
                          title: translation(context)?.bookingReview ?? 'بيانات الحجز',
                          icon: Icons.confirmation_number_outlined,
                          children: [
                            if (_request!.bookingRef != null)
                              _buildInfoRow(
                                isArabic ? 'رقم الحجز' : 'Booking Ref',
                                _request!.bookingRef!,
                              ),
                            if (_request!.routeName != null)
                              _buildInfoRow(
                                isArabic ? 'المسار' : 'Route',
                                _request!.routeName!,
                              ),
                            if (_request!.tripDate != null)
                              _buildInfoRow(
                                isArabic ? 'تاريخ الرحلة' : 'Trip Date',
                                _request!.tripDate!,
                              ),
                            if (_request!.seats.isNotEmpty) ...[
                              SizedBox(height: 8.h),
                              Text(
                                translation(context)?.bookedSeats ?? 'المقاعد المشمولة في الحجز',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primary,
                                ),
                              ),
                              SizedBox(height: 6.h),
                              Wrap(
                                spacing: 8.w,
                                runSpacing: 6.h,
                                children: _request!.seats.map((seat) {
                                  return Container(
                                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(8.r),
                                      border: Border.all(color: const Color(0xFFCBD5E1)),
                                    ),
                                    child: Text(
                                      "${isArabic ? 'مقعد' : 'Seat'} ${seat.seatNumber ?? '—'} (${seat.paidAmount.toStringAsFixed(0)} ${isArabic ? 'ج' : 'EGP'})",
                                      style: TextStyle(
                                        fontSize: 11.5.sp,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF334155),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ],
                        ),

                        // Request Reason Section
                        if (_request!.reason != null && _request!.reason!.trim().isNotEmpty)
                          _buildSectionCard(
                            title: translation(context)?.refundReason ?? 'سبب طلب الاسترداد',
                            icon: Icons.description_outlined,
                            children: [
                              Text(
                                _request!.reason!,
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  color: const Color(0xFF334155),
                                  height: 1.5,
                                ),
                              ),
                              SizedBox(height: 8.h),
                              if (_request!.submittedAt != null)
                                Text(
                                  "${isArabic ? 'تاريخ التقديم: ' : 'Submitted: '}${_request!.submittedAt!}",
                                  style: TextStyle(fontSize: 11.5.sp, color: AppTheme.normalGrey),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
