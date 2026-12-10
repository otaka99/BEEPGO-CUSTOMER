import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/widgets/subscription_alerts_card.dart';
import 'package:beepgo_customer/gui/widgets/subscription_refund_card.dart';
import 'package:beepgo_customer/gui/screens/support/support_home_screen.dart';
import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/gui/widgets/time_change_sheet.dart';
import 'package:beepgo_customer/gui/screens/round_trip_pass_booking_screen.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/gui/widgets/subscription_allowance_breakdown.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'subscription_selection.dart';

class RegularSubscriptionPassScreen extends StatefulWidget {
  final SubscriptionSelectionState? state;
  final String? endDateStr;
  final SubscriptionPass? pass;

  const RegularSubscriptionPassScreen({
    super.key,
    this.state,
    this.endDateStr,
    this.pass,
  });

  @override
  State<RegularSubscriptionPassScreen> createState() => _RegularSubscriptionPassScreenState();
}

class _RegularSubscriptionPassScreenState extends State<RegularSubscriptionPassScreen> {
  SubscriptionPass? _currentPass;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _currentPass = widget.pass;
    if (_currentPass != null && _currentPass!.id.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _refreshPassDetails(silent: true);
      });
    }
  }

  Future<void> _refreshPassDetails({bool silent = false}) async {
    final passId = _currentPass?.id ?? widget.pass?.id;
    if (passId == null || passId.isEmpty) return;

    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    final token = vm.apiToken;
    if (token == null || token.isEmpty) return;

    if (!silent) {
      setState(() => _isRefreshing = true);
    }

    try {
      final updatedPass = await serviceLocator<AllApis>().getSubscriptionPassDetails(token, passId);
      if (mounted) {
        setState(() {
          _currentPass = updatedPass;
          _isRefreshing = false;
        });
      }
    } catch (_) {
      if (mounted && !silent) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _copyToClipboard(String text, String successMsg) {
    if (text.isEmpty || text == '—') return;
    Clipboard.setData(ClipboardData(text: text));
    InAppBanner.show(title: successMsg, type: InAppBannerType.success);
  }

  String _formatDate(String? rawDate, String locale) {
    if (rawDate == null || rawDate.trim().isEmpty) return '—';
    try {
      final parsed = DateTime.parse(rawDate);
      return Tools.toLatinDigits(DateFormat('d MMM yyyy', locale).format(parsed));
    } catch (_) {
      return rawDate;
    }
  }

  String _formatTime(String? rawTime, String locale) {
    if (rawTime == null || rawTime.trim().isEmpty) return '—';
    final localized = Tools.formatTimeLocalized(rawTime, locale);
    final formatted = Tools.formatEstimatedTime(localized);
    return "~$formatted";
  }

  String _formatCurrency(double? amount, BuildContext context, String locale) {
    if (amount == null) return '—';
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    return Tools.formatPrice(vm, amount, locale) ?? '$amount ${locale == 'ar' ? 'ج.م' : 'EGP'}';
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final locale = Localizations.localeOf(context).languageCode;

    final pass = _currentPass ?? widget.pass;
    final state = widget.state;

    // Derived fields with safe fallbacks
    final passCode = pass?.passCode ?? (state != null ? 'PENDING' : '—');
    final status = (pass?.status ?? 'active').toLowerCase();
    final isExpired = pass?.isExpired ?? (status == 'expired');
    final isUnpaid = status == 'unpaid';
    final isActive = !isExpired && !isUnpaid && (status == 'active');

    // Route & Stops (primary title from Route Making configuration)
    final passRouteTitle = pass?.primaryRouteTitle() ?? '';
    final stateRouteTitle = state?.selectedRoute.primaryRouteTitle() ?? '';
    final routeName = passRouteTitle.isNotEmpty
        ? getLocalizedValue(context, passRouteTitle)
        : (stateRouteTitle.isNotEmpty
            ? getLocalizedValue(context, stateRouteTitle)
            : (state?.selectedRoute.from != null && state!.selectedRoute.from.isNotEmpty
                ? "${state.selectedRoute.from} ${isRtl ? '←' : '→'} ${state.selectedRoute.to}"
                : ""));
    final fromStop = pass?.fromStop.isNotEmpty == true
        ? pass!.fromStop
        : (state?.fromPlace?.name ?? state?.selectedRoute.from ?? '—');
    final toStop = pass?.toStop.isNotEmpty == true
        ? pass!.toStop
        : (state?.toPlace?.name ?? state?.selectedRoute.to ?? '—');

    // Plan & Duration
    final planName = pass != null
        ? pass.getLocalizedPlanName(locale)
        : (state != null ? getLocalizedValue(context, state.selectedPlan.name) : '—');

    final periodType = pass?.periodType;
    final durationDays = pass?.durationDays ?? state?.selectedPlan.durationDays;
    String durationLabel = '';
    if (durationDays != null && durationDays > 0) {
      durationLabel = isRtl ? "$durationDays يوم" : "$durationDays Days";
    } else if (periodType != null && periodType.isNotEmpty) {
      if (periodType.toLowerCase() == 'monthly') {
        durationLabel = isRtl ? "شهري (30 يوم)" : "Monthly (30 Days)";
      } else if (periodType.toLowerCase() == 'weekly') {
        durationLabel = isRtl ? "أسبوعي (7 أيام)" : "Weekly (7 Days)";
      } else {
        durationLabel = periodType;
      }
    }

    // Schedule / Times (Store only real scheduled departure)
    final departureTime = pass?.tripFirstStopTime ?? pass?.selectedTime ?? state?.selectedTime;
    final arrivalTime = pass?.tripLastStopTime;

    // Dates & Validity
    final startDateRaw = pass?.startDate ?? (state != null ? DateFormat('yyyy-MM-dd').format(state.startDate) : null);
    final expiryDateRaw = pass?.expiryDate ?? widget.endDateStr;

    final formattedStartDate = _formatDate(startDateRaw, locale);
    final formattedExpiryDate = _formatDate(expiryDateRaw, locale);

    final remainingDays = pass?.remainingDays;
    // left = total − completed (booked rides still count as left); confirmed = booked, not taken yet
    final remainingRides = pass?.ridesLeftToTake;
    final confirmedRides = pass?.confirmedRides ?? 0;
    final cancelledRides = pass?.companyCancelledTrips ?? 0;
    final ridesUsed = pass?.ridesUsed ?? 0;
    final ridesLimit = pass?.ridesLimit ?? state?.selectedPlan.ridesLimit ?? state?.selectedPlan.totalRides;

    // Pricing
    final totalPrice = pass?.totalPrice ?? (state?.selectedPlan.price);
    final singleRideFare = pass?.singleRideFare;
    final discountPercent = pass?.discountPercent;
    final paymentStatus = pass?.paymentStatus ?? (isActive ? 'paid' : status);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            isRtl ? Icons.arrow_forward_ios_rounded : Icons.arrow_back_ios_rounded,
            color: AppTheme.primary,
            size: 18.sp,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          translation(context)?.passDetails ?? (isRtl ? "تفاصيل الاشتراك" : "Pass Details"),
          style: TextStyle(
            color: AppTheme.primary,
            fontSize: 17.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          if (pass?.id != null && pass!.id.isNotEmpty)
            IconButton(
              icon: _isRefreshing
                  ? SizedBox(
                      width: 16.w,
                      height: 16.h,
                      child: const CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary),
                    )
                  : Icon(Icons.refresh_rounded, color: AppTheme.primary, size: 22.sp),
              tooltip: isRtl ? "تحديث" : "Refresh",
              onPressed: _isRefreshing ? null : () => _refreshPassDetails(silent: false),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _refreshPassDetails(silent: false),
        color: AppTheme.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── 1. Top Hero / Pass Summary Card ───────────────────────────
              _buildHeroPassCard(
                context: context,
                isRtl: isRtl,
                locale: locale,
                passCode: passCode,
                status: status,
                isActive: isActive,
                isExpired: isExpired,
                isUnpaid: isUnpaid,
                isRoundTrip: pass?.isRoundTrip == true,
                routeName: routeName,
                fromStop: fromStop,
                toStop: toStop,
                planName: planName,
                remainingRides: remainingRides,
                remainingDays: remainingDays,
                ridesLimit: ridesLimit,
              ),

              SizedBox(height: 14.h),

              // ── 2. Route & Stops Section ───────────────────────────────────
              _buildSectionCard(
                title: isRtl ? "مسار الرحلة والمحطات" : "Route & Stops",
                icon: Icons.alt_route_rounded,
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (routeName.isNotEmpty) ...[
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.directions_bus_filled_rounded, size: 14.sp, color: AppTheme.primary),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Text(
                                routeName,
                                style: TextStyle(
                                  color: AppTheme.primary,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 12.h),
                    ],

                    // Vertical Stops Timeline
                    _buildStopTimelineRow(
                      isStart: true,
                      stopTypeLabel: isRtl ? "نقطة الركوب" : "Pickup Stop",
                      stopName: fromStop,
                      indicatorColor: const Color(0xFF10B981),
                      icon: Icons.radio_button_checked_rounded,
                      extraTime: departureTime != null && departureTime.isNotEmpty
                          ? _formatTime(departureTime, locale)
                          : null,
                    ),

                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: isRtl ? 0 : 0),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 24.w,
                            child: Center(
                              child: Container(
                                width: 2.w,
                                height: 26.h,
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: Container(
                              height: 1,
                              color: const Color(0xFFF1F5F9),
                            ),
                          ),
                        ],
                      ),
                    ),

                    _buildStopTimelineRow(
                      isStart: false,
                      stopTypeLabel: isRtl ? "نقطة النزول" : "Dropoff Stop",
                      stopName: toStop,
                      indicatorColor: const Color(0xFFEF4444),
                      icon: Icons.location_on_rounded,
                      extraTime: arrivalTime != null && arrivalTime.isNotEmpty
                          ? _formatTime(arrivalTime, locale)
                          : null,
                    ),

                    if (departureTime != null && departureTime.isNotEmpty) ...[
                      SizedBox(height: 12.h),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      SizedBox(height: 10.h),
                      Row(
                        children: [
                          Icon(Icons.schedule_rounded, size: 15.sp, color: const Color(0xFF64748B)),
                          SizedBox(width: 6.w),
                          Text(
                            isRtl ? "الموعد المجدول يومياً:" : "Daily Scheduled Time:",
                            style: TextStyle(
                              color: const Color(0xFF64748B),
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _formatTime(departureTime, locale),
                            style: TextStyle(
                              color: AppTheme.primary,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              SizedBox(height: 14.h),

              // ── Next Trip & Upcoming Trips Section ────────────────────────
              if (pass != null) ...[
                _buildNextTripSection(
                  context: context,
                  isRtl: isRtl,
                  pass: pass,
                  locale: locale,
                ),
                SizedBox(height: 14.h),
              ],

              // ── 3. Plan & Validity Section ─────────────────────────────────
              _buildSectionCard(
                title: isRtl ? "تفاصيل الباقة والصلاحية" : "Plan & Validity",
                icon: Icons.card_membership_rounded,
                content: Column(
                  children: [
                    _buildTwoColumnRow(
                      leftLabel: isRtl ? "اسم الباقة" : "Plan Name",
                      leftValue: planName,
                      rightLabel: isRtl ? "نوع/مدة الباقة" : "Duration",
                      rightValue: durationLabel.isNotEmpty ? durationLabel : (isRtl ? "اشتراك ثابت" : "Fixed Pass"),
                    ),
                    SizedBox(height: 10.h),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    SizedBox(height: 10.h),
                    _buildTwoColumnRow(
                      leftLabel: isRtl ? "تاريخ البداية" : "Start Date",
                      leftValue: formattedStartDate,
                      rightLabel: isRtl ? "تاريخ الانتهاء" : "Expiry Date",
                      rightValue: formattedExpiryDate,
                    ),
                    if (remainingDays != null) ...[
                      SizedBox(height: 10.h),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      SizedBox(height: 10.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.timelapse_rounded, size: 15.sp, color: const Color(0xFF64748B)),
                              SizedBox(width: 6.w),
                              Text(
                                isRtl ? "الأيام المتبقية في الصلاحية" : "Remaining Days",
                                style: TextStyle(
                                  color: const Color(0xFF64748B),
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                            decoration: BoxDecoration(
                              color: remainingDays > 0 ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(6.r),
                            ),
                            child: Text(
                              remainingDays > 0
                                  ? (isRtl ? "$remainingDays يوم متبقي" : "$remainingDays days left")
                                  : (isRtl ? "منتهي" : "Expired"),
                              style: TextStyle(
                                color: remainingDays > 0 ? const Color(0xFF059669) : const Color(0xFFDC2626),
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              SizedBox(height: 14.h),

              // ── 4. Rides & Usage Section (`MOBILE-07`, `MOBILE-08`) ──────
              if (pass != null) ...[
                _buildSectionCard(
                  title: isRtl
                      ? (pass.isRoundTrip
                            ? 'أرصدة الذهاب والعودة والاستهلاك'
                            : 'تفاصيل رصيد واستهلاك الرحلات')
                      : 'Allowance & Usage Breakdown',
                  icon: pass.isRoundTrip
                      ? Icons.swap_horiz_rounded
                      : Icons.directions_bus_rounded,
                  content: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (pass.isRoundTrip &&
                          (pass.returnRouteName?.trim().isNotEmpty == true ||
                              (pass.returnPickupName != null &&
                                  pass.returnDropoffName != null))) ...[
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10.w,
                            vertical: 8.h,
                          ),
                          margin: EdgeInsets.only(bottom: 10.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF5FF),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.keyboard_return_rounded,
                                size: 16.sp,
                                color: AppTheme.primary,
                              ),
                              SizedBox(width: 6.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (pass.returnRouteName?.trim().isNotEmpty ==
                                        true)
                                      Text(
                                        isRtl
                                            ? 'مسار العودة: ${getLocalizedValue(context, pass.returnRouteName!.trim())}'
                                            : 'Return Route: ${getLocalizedValue(context, pass.returnRouteName!.trim())}',
                                        style: TextStyle(
                                          fontSize: 12.5.sp,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.primary,
                                        ),
                                      ),
                                    if (pass.returnPickupName != null &&
                                        pass.returnDropoffName != null) ...[
                                      if (pass.returnRouteName
                                              ?.trim()
                                              .isNotEmpty ==
                                          true)
                                        SizedBox(height: 2.h),
                                      Text(
                                        isRtl
                                            ? '${pass.returnRouteName?.trim().isNotEmpty == true ? "" : "مسار العودة: "}${pass.returnPickupName} ← ${pass.returnDropoffName}'
                                            : '${pass.returnRouteName?.trim().isNotEmpty == true ? "" : "Return: "}${pass.returnPickupName} → ${pass.returnDropoffName}',
                                        style: TextStyle(
                                          fontSize: 11.5.sp,
                                          fontWeight: pass.returnRouteName
                                                      ?.trim()
                                                      .isNotEmpty ==
                                                  true
                                              ? FontWeight.w600
                                              : FontWeight.w700,
                                          color: AppTheme.primary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      SubscriptionAllowanceSummaryPanel(pass: pass),
                      if (pass.isRoundTrip &&
                          isActive &&
                          (pass.effectiveOutboundAvailableForBooking > 0 ||
                              pass.effectiveReturnAvailableForBooking > 0)) ...[
                        SizedBox(height: 12.h),
                        SizedBox(
                          height: 46.h,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFF5A114),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                            onPressed: () async {
                              final token = context
                                  .read<ThisApplicationViewModel>()
                                  .apiToken;
                              if (token == null || token.isEmpty) return;
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => RoundTripPassBookingScreen(
                                    api: RoundTripApi(token),
                                    pass: pass,
                                  ),
                                ),
                              );
                              if (mounted) _refreshPassDetails();
                            },
                            icon: const Icon(Icons.event_available_rounded),
                            label: Text(
                              isRtl ? 'احجز بالاشتراك' : 'Book with pass',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: 14.h),
              ] else ...[
                _buildSectionCard(
                  title: isRtl ? "استهلاك الرحلات" : "Rides & Usage",
                  icon: Icons.directions_bus_rounded,
                  content: Row(
                    children: [
                      Expanded(
                        child: _buildMetricTile(
                          label: isRtl ? "المستخدم" : "Used",
                          value: "$ridesUsed",
                          icon: Icons.check_circle_outline_rounded,
                          iconColor: const Color(0xFF64748B),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: _buildMetricTile(
                          label: isRtl ? "المتبقي" : "Remaining",
                          value: remainingRides != null ? "$remainingRides" : "—",
                          icon: Icons.airplane_ticket_outlined,
                          iconColor: const Color(0xFF10B981),
                          isHighlight: true,
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: _buildMetricTile(
                          label: isRtl ? "المؤكدة" : "Confirmed",
                          value: "$confirmedRides",
                          icon: Icons.event_available_rounded,
                          iconColor: AppTheme.primary,
                        ),
                      ),
                      if (cancelledRides > 0) ...[
                        SizedBox(width: 8.w),
                        Expanded(
                          child: _buildMetricTile(
                            label: isRtl ? "ملغاة" : "Cancelled",
                            value: "$cancelledRides",
                            icon: Icons.event_busy_rounded,
                            iconColor: AppTheme.error,
                          ),
                        ),
                      ],
                      SizedBox(width: 8.w),
                      Expanded(
                        child: _buildMetricTile(
                          label: isRtl ? "الحد الإجمالي" : "Total Limit",
                          value: ridesLimit != null ? "$ridesLimit" : "—",
                          icon: Icons.all_inclusive_rounded,
                          iconColor: AppTheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 14.h),
              ],

              // ── 5. Payment Details Section ─────────────────────────────────
              _buildSectionCard(
                title: isRtl ? "تفاصيل الدفع والتكلفة" : "Payment & Pricing",
                icon: Icons.receipt_long_rounded,
                content: Column(
                  children: [
                    _buildPaymentDetailRow(
                      icon: Icons.payments_outlined,
                      label: isRtl ? "إجمالي المبلغ المدفوع" : "Total Amount",
                      value: _formatCurrency(totalPrice, context, locale),
                      isHighlight: true,
                    ),
                    SizedBox(height: 10.h),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    SizedBox(height: 10.h),
                    _buildPaymentDetailRow(
                      icon: Icons.verified_outlined,
                      label: isRtl ? "حالة الدفع" : "Payment Status",
                      valueWidget: Container(
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                        decoration: BoxDecoration(
                          color: (paymentStatus.toLowerCase() == 'paid')
                              ? const Color(0xFFECFDF5)
                              : const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              (paymentStatus.toLowerCase() == 'paid')
                                  ? Icons.check_circle_rounded
                                  : Icons.hourglass_top_rounded,
                              size: 11.sp,
                              color: (paymentStatus.toLowerCase() == 'paid')
                                  ? const Color(0xFF059669)
                                  : const Color(0xFFD97706),
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              (paymentStatus.toLowerCase() == 'paid')
                                  ? (isRtl ? "مدفوع بالكامل" : "Paid")
                                  : paymentStatus.toUpperCase(),
                              style: TextStyle(
                                color: (paymentStatus.toLowerCase() == 'paid')
                                    ? const Color(0xFF059669)
                                    : const Color(0xFFD97706),
                                fontSize: 10.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (singleRideFare != null && singleRideFare > 0) ...[
                      SizedBox(height: 10.h),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      SizedBox(height: 10.h),
                      _buildPaymentDetailRow(
                        icon: Icons.local_offer_outlined,
                        label: isRtl ? "تكلفة الرحلة بعد الخصم" : "Single Ride Fare",
                        value: _formatCurrency(singleRideFare, context, locale),
                      ),
                    ],
                    if (discountPercent != null && discountPercent > 0) ...[
                      SizedBox(height: 10.h),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      SizedBox(height: 10.h),
                      _buildPaymentDetailRow(
                        icon: Icons.percent_rounded,
                        label: isRtl ? "نسبة الخصم المطبقة" : "Discount Applied",
                        value: "${discountPercent.toStringAsFixed(0)}%",
                      ),
                    ],
                  ],
                ),
              ),

              SizedBox(height: 24.h),

              // ── p.38: what changed on this subscription ──
              if (pass != null && serviceLocator<ThisApplicationViewModel>().apiToken != null)
                SubscriptionAlertsCard(
                  api: WaitlistApi(serviceLocator<ThisApplicationViewModel>().apiToken!),
                  passId: pass.id,
                ),

              // ── A-11: refund of the unused part (status or request button) ──
              if (pass != null && serviceLocator<ThisApplicationViewModel>().apiToken != null)
                SubscriptionRefundCard(
                  api: WaitlistApi(serviceLocator<ThisApplicationViewModel>().apiToken!),
                  passId: pass.id,
                ),

              // ── 6. Change departure time (A-09): active one-way passes ─────
              if (isActive && pass != null && !pass.isRoundTrip) ...[
                SizedBox(
                  height: 50.h,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final token = serviceLocator<ThisApplicationViewModel>().apiToken;
                      if (token == null) return;
                      final changed = await showTimeChangeSheet(context, api: WaitlistApi(token), passId: pass.id);
                      if (changed == true && mounted) {
                        serviceLocator<ThisApplicationViewModel>().getReservationsEndpoint();
                      }
                    },
                    icon: Icon(Icons.schedule_rounded, size: 18.sp, color: AppTheme.primary),
                    label: Text(
                      isRtl ? "تغيير ميعاد الاشتراك" : "Change departure time",
                      style: TextStyle(color: AppTheme.primary, fontSize: 14.sp, fontWeight: FontWeight.w800),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.gold,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
              ],

              // ── 7. Bottom Support / Safe Action ────────────────────────────
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportHomeScreen()));
                },
                icon: Icon(Icons.support_agent_rounded, size: 18.sp, color: AppTheme.primary),
                label: Text(
                  translation(context)?.contactSupport ?? (isRtl ? "التواصل مع الدعم الفني" : "Contact Support"),
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  backgroundColor: Colors.white,
                ),
              ),

              SizedBox(height: 20.h),
            ],
          ),
        ),
      ),
    );
  }

  // ── HERO PASS CARD ─────────────────────────────────────────────────────────
  Widget _buildHeroPassCard({
    required BuildContext context,
    required bool isRtl,
    required String locale,
    required String passCode,
    required String status,
    required bool isActive,
    required bool isExpired,
    required bool isUnpaid,
    bool isRoundTrip = false,
    required String routeName,
    required String fromStop,
    required String toStop,
    required String planName,
    required int? remainingRides,
    required int? remainingDays,
    required int? ridesLimit,
  }) {
    Color badgeColor = const Color(0xFF10B981);
    String badgeText = isRtl ? "اشتراك نشط" : "Active Pass";
    if (isExpired) {
      badgeColor = const Color(0xFFEF4444);
      badgeText = isRtl ? "منتهي الصلاحية" : "Expired";
    } else if (isUnpaid) {
      badgeColor = const Color(0xFFF59E0B);
      badgeText = isRtl ? "بانتظار السداد" : "Unpaid";
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF082C69), Color(0xFF0F4C81)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF082C69).withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: EdgeInsets.all(20.r),
      child: Column(
        children: [
          // Top Row: Status badge + Pass Ref with Copy
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20.r),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.4), width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6.r,
                      height: 6.r,
                      decoration: BoxDecoration(
                        color: badgeColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    SizedBox(width: 5.w),
                    Text(
                      badgeText,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              RoundTripBadge(compact: true, inverted: true, oneWay: !isRoundTrip),

              GestureDetector(
                onTap: () => _copyToClipboard(
                  passCode,
                  isRtl ? "تم نسخ رقم الاشتراك" : "Pass reference copied",
                ),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        passCode,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                      SizedBox(width: 4.w),
                      Icon(Icons.copy_rounded, color: Colors.white70, size: 12.sp),
                    ],
                  ),
                ),
              ),
            ],
          ),

          if (routeName.isNotEmpty) ...[
            SizedBox(height: 14.h),
            Text(
              routeName,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: 17.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          if (planName.isNotEmpty && planName != '—') ...[
            SizedBox(height: 4.h),
            Text(
              planName,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppTheme.primary,
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],

          SizedBox(height: 16.h),

          // QR Box
          Container(
            width: 140.w,
            height: 140.w,
            padding: EdgeInsets.all(12.r),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.qr_code_2_rounded,
              color: AppTheme.primary,
              size: 116.sp,
            ),
          ),

          SizedBox(height: 12.h),

          Text(
            isRtl ? "امسح الرمز أو أظهره عند صعود الحافلة" : "Scan or show pass when boarding",
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 11.sp,
              fontWeight: FontWeight.w500,
            ),
          ),

          SizedBox(height: 16.h),
          const Divider(color: Colors.white24, height: 1),
          SizedBox(height: 14.h),

          // Bottom Metric Row in Hero
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildHeroStatColumn(
                label: isRtl ? "رصيد الرحلات المتبقية" : "Remaining Rides",
                value: remainingRides != null
                    ? "$remainingRides ${isRtl ? 'رحلة' : 'Trips'}"
                    : "—",
              ),
              Container(width: 1, height: 28.h, color: Colors.white24),
              _buildHeroStatColumn(
                label: isRtl ? "الصلاحية المتبقية" : "Remaining Days",
                value: remainingDays != null && remainingDays > 0
                    ? "$remainingDays ${isRtl ? 'يوم' : 'Days'}"
                    : (isExpired ? (isRtl ? "منتهي" : "Expired") : "—"),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStatColumn({required String label, required String value}) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white70,
            fontSize: 10.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          value,
          style: TextStyle(
            color: AppTheme.gold,
            fontSize: 14.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildNextTripSection({
    required BuildContext context,
    required bool isRtl,
    required SubscriptionPass pass,
    required String locale,
  }) {
    final nextTrip = pass.nextTrip;
    final upcomingTrips = pass.upcomingTrips;

    return _buildSectionCard(
      title: isRtl ? "الرحلة القادمة في الاشتراك" : "Next Subscription Trip",
      icon: Icons.departure_board_rounded,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (nextTrip != null) ...[
            Container(
              padding: EdgeInsets.all(12.r),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFF082C69).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.directions_bus_rounded, size: 12.sp, color: const Color(0xFF082C69)),
                            SizedBox(width: 4.w),
                            Text(
                              isRtl ? "الرحلة القادمة" : "Next Ride",
                              style: TextStyle(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF082C69),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  Text(
                    pass.primaryRouteTitle().isNotEmpty
                        ? getLocalizedValue(context, pass.primaryRouteTitle())
                        : (nextTrip['trip_name']?.toString() ??
                            '${pass.fromStop} → ${pass.toStop}'),
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF082C69),
                    ),
                  ),
                  if (pass.primaryRouteTitle().isNotEmpty &&
                      pass.fromStop.isNotEmpty &&
                      pass.toStop.isNotEmpty) ...[
                    SizedBox(height: 3.h),
                    Text(
                      '${pass.fromStop} ${isRtl ? '←' : '→'} ${pass.toStop}',
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      Icon(Icons.calendar_today_rounded, size: 13.sp, color: const Color(0xFF64748B)),
                      SizedBox(width: 4.w),
                      Text(
                        nextTrip['planned_date']?.toString() ?? pass.startDate,
                        style: TextStyle(fontSize: 11.5.sp, color: const Color(0xFF334155), fontWeight: FontWeight.w600),
                      ),
                      if (nextTrip['departure_time'] != null) ...[
                        SizedBox(width: 12.w),
                        Icon(Icons.schedule_rounded, size: 13.sp, color: const Color(0xFF64748B)),
                        SizedBox(width: 4.w),
                        Text(
                          _formatTime(nextTrip['departure_time'].toString(), locale),
                          style: TextStyle(fontSize: 11.5.sp, color: const Color(0xFF334155), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ],
                  ),
                  if (nextTrip['driver'] != null || nextTrip['bus'] != null) ...[
                    SizedBox(height: 8.h),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    SizedBox(height: 8.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (nextTrip['driver'] != null)
                          Text(
                            isRtl ? "الكابتن: ${nextTrip['driver']['name']}" : "Driver: ${nextTrip['driver']['name']}",
                            style: TextStyle(fontSize: 11.5.sp, color: const Color(0xFF475569)),
                          ),
                        if (nextTrip['bus'] != null)
                          Text(
                            isRtl ? "الحافلة: ${nextTrip['bus']['bus_number'] ?? nextTrip['bus']['license']}" : "Bus: ${nextTrip['bus']['bus_number'] ?? nextTrip['bus']['license']}",
                            style: TextStyle(fontSize: 11.5.sp, color: const Color(0xFF475569)),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            Container(
              padding: EdgeInsets.all(12.r),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 18.sp, color: const Color(0xFF64748B)),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      isRtl
                          ? "لا توجد رحلات قادمة حالياً"
                          : "No upcoming trips currently",
                      style: TextStyle(fontSize: 12.sp, color: const Color(0xFF64748B)),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (upcomingTrips != null && upcomingTrips.length > 1) ...[
            SizedBox(height: 12.h),
            Text(
              isRtl ? "الرحلات القادمة التالية (${upcomingTrips.length - 1}):" : "Subsequent Rides (${upcomingTrips.length - 1}):",
              style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
            ),
            SizedBox(height: 6.h),
            ...upcomingTrips.skip(1).take(3).map((item) {
              final map = item is Map ? item : {};
              return Padding(
                padding: EdgeInsets.only(bottom: 6.h),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        map['planned_date']?.toString() ?? '',
                        style: TextStyle(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)),
                      ),
                      Text(
                        map['departure_time'] != null ? _formatTime(map['departure_time'].toString(), locale) : '',
                        style: TextStyle(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: const Color(0xFF082C69)),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  // ── SECTION CARD WRAPPER ───────────────────────────────────────────────────
  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget content,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.all(16.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: AppTheme.primary, size: 17.sp),
              SizedBox(width: 8.w),
              Text(
                title,
                style: TextStyle(
                  color: AppTheme.primary,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          content,
        ],
      ),
    );
  }

  // ── STOPS TIMELINE ROW ─────────────────────────────────────────────────────
  Widget _buildStopTimelineRow({
    required bool isStart,
    required String stopTypeLabel,
    required String stopName,
    required Color indicatorColor,
    required IconData icon,
    String? extraTime,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 24.w,
          child: Center(
            child: Icon(icon, color: indicatorColor, size: 16.sp),
          ),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stopTypeLabel,
                style: TextStyle(
                  color: const Color(0xFF8A94A6),
                  fontSize: 10.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                stopName,
                style: TextStyle(
                  color: const Color(0xFF0F172A),
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        if (extraTime != null)
          Container(
            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(4.r),
            ),
            child: Text(
              extraTime,
              style: TextStyle(
                color: AppTheme.primary,
                fontSize: 11.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }

  // ── 2-COLUMN ROW ───────────────────────────────────────────────────────────
  Widget _buildTwoColumnRow({
    required String leftLabel,
    required String leftValue,
    required String rightLabel,
    required String rightValue,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                leftLabel,
                style: TextStyle(color: const Color(0xFF8A94A6), fontSize: 10.sp, fontWeight: FontWeight.w500),
              ),
              SizedBox(height: 3.h),
              Text(
                leftValue,
                style: TextStyle(color: const Color(0xFF0F172A), fontSize: 12.sp, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rightLabel,
                style: TextStyle(color: const Color(0xFF8A94A6), fontSize: 10.sp, fontWeight: FontWeight.w500),
              ),
              SizedBox(height: 3.h),
              Text(
                rightValue,
                style: TextStyle(color: const Color(0xFF0F172A), fontSize: 12.sp, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── METRIC TILE ────────────────────────────────────────────────────────────
  Widget _buildMetricTile({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    bool isHighlight = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 8.w),
      decoration: BoxDecoration(
        color: isHighlight ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: isHighlight ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16.sp, color: iconColor),
          SizedBox(height: 4.h),
          Text(
            value,
            style: TextStyle(
              color: isHighlight ? const Color(0xFF059669) : AppTheme.primary,
              fontSize: 15.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            label,
            style: TextStyle(
              color: const Color(0xFF8A94A6),
              fontSize: 9.sp,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ── PAYMENT DETAIL ROW ─────────────────────────────────────────────────────
  Widget _buildPaymentDetailRow({
    required IconData icon,
    required String label,
    String? value,
    Widget? valueWidget,
    bool isHighlight = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(icon, size: 15.sp, color: const Color(0xFF64748B)),
            SizedBox(width: 8.w),
            Text(
              label,
              style: TextStyle(
                color: const Color(0xFF64748B),
                fontSize: 11.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        if (valueWidget != null)
          valueWidget
        else if (value != null)
          Text(
            value,
            style: TextStyle(
              color: isHighlight ? AppTheme.primary : const Color(0xFF0F172A),
              fontSize: isHighlight ? 14.sp : 12.sp,
              fontWeight: isHighlight ? FontWeight.w800 : FontWeight.w700,
            ),
          ),
      ],
    );
  }
}
