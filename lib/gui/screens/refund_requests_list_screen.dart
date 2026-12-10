import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/model/refund_request.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'refund_request_details_screen.dart';

class RefundRequestsListScreen extends StatefulWidget {
  const RefundRequestsListScreen({super.key});

  @override
  State<RefundRequestsListScreen> createState() => _RefundRequestsListScreenState();
}

class _RefundRequestsListScreenState extends State<RefundRequestsListScreen> {
  final ThisApplicationViewModel _thisAppModel = serviceLocator<ThisApplicationViewModel>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _thisAppModel.getRefundRequestsEndpoint(forceRefresh: true);
    });
  }

  Future<void> _refresh() async {
    await _thisAppModel.getRefundRequestsEndpoint(forceRefresh: true);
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

  Widget _buildStatusChip(BuildContext context, String status) {
    final fg = _getStatusColor(status);
    final bg = _getStatusBgColor(status);
    final text = _getStatusText(context, status);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 11.5.sp,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildRequestCard(BuildContext context, RefundRequest request) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(16.r),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => RefundRequestDetailsScreen(requestId: request.id),
              ),
            );
          },
          child: Padding(
            padding: EdgeInsets.all(16.r),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: Code + Status Badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(8.r),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Icon(
                            Icons.receipt_long_rounded,
                            color: AppTheme.primary,
                            size: 18.sp,
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Text(
                          request.requestCode,
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                    _buildStatusChip(context, request.status),
                  ],
                ),
                SizedBox(height: 12.h),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                SizedBox(height: 10.h),

                // Booking ref & route
                if (request.bookingRef != null)
                  Padding(
                    padding: EdgeInsets.only(bottom: 6.h),
                    child: Row(
                      children: [
                        Icon(Icons.confirmation_number_outlined, size: 14.sp, color: AppTheme.normalGrey),
                        SizedBox(width: 6.w),
                        Text(
                          "${isArabic ? 'رقم الحجز' : 'Booking Ref'}: ",
                          style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
                        ),
                        Text(
                          request.bookingRef!,
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1E293B),
                          ),
                        ),
                      ],
                    ),
                  ),

                if (request.routeName != null && request.routeName!.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(bottom: 6.h),
                    child: Row(
                      children: [
                        Icon(Icons.alt_route_rounded, size: 14.sp, color: AppTheme.normalGrey),
                        SizedBox(width: 6.w),
                        Expanded(
                          child: Text(
                            request.routeName!,
                            style: TextStyle(
                              fontSize: 12.5.sp,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF334155),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Financial information
                SizedBox(height: 4.h),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            translation(context)?.expectedAmount ?? 'المبلغ المتوقع',
                            style: TextStyle(fontSize: 10.5.sp, color: AppTheme.normalGrey),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            "${request.requestedAmount.toStringAsFixed(2)} ${isArabic ? 'جنيه' : 'EGP'}",
                            style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primary,
                            ),
                          ),
                        ],
                      ),
                      if (request.approvedAmount != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              translation(context)?.approvedAmount ?? 'المبلغ المعتمد',
                              style: TextStyle(fontSize: 10.5.sp, color: const Color(0xFF15803D)),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              "${request.approvedAmount!.toStringAsFixed(2)} ${isArabic ? 'جنيه' : 'EGP'}",
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF15803D),
                              ),
                            ),
                          ],
                        )
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              translation(context)?.approvedAmount ?? 'المبلغ المعتمد',
                              style: TextStyle(fontSize: 10.5.sp, color: AppTheme.normalGrey),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              translation(context)?.underReview ?? 'قيد المراجعة',
                              style: TextStyle(
                                fontSize: 11.5.sp,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFD97706),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),

                SizedBox(height: 10.h),
                // Footer: Date + Chevron
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (request.submittedAt != null)
                      Text(
                        request.submittedAt!,
                        style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                      )
                    else
                      const SizedBox.shrink(),
                    Row(
                      children: [
                        Text(
                          isArabic ? 'التفاصيل' : 'Details',
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primary,
                          ),
                        ),
                        SizedBox(width: 4.w),
                        Icon(
                          isArabic ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                          size: 18.sp,
                          color: AppTheme.colorSecondary,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(32.r),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(height: 60.h),
              Container(
                padding: EdgeInsets.all(28.r),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.assignment_return_outlined,
                  size: 64.sp,
                  color: AppTheme.primary.withValues(alpha: 0.4),
                ),
              ),
              SizedBox(height: 24.h),
              Text(
                translation(context)?.noRefundRequestsYet ?? 'لا توجد طلبات استرداد حتى الآن',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8.h),
              Text(
                translation(context)?.refundSubmittedSuccessMsg ??
                    'يمكنك تقديم طلب استرداد من صفحة تفاصيل الحجز المؤهل.',
                style: TextStyle(
                  fontSize: 13.sp,
                  color: AppTheme.normalGrey,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, model, child) {
        return Scaffold(
          backgroundColor: AppTheme.backgroundColor,
          appBar: BeepGoAppHeader(
            title: translation(context)?.refundRequests ?? 'طلبات الاسترداد',
            showBackButton: true,
          ),
          body: RefreshIndicator(
            onRefresh: _refresh,
            color: AppTheme.primary,
            child: Builder(
              builder: (context) {
                final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
                if (model.refundRequestsLoadingState.inLoading() && model.refundRequests.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (model.refundRequestsLoadingState.loadError != null && model.refundRequests.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.r),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.wifi_off_rounded, size: 48.sp, color: Colors.grey),
                          SizedBox(height: 16.h),
                          Text(
                            model.refundRequestsLoadingState.error ??
                                (isArabic ? 'تعذر الاتصال بالخادم' : 'Server connection failed'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14.sp, color: AppTheme.primary),
                          ),
                          SizedBox(height: 16.h),
                          ElevatedButton(
                            onPressed: _refresh,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.gold,
          foregroundColor: AppTheme.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                            ),
                            child: Text(
                              isArabic ? 'إعادة المحاولة' : 'Try Again',
                              style: const TextStyle(color: AppTheme.primary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (model.refundRequests.isEmpty) {
                  return _buildEmptyState(context);
                }

                return ListView.builder(
                  padding: EdgeInsets.only(top: 8.h, bottom: 24.h),
                  itemCount: model.refundRequests.length,
                  itemBuilder: (context, index) {
                    return _buildRequestCard(context, model.refundRequests[index]);
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }
}
