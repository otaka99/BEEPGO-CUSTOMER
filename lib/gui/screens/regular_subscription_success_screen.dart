import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'regular_subscription_my_subscriptions_screen.dart';
import 'subscription_selection.dart';

class RegularSubscriptionSuccessScreen extends StatefulWidget {
  final SubscriptionPass pass;
  final String? passId;
  final SubscriptionSelectionState? selectionState;
  final SubscriptionQuote? quote;
  final String? paymentMethod;

  const RegularSubscriptionSuccessScreen({
    super.key,
    required this.pass,
    this.passId,
    this.selectionState,
    this.quote,
    this.paymentMethod,
  });

  @override
  State<RegularSubscriptionSuccessScreen> createState() => _RegularSubscriptionSuccessScreenState();
}

class _RegularSubscriptionSuccessScreenState extends State<RegularSubscriptionSuccessScreen> {
  SubscriptionPass? _persistedPass;
  bool _isLoading = true;
  bool _hasFetchError = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAuthoritativePass();
    });
  }

  Future<void> _loadAuthoritativePass() async {
    final rawPassId = (widget.passId ?? widget.pass.id).toString().trim();
    if (rawPassId.isEmpty || rawPassId == '0' || rawPassId == 'null') {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasFetchError = false;
        });
      }
      return;
    }

    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    final token = vm.apiToken;
    if (token == null || token.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasFetchError = false;
        });
      }
      return;
    }

    try {
      final fetchedPass = await serviceLocator<AllApis>().getSubscriptionPassDetails(token, rawPassId);
      if (mounted) {
        setState(() {
          _persistedPass = fetchedPass;
          _isLoading = false;
          _hasFetchError = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasFetchError = true;
        });
      }
    }
  }

  String _formatDate(String rawDate, String locale) {
    try {
      final parsed = DateTime.parse(rawDate);
      return Tools.toLatinDigits(DateFormat('d MMMM yyyy', locale).format(parsed));
    } catch (_) {
      return rawDate;
    }
  }

  String? _resolveStopName(List<SubscriptionStop>? stops, String? stopId) {
    if (stops == null || stopId == null) return null;
    for (var stop in stops) {
      if (stop.id == stopId) return stop.name;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final locale = Localizations.localeOf(context).languageCode;
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.close, color: AppTheme.primary),
            onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
          ),
        ],
      ),
      body: _isLoading
          ? _buildLoadingState(isRtl)
          : _buildSuccessContent(context, vm, isRtl, locale),
    );
  }

  Widget _buildLoadingState(bool isRtl) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildHeroCheckmark(),
            SizedBox(height: 24.h),
            Text(
              isRtl ? "تم تفعيل الاشتراك!" : "Subscription Activated!",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.primary,
                fontSize: 22.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              isRtl ? "اشتراكك أصبح جاهزاً للاستخدام." : "Your subscription is now ready to use.",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.normalGrey,
                fontSize: 13.sp,
              ),
            ),
            SizedBox(height: 36.h),
            Container(
              padding: EdgeInsets.all(24.r),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: 32.w,
                    height: 32.h,
                    child: const CircularProgressIndicator(
                      color: AppTheme.gold,
                      strokeWidth: 3,
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    isRtl ? "جارٍ تحميل تفاصيل الاشتراك المؤكدة..." : "Loading confirmed subscription details...",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.primary,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccessContent(
    BuildContext context,
    ThisApplicationViewModel vm,
    bool isRtl,
    String locale,
  ) {
    final isPersisted = _persistedPass != null;
    final pass = _persistedPass ?? widget.pass;
    final state = widget.selectionState;
    final quote = widget.quote;

    // ── 1. Status (Rule 1: Real status, never hardcoded) ────────────────────────
    final rawStatus = (pass.computedStatus?.trim().isNotEmpty == true
            ? pass.computedStatus!.trim()
            : pass.status.trim())
        .toLowerCase();

    String? statusLabel;
    Color statusTextColor = AppTheme.success;
    Color statusBgColor = const Color(0xFFECFDF5);

    if (rawStatus == 'active') {
      statusLabel = isRtl ? "نشط" : "Active";
      statusTextColor = const Color(0xFF059669);
      statusBgColor = const Color(0xFFECFDF5);
    } else if (rawStatus == 'pending') {
      statusLabel = isRtl ? "قيد الانتظار" : "Pending";
      statusTextColor = const Color(0xFFD97706);
      statusBgColor = const Color(0xFFFFFBEB);
    } else if (rawStatus == 'expired') {
      statusLabel = isRtl ? "منتهي" : "Expired";
      statusTextColor = AppTheme.error;
      statusBgColor = const Color(0xFFFEF2F2);
    } else if (rawStatus == 'cancelled') {
      statusLabel = isRtl ? "ملغي" : "Cancelled";
      statusTextColor = AppTheme.normalGrey;
      statusBgColor = const Color(0xFFF1F5F9);
    } else if (rawStatus.isNotEmpty) {
      statusLabel = pass.status;
      statusTextColor = AppTheme.primary;
      statusBgColor = AppTheme.veryLightGrey;
    }

    // ── 2. Pass Code / Reference ────────────────────────────────────────────────
    final String rawPassCode = pass.passCode.trim();
    final String? referenceCode =
        (rawPassCode.isNotEmpty && rawPassCode != '—' && rawPassCode != 'null' && rawPassCode != '0')
            ? rawPassCode
            : null;

    // ── 3. Plan Name & Type ─────────────────────────────────────────────────────
    String? planName;
    if (isPersisted) {
      final pName = pass.getLocalizedPlanName(locale).trim();
      if (pName.isNotEmpty) planName = pName;
    } else {
      final pName = pass.getLocalizedPlanName(locale).trim();
      if (pName.isNotEmpty) {
        planName = pName;
      } else if (state != null) {
        final loc = (locale == 'ar' && state.selectedPlan.nameAr?.trim().isNotEmpty == true)
            ? state.selectedPlan.nameAr!.trim()
            : (state.selectedPlan.nameEn?.trim().isNotEmpty == true
                ? state.selectedPlan.nameEn!.trim()
                : state.selectedPlan.name.trim());
        if (loc.isNotEmpty) planName = loc;
      }
    }

    final periodType = pass.periodType?.trim() ?? state?.selectedPlan.periodType?.trim();
    final durationDays = pass.durationDays ?? state?.selectedPlan.durationDays;
    String? durationLabel;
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

    // ── 4. Route vs Selected Stops (Rule 6) ─────────────────────────────────────
    String? routeName;
    if (isPersisted) {
      final r = pass.primaryRouteTitle();
      if (r.isNotEmpty) routeName = getLocalizedValue(context, r);
    } else {
      final r = pass.primaryRouteTitle();
      final stateRouteTitle = state?.selectedRoute.primaryRouteTitle() ?? '';
      if (r.isNotEmpty) {
        routeName = getLocalizedValue(context, r);
      } else if (stateRouteTitle.isNotEmpty) {
        routeName = getLocalizedValue(context, stateRouteTitle);
      } else if (state != null && state.selectedRoute.from.isNotEmpty && state.selectedRoute.to.isNotEmpty) {
        routeName = "${state.selectedRoute.from} ${isRtl ? '←' : '→'} ${state.selectedRoute.to}";
      }
    }

    String? pickupStop;
    String? dropoffStop;
    if (isPersisted) {
      if (pass.fromStop.trim().isNotEmpty) pickupStop = pass.fromStop.trim();
      if (pass.toStop.trim().isNotEmpty) dropoffStop = pass.toStop.trim();
    } else {
      if (pass.fromStop.trim().isNotEmpty) {
        pickupStop = pass.fromStop.trim();
      } else if (state?.fromPlace?.name != null && state!.fromPlace!.name!.trim().isNotEmpty) {
        pickupStop = state.fromPlace!.name!.trim();
      } else if (state != null) {
        pickupStop = _resolveStopName(state.selectedRoute.stops, state.startStopId);
      }

      if (pass.toStop.trim().isNotEmpty) {
        dropoffStop = pass.toStop.trim();
      } else if (state?.toPlace?.name != null && state!.toPlace!.name!.trim().isNotEmpty) {
        dropoffStop = state.toPlace!.name!.trim();
      } else if (state != null) {
        dropoffStop = _resolveStopName(state.selectedRoute.stops, state.endStopId);
      }
    }

    // ── 5. Departure Time (Rule 8: selected/stored departure time only) ─────────
    String? departureTimeFormatted;
    String rawDepartureTime = pass.selectedTime.trim();
    if (rawDepartureTime.isEmpty && pass.tripFirstStopTime?.trim().isNotEmpty == true) {
      rawDepartureTime = pass.tripFirstStopTime!.trim();
    }
    if (!isPersisted && rawDepartureTime.isEmpty && state?.selectedTime.trim().isNotEmpty == true) {
      rawDepartureTime = state!.selectedTime.trim();
    }
    if (rawDepartureTime.isNotEmpty) {
      departureTimeFormatted = Tools.formatEstimatedTime(
        Tools.formatTimeLocalized(rawDepartureTime, locale),
      );
    }

    // ── 6. Dates & Validity ─────────────────────────────────────────────────────
    String? startDateFormatted;
    String rawStartDate = pass.startDate.trim();
    if (!isPersisted && rawStartDate.isEmpty && state != null) {
      rawStartDate =
          "${state.startDate.year}-${state.startDate.month.toString().padLeft(2, '0')}-${state.startDate.day.toString().padLeft(2, '0')}";
    }
    if (rawStartDate.isNotEmpty) {
      startDateFormatted = _formatDate(rawStartDate, locale);
    }

    String? expiryDateFormatted;
    String? rawExpiryDate = pass.expiryDate?.trim();
    if (!isPersisted && (rawExpiryDate == null || rawExpiryDate.isEmpty) && quote?.endDate?.trim().isNotEmpty == true) {
      rawExpiryDate = quote!.endDate!.trim();
    }
    if (rawExpiryDate != null && rawExpiryDate.isNotEmpty) {
      expiryDateFormatted = _formatDate(rawExpiryDate, locale);
    }

    // ── 7. Usage ────────────────────────────────────────────────────────────────
    // left = total − completed; the ride booked with the purchase still counts as left
    final int? ridesRemaining = pass.ridesLeftToTake;
    final int confirmedRides = pass.confirmedRides;
    final int? totalRides = pass.ridesLimit ?? state?.selectedPlan.ridesLimit ?? state?.selectedPlan.totalRides;
    final int? ridesUsed = pass.ridesUsed;

    // ── 8. Payment (Rule 2: Real payment method only) ───────────────────────────
    final double? paidAmount = isPersisted
        ? pass.totalPrice
        : (pass.totalPrice ?? quote?.totalPrice ?? quote?.price ?? state?.selectedPlan.price);

    String? formattedPaidAmount;
    if (paidAmount != null && paidAmount > 0) {
      formattedPaidAmount = Tools.formatPrice(vm, paidAmount, locale) ?? '$paidAmount ${locale == 'ar' ? 'ج.م' : 'EGP'}';
    }

    final String rawPaymentMethod = (pass.paymentMethod?.trim().isNotEmpty == true
            ? pass.paymentMethod!.trim()
            : (widget.paymentMethod?.trim() ?? ''))
        .trim();

    String? localizedPaymentMethod;
    if (rawPaymentMethod.isNotEmpty) {
      final lowerPm = rawPaymentMethod.toLowerCase();
      if (lowerPm == 'wallet') {
        localizedPaymentMethod = isRtl ? "المحفظة" : "Wallet";
      } else if (lowerPm == 'cash') {
        localizedPaymentMethod = isRtl ? "نقداً" : "Cash";
      } else if (lowerPm == 'route_pass' || lowerPm == 'subscription_pass') {
        localizedPaymentMethod = isRtl ? "اشتراك خط" : "Subscription Pass";
      } else {
        localizedPaymentMethod = rawPaymentMethod;
      }
    }

    final double? discountPct = pass.discountPercent ?? quote?.discountPercent;
    String? discountLabel;
    if (discountPct != null && discountPct > 0) {
      discountLabel = "${discountPct.toStringAsFixed(0)}%";
    }

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(height: 12.h),

          // ── SUCCESS HERO ──────────────────────────────────────────────────────
          _buildHeroCheckmark(),
          SizedBox(height: 18.h),
          Text(
            translation(context)?.subscriptionActivated ?? (isRtl ? "تم تفعيل الاشتراك!" : "Subscription Activated!"),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.primary,
              fontSize: 22.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            isRtl ? "اشتراكك أصبح جاهزاً للاستخدام." : "Your subscription is ready to use.",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.normalGrey,
              fontSize: 13.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (statusLabel != null) ...[
            SizedBox(height: 10.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: statusBgColor,
                borderRadius: BorderRadius.circular(20.r),
                border: Border.all(color: statusTextColor.withOpacity(0.3), width: 1.w),
              ),
              child: Text(
                statusLabel,
                style: TextStyle(
                  color: statusTextColor,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],

          SizedBox(height: 20.h),

          // ── NOTICE IF FETCH FAILED (Rule 13) ──────────────────────────────────
          if (_hasFetchError) ...[
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
              margin: EdgeInsets.only(bottom: 16.h),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: const Color(0xFFD97706), size: 18.sp),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Text(
                      isRtl
                          ? "تعذر تحميل بعض تفاصيل الاشتراك حالياً. يمكنك مراجعتها من \"اشتراكاتي\"."
                          : "Unable to load some subscription details right now. You can review them in \"My Subscriptions\".",
                      style: TextStyle(
                        color: const Color(0xFF92400E),
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // ── SUBSCRIPTION SUMMARY CARD (Navy Card) ─────────────────────────────
          _buildSummaryCard(
            isRtl: isRtl,
            planName: planName,
            routeName: routeName,
            referenceCode: referenceCode,
          ),

          SizedBox(height: 14.h),

          // ── ROUTE / STOPS CARD (Section 6) ────────────────────────────────────
          if (pickupStop != null || dropoffStop != null) ...[
            _buildRouteStopsCard(
              isRtl: isRtl,
              pickupStop: pickupStop,
              dropoffStop: dropoffStop,
              routeName: (routeName != null && (pickupStop == null || !routeName.contains(pickupStop)))
                  ? routeName
                  : null,
            ),
            SizedBox(height: 14.h),
          ],

          // ── TRIP / VALIDITY INFO (2-column tiles) ──────────────────────────────
          _buildTripValidityCard(
            isRtl: isRtl,
            startDate: startDateFormatted,
            departureTime: departureTimeFormatted,
            expiryDate: expiryDateFormatted,
            durationLabel: durationLabel,
          ),

          // ── USAGE SUMMARY CARD (if real data exists) ──────────────────────────
          if (ridesRemaining != null || totalRides != null) ...[
            SizedBox(height: 14.h),
            _buildUsageCard(
              isRtl: isRtl,
              remainingRides: ridesRemaining,
              totalRides: totalRides,
              ridesUsed: ridesUsed,
              confirmedRides: confirmedRides,
            ),
          ],

          // ── PAYMENT SUMMARY CARD (if real payment data exists) ────────────────
          if (formattedPaidAmount != null || localizedPaymentMethod != null) ...[
            SizedBox(height: 14.h),
            _buildPaymentCard(
              isRtl: isRtl,
              paidAmount: formattedPaidAmount,
              paymentMethod: localizedPaymentMethod,
              discount: discountLabel,
            ),
          ],

          SizedBox(height: 32.h),

          // ── BUTTONS ───────────────────────────────────────────────────────────
          SizedBox(
            width: double.infinity,
            height: 50.h,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const RegularSubscriptionMySubscriptionsScreen(),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.gold,
                foregroundColor: AppTheme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
                elevation: 0,
              ),
              child: Text(
                translation(context)?.goToMySubscriptions ?? (isRtl ? "الذهاب إلى اشتراكاتي" : "View My Subscriptions"),
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),

          SizedBox(height: 12.h),

          SizedBox(
            width: double.infinity,
            height: 50.h,
            child: OutlinedButton(
              onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: AppTheme.gold.withOpacity(0.2), width: 1.5.w),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              child: Text(
                translation(context)?.goHome ?? (isRtl ? "الذهاب للرئيسية" : "Go Home"),
                style: TextStyle(
                  color: AppTheme.primary,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),

          SizedBox(height: 30.h),
        ],
      ),
    );
  }

  Widget _buildHeroCheckmark() {
    return Container(
      width: 90.w,
      height: 90.h,
      decoration: BoxDecoration(
        color: AppTheme.gold.withOpacity(0.12),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Container(
          width: 68.w,
          height: 68.h,
          decoration: const BoxDecoration(
            color: AppTheme.gold,
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.check, color: Colors.white, size: 36.sp),
        ),
      ),
    );
  }

  Widget _buildSummaryCard({
    required bool isRtl,
    String? planName,
    String? routeName,
    String? referenceCode,
  }) {
    if (planName == null && routeName == null && referenceCode == null) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(18.r),
      decoration: BoxDecoration(
        color: AppTheme.navy,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navy.withOpacity(0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (routeName != null) ...[
                Expanded(
                  child: Text(
                    routeName,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16.5.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ] else if (planName != null) ...[
                Expanded(
                  child: Text(
                    planName,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              if (referenceCode != null) ...[
                SizedBox(width: 8.w),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(color: AppTheme.gold.withOpacity(0.6), width: 1.w),
                  ),
                  child: Text(
                    referenceCode,
                    style: TextStyle(
                      color: AppTheme.primary,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (routeName != null && planName != null) ...[
            SizedBox(height: 8.h),
            Row(
              children: [
                Icon(Icons.card_membership_rounded, color: AppTheme.gold, size: 15.sp),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    planName,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.92),
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRouteStopsCard({
    required bool isRtl,
    String? pickupStop,
    String? dropoffStop,
    String? routeName,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(18.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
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
              Icon(Icons.timeline_rounded, color: AppTheme.primary, size: 18.sp),
              SizedBox(width: 8.w),
              Text(
                isRtl ? "مسار الاشتراك" : "Subscription Route",
                style: TextStyle(
                  color: AppTheme.primary,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (routeName != null) ...[
            SizedBox(height: 10.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: AppTheme.veryLightGrey,
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Row(
                children: [
                  Icon(Icons.directions_bus_rounded, size: 14.sp, color: AppTheme.primary),
                  SizedBox(width: 6.w),
                  Expanded(
                    child: Text(
                      routeName,
                      style: TextStyle(
                        color: AppTheme.primary,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          SizedBox(height: 14.h),
          if (pickupStop != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.radio_button_checked_rounded, color: const Color(0xFF10B981), size: 18.sp),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isRtl ? "نقطة الركوب" : "Pickup Stop",
                        style: TextStyle(
                          color: AppTheme.normalGrey,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        pickupStop,
                        style: TextStyle(
                          color: AppTheme.darkGrey,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (pickupStop != null && dropoffStop != null) ...[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: isRtl ? 8.w : 8.w),
              child: Container(
                width: 2.w,
                height: 22.h,
                margin: EdgeInsets.symmetric(vertical: 2.h),
                color: const Color(0xFFCBD5E1),
              ),
            ),
          ],
          if (dropoffStop != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.location_on_rounded, color: const Color(0xFFEF4444), size: 18.sp),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isRtl ? "نقطة النزول" : "Drop-off Stop",
                        style: TextStyle(
                          color: AppTheme.normalGrey,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        dropoffStop,
                        style: TextStyle(
                          color: AppTheme.darkGrey,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTripValidityCard({
    required bool isRtl,
    String? startDate,
    String? departureTime,
    String? expiryDate,
    String? durationLabel,
  }) {
    final List<Map<String, String>> tiles = [];

    if (startDate != null && startDate.isNotEmpty) {
      tiles.add({
        'label': isRtl ? "تاريخ البداية" : "Start Date",
        'value': startDate,
      });
    }

    if (departureTime != null && departureTime.isNotEmpty) {
      tiles.add({
        'label': isRtl ? "موعد الانطلاق" : "Departure Time",
        'value': departureTime,
      });
    }

    if (expiryDate != null && expiryDate.isNotEmpty) {
      tiles.add({
        'label': isRtl ? "تاريخ الانتهاء" : "Expiry Date",
        'value': expiryDate,
      });
    }

    if (durationLabel != null && durationLabel.isNotEmpty) {
      tiles.add({
        'label': isRtl ? "نوع/مدة الباقة" : "Plan Duration",
        'value': durationLabel,
      });
    }

    if (tiles.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(18.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isRtl ? "معلومات الرحلة والصلاحية" : "Trip & Validity Info",
            style: TextStyle(
              color: AppTheme.primary,
              fontSize: 13.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Divider(height: 20),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tiles.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12.w,
              mainAxisSpacing: 12.h,
              childAspectRatio: 2.2,
            ),
            itemBuilder: (context, index) {
              final tile = tiles[index];
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                decoration: BoxDecoration(
                  color: AppTheme.veryLightGrey,
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      tile['label']!,
                      style: TextStyle(
                        color: AppTheme.normalGrey,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      tile['value']!,
                      style: TextStyle(
                        color: AppTheme.darkGrey,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildUsageCard({
    required bool isRtl,
    int? remainingRides,
    int? totalRides,
    int? ridesUsed,
    int confirmedRides = 0,
  }) {
    final double? progress = (totalRides != null && totalRides > 0 && remainingRides != null)
        ? (remainingRides / totalRides).clamp(0.0, 1.0)
        : null;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(18.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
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
              Icon(Icons.directions_bus_rounded, color: AppTheme.primary, size: 18.sp),
              SizedBox(width: 8.w),
              Text(
                isRtl ? "استهلاك الرحلات" : "Rides Usage",
                style: TextStyle(
                  color: AppTheme.primary,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            children: [
              if (remainingRides != null) ...[
                Expanded(
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isRtl ? "الرحلات المتبقية" : "Remaining Rides",
                          style: TextStyle(color: AppTheme.normalGrey, fontSize: 11.sp),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          isRtl ? "$remainingRides رحلة" : "$remainingRides Rides",
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              SizedBox(width: 12.w),
              Expanded(
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                  decoration: BoxDecoration(
                    color: AppTheme.gold.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isRtl ? "الرحلات المؤكدة" : "Confirmed",
                        style: TextStyle(color: AppTheme.normalGrey, fontSize: 11.sp),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        isRtl ? "$confirmedRides رحلة" : "$confirmedRides Rides",
                        style: TextStyle(color: AppTheme.primary, fontSize: 14.sp, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              if (totalRides != null) SizedBox(width: 12.w),
              if (totalRides != null) ...[
                Expanded(
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                    decoration: BoxDecoration(
                      color: AppTheme.veryLightGrey,
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isRtl ? "إجمالي الرحلات" : "Total Rides",
                          style: TextStyle(color: AppTheme.normalGrey, fontSize: 11.sp),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          isRtl ? "$totalRides رحلة" : "$totalRides Rides",
                          style: TextStyle(
                            color: AppTheme.darkGrey,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (progress != null) ...[
            SizedBox(height: 14.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(8.r),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6.h,
                backgroundColor: AppTheme.veryLightGrey,
                valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.gold),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaymentCard({
    required bool isRtl,
    String? paidAmount,
    String? paymentMethod,
    String? discount,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(18.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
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
              Icon(Icons.payment_rounded, color: AppTheme.primary, size: 18.sp),
              SizedBox(width: 8.w),
              Text(
                isRtl ? "بيانات الدفع" : "Payment Details",
                style: TextStyle(
                  color: AppTheme.primary,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          if (paidAmount != null) ...[
            _buildDetailRow(
              isRtl ? "المبلغ المدفوع" : "Amount Paid",
              paidAmount,
              isBold: true,
            ),
          ],
          if (paymentMethod != null) ...[
            if (paidAmount != null) SizedBox(height: 10.h),
            _buildDetailRow(
              isRtl ? "طريقة الدفع" : "Payment Method",
              paymentMethod,
            ),
          ],
          if (discount != null) ...[
            SizedBox(height: 10.h),
            _buildDetailRow(
              isRtl ? "الخصم المطبق" : "Discount Applied",
              discount,
              valueColor: AppTheme.gold,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    String label,
    String value, {
    bool isBold = false,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppTheme.normalGrey,
            fontSize: 12.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor ?? (isBold ? AppTheme.primary : AppTheme.darkGrey),
            fontSize: 13.sp,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
