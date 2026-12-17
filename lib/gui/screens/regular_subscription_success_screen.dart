import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:barcode_widget/barcode_widget.dart';
import 'package:dotted_line/dotted_line.dart';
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

    // same look as the one-time booking confirmation (navy header, ticket card, gold actions)
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: _isLoading
            ? SafeArea(child: _buildLoadingState(isRtl))
            : _buildSuccessContent(context, vm, isRtl, locale),
      ),
    );
  }

  // cash subscriptions are created unpaid and activate once the cash is received
  bool get _awaitingCash => (_persistedPass ?? widget.pass).isPendingPayment;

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
              _awaitingCash
                  ? (isRtl ? "تم إنشاء طلب الاشتراك" : "Subscription request created")
                  : (isRtl ? "تم تفعيل الاشتراك!" : "Subscription Activated!"),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.primary,
                fontSize: 22.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              _awaitingCash
                  ? (isRtl ? "ادفع المبلغ نقدًا ليتم تفعيل اشتراكك." : "Pay in cash to activate your subscription.")
                  : (isRtl ? "اشتراكك أصبح جاهزاً للاستخدام." : "Your subscription is now ready to use."),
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
    final int? totalRides = pass.ridesLimit ?? state?.selectedPlan.ridesLimit ?? state?.selectedPlan.totalRides;

    // ── 8. Payment (Rule 2: Real payment method only) ───────────────────────────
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

    final bool isActive = rawStatus == 'active' || rawStatus.isEmpty;
    final String qrData = pass.passCode.trim().isNotEmpty ? pass.passCode.trim() : pass.id.toString();
    final String ridesText = totalRides != null && totalRides > 0
        ? (ridesRemaining != null
            ? (isRtl ? "$ridesRemaining من $totalRides رحلة" : "$ridesRemaining of $totalRides rides")
            : (isRtl ? "$totalRides رحلة" : "$totalRides rides"))
        : '';

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              _buildConfirmationHeader(isRtl),
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, MediaQuery.of(context).padding.top + 200.h, 16.w, 0),
                child: Container(
                  padding: EdgeInsets.all(14.r),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18.r),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primary.withOpacity(0.10),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isActive
                                  ? (isRtl ? 'اشتراكك نشط' : 'Your subscription is active')
                                  : (statusLabel ?? ''),
                              style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: AppTheme.darkGrey),
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                            decoration: BoxDecoration(
                              color: isActive ? const Color(0xFFDCFCE7) : statusBgColor,
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_rounded, size: 13.sp,
                                    color: isActive ? const Color(0xFF16A34A) : statusTextColor),
                                SizedBox(width: 4.w),
                                Text(
                                  isActive ? (isRtl ? 'مدفوع' : 'Paid') : (statusLabel ?? ''),
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    fontWeight: FontWeight.w700,
                                    color: isActive ? const Color(0xFF16A34A) : statusTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        child: const DottedLine(dashColor: Color(0xFFCBD5E1), dashLength: 5, dashGapLength: 4),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (routeName != null)
                                  Row(
                                    children: [
                                      Container(
                                        padding: EdgeInsets.all(6.r),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primary.withOpacity(0.08),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(Icons.directions_bus_rounded, size: 16.sp, color: AppTheme.primary),
                                      ),
                                      SizedBox(width: 8.w),
                                      Expanded(
                                        child: Text(
                                          routeName,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: AppTheme.darkGrey),
                                        ),
                                      ),
                                    ],
                                  ),
                                SizedBox(height: 6.h),
                                if (pickupStop != null)
                                  _ticketRow(Icons.location_on_rounded, isRtl ? 'الركوب' : 'Pickup', pickupStop),
                                if (dropoffStop != null)
                                  _ticketRow(Icons.location_on_rounded, isRtl ? 'الوجهة' : 'Destination', dropoffStop),
                                if (planName != null)
                                  _ticketRow(Icons.workspace_premium_rounded, isRtl ? 'النوع' : 'Type', planName),
                                if (departureTimeFormatted != null)
                                  _ticketRow(Icons.access_time_rounded, isRtl ? 'موعد الركوب' : 'Pickup time', departureTimeFormatted),
                                if (startDateFormatted != null)
                                  _ticketRow(Icons.event_available_rounded, isRtl ? 'يبدأ' : 'Starts', startDateFormatted),
                                if (expiryDateFormatted != null)
                                  _ticketRow(Icons.event_busy_rounded, isRtl ? 'ينتهي' : 'Ends', expiryDateFormatted),
                                if (ridesText.isNotEmpty)
                                  _ticketRow(Icons.confirmation_number_outlined, isRtl ? 'الرحلات' : 'Rides', ridesText),
                                if (localizedPaymentMethod != null)
                                  _ticketRow(Icons.account_balance_wallet_outlined, isRtl ? 'طريقة الدفع' : 'Payment',
                                      pass.paymentMethod == 'card' ? pass.paymentMethodLabel(isRtl) : localizedPaymentMethod,
                                      isLast: true),
                              ],
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Container(
                            width: 112.w,
                            padding: EdgeInsets.all(8.r),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              children: [
                                BarcodeWidget(
                                  barcode: Barcode.qrCode(),
                                  data: qrData,
                                  width: 94.r,
                                  height: 94.r,
                                  color: Colors.black,
                                ),
                                SizedBox(height: 8.h),
                                Text(
                                  isRtl ? 'اعرض هذا الرمز عند الصعود' : 'Show this code when boarding',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 9.sp, color: AppTheme.normalGrey, height: 1.3),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_hasFetchError)
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 0),
              child: Text(
                isRtl
                    ? "تعذر تحميل بعض التفاصيل الآن. تقدر تراجعها من \"اشتراكاتي\"."
                    : "Some details could not be loaded. You can review them in \"My Subscriptions\".",
                style: TextStyle(color: const Color(0xFF92400E), fontSize: 11.5.sp, fontWeight: FontWeight.w600),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 20.h + MediaQuery.of(context).padding.bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 50.h,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => const RegularSubscriptionMySubscriptionsScreen()),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.gold,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                    ),
                    icon: Icon(Icons.card_membership_rounded, color: Colors.white, size: 20.sp),
                    label: Text(
                      translation(context)?.goToMySubscriptions ?? (isRtl ? "الذهاب إلى اشتراكاتي" : "View My Subscriptions"),
                      style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
                SizedBox(
                  height: 50.h,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppTheme.gold, width: 1.4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                    ),
                    icon: Icon(Icons.home_rounded, color: AppTheme.primary, size: 20.sp),
                    label: Text(
                      translation(context)?.goHome ?? (isRtl ? "الذهاب للرئيسية" : "Go Home"),
                      style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: AppTheme.primary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Navy header with the green check, as on the booking confirmation
  Widget _buildConfirmationHeader(bool isRtl) {
    return Container(
      height: MediaQuery.of(context).padding.top + 250.h,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF082C69), Color(0xFF061B40)],
        ),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            top: -80.h,
            end: -60.w,
            child: Container(
              width: 220.r,
              height: 220.r,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.06), width: 1.2),
              ),
            ),
          ),
          PositionedDirectional(
            bottom: -40.h,
            start: -70.w,
            child: Container(
              width: 200.r,
              height: 200.r,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppTheme.gold.withOpacity(0.05)),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, MediaQuery.of(context).padding.top + 10.h, 16.w, 0),
            child: Column(
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.popUntil(context, (route) => route.isFirst),
                      child: Container(
                        padding: EdgeInsets.all(8.r),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Icon(Icons.close_rounded, color: Colors.white, size: 18.sp),
                      ),
                    ),
                    const Spacer(),
                    Image.asset(
                      'assets/images/beepgo_logo.png',
                      height: 46.h,
                      fit: BoxFit.contain,
                      color: Colors.white,
                      colorBlendMode: BlendMode.srcIn,
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.6, end: 1.0),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                  child: Container(
                    width: 62.r,
                    height: 62.r,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF4ADE80), Color(0xFF16A34A)],
                      ),
                      boxShadow: [
                        BoxShadow(color: const Color(0xFF22C55E).withOpacity(0.45), blurRadius: 22, spreadRadius: 2),
                      ],
                    ),
                    child: Icon(Icons.check_rounded, color: Colors.white, size: 38.sp),
                  ),
                ),
                SizedBox(height: 14.h),
                Text(
                  _awaitingCash
                      ? (isRtl ? 'تم إنشاء طلب الاشتراك' : 'Subscription request created')
                      : (isRtl ? 'تم تفعيل الاشتراك بنجاح' : 'Subscription Activated'),
                  style: TextStyle(color: Colors.white, fontSize: 21.sp, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 4.h),
                Text(
                  _awaitingCash
                      ? (isRtl ? 'ادفع المبلغ نقدًا ليتم تفعيل اشتراكك' : 'Pay in cash to activate your subscription')
                      : (isRtl ? 'نتمنى لك رحلات ممتعة وآمنة' : 'We wish you pleasant and safe trips'),
                  style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12.5.sp),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ticketRow(IconData icon, String label, String value, {bool isLast = false}) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 7.h),
      decoration: BoxDecoration(
        border: isLast ? null : const Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14.sp, color: AppTheme.primary),
          SizedBox(width: 6.w),
          Text(label, style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey)),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: AppTheme.darkGrey),
            ),
          ),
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

}
