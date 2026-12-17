import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/widgets/subscription_refund_card.dart';
import 'package:beepgo_customer/gui/screens/support/support_home_screen.dart';
import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/gui/widgets/time_change_sheet.dart';
import 'package:beepgo_customer/gui/screens/round_trip_pass_booking_screen.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/gui/widgets/subscription_allowance_breakdown.dart';
import 'package:flutter/material.dart';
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
  // changing the subscription time is not working yet: the button is hidden, its code is kept
  static const bool _timeChangeEnabled = false;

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
    return Tools.formatEstimatedTime(localized);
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
    final isUnpaid = pass?.isPendingPayment ?? (status == 'unpaid' || status == 'pending');
    final isActive = pass?.isPaidAndActive ?? (!isExpired && !isUnpaid && (status == 'active'));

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

    // Schedule / Times (Store only real scheduled departure)
    final departureTime = pass?.tripFirstStopTime ?? pass?.selectedTime ?? state?.selectedTime;
    final arrivalTime = pass?.tripLastStopTime;

    // Dates & Validity
    final startDateRaw = pass?.startDate ?? (state != null ? DateFormat('yyyy-MM-dd').format(state.startDate) : null);
    final expiryDateRaw = pass?.expiryDate ?? widget.endDateStr;

    final formattedStartDate = _formatDate(startDateRaw, locale);
    final formattedExpiryDate = _formatDate(expiryDateRaw, locale);

    final remainingDays = pass?.remainingDays;
    final typeLabel = pass != null
        ? pass.getLocalizedPlanName(locale)
        : (state != null ? getLocalizedValue(context, state.selectedPlan.name) : '—');
    // days left counts down to the end date; before the start it says when it starts
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startD = DateTime.tryParse(startDateRaw ?? '');
    final endD = DateTime.tryParse(expiryDateRaw ?? '');
    final bool notStartedYet = startD != null && today.isBefore(startD);
    int? daysLeft = remainingDays;
    if (endD != null) {
      final from = notStartedYet ? startD : today;
      final d = endD.difference(from).inDays + 1;
      daysLeft = d < 0 ? 0 : d;
    }
    final String daysText = notStartedYet
        ? (isRtl ? "يبدأ $formattedStartDate" : "Starts $formattedStartDate")
        : (daysLeft != null && daysLeft > 0
            ? "$daysLeft ${isRtl ? 'يوم' : (daysLeft == 1 ? 'day' : 'days')}"
            : (isExpired ? (isRtl ? "منتهي" : "Expired") : "—"));
    // left = total − completed (booked rides still count as left); confirmed = booked, not taken yet
    final remainingRides = pass?.ridesLeftToTake;
    final ridesLimit = pass?.ridesLimit ?? state?.selectedPlan.ridesLimit ?? state?.selectedPlan.totalRides;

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
              // ── 1. Pass card: status, type, rides and days left (no booking reference) ──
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
                planName: typeLabel,
                remainingRides: remainingRides,
                remainingDays: daysLeft,
                ridesLimit: ridesLimit,
                daysText: daysText,
              ),

              SizedBox(height: 14.h),

              // ── 2. Stops with their times ──
              _buildSectionCard(
                title: isRtl ? "المحطات" : "Stops",
                icon: Icons.alt_route_rounded,
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildStopTimelineRow(
                      isStart: true,
                      stopTypeLabel: isRtl ? "الركوب" : "Pickup",
                      stopName: fromStop,
                      indicatorColor: AppTheme.primary,
                      icon: Icons.radio_button_checked_rounded,
                      extraTime: departureTime != null && departureTime.isNotEmpty
                          ? _formatTime(departureTime, locale)
                          : null,
                    ),
                    Row(
                      children: [
                        SizedBox(
                          width: 24.w,
                          child: Center(
                            child: Container(width: 2.w, height: 22.h, color: const Color(0xFFCBD5E1)),
                          ),
                        ),
                      ],
                    ),
                    _buildStopTimelineRow(
                      isStart: false,
                      stopTypeLabel: isRtl ? "النزول" : "Drop-off",
                      stopName: toStop,
                      indicatorColor: AppTheme.primary,
                      icon: Icons.location_on_rounded,
                      extraTime: arrivalTime != null && arrivalTime.isNotEmpty
                          ? _formatTime(arrivalTime, locale)
                          : null,
                    ),
                  ],
                ),
              ),

              SizedBox(height: 14.h),

              // ── 3. Rides: the same panel as on My Subscriptions ──
              if (pass != null) ...[
                _buildSectionCard(
                  title: isRtl ? "الرحلات" : "Rides",
                  icon: pass.isRoundTrip ? Icons.swap_horiz_rounded : Icons.directions_bus_rounded,
                  content: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (pass.isRoundTrip && pass.returnPickupName != null && pass.returnDropoffName != null) ...[
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                          margin: EdgeInsets.only(bottom: 10.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF5FF),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.keyboard_return_rounded, size: 16.sp, color: AppTheme.primary),
                              SizedBox(width: 6.w),
                              Expanded(
                                child: Text(
                                  isRtl
                                      ? 'العودة: ${pass.returnPickupName} ← ${pass.returnDropoffName}'
                                      : 'Return: ${pass.returnPickupName} → ${pass.returnDropoffName}',
                                  style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w700, color: AppTheme.primary),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      SubscriptionAllowanceSummaryPanel(pass: pass),
                      if (pass.isRoundTrip &&
                          pass.isPaidAndActive &&
                          (pass.effectiveOutboundAvailableForBooking > 0 ||
                              pass.effectiveReturnAvailableForBooking > 0)) ...[
                        SizedBox(height: 12.h),
                        SizedBox(
                          height: 46.h,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.gold,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                            ),
                            onPressed: () async {
                              final token = context.read<ThisApplicationViewModel>().apiToken;
                              if (token == null || token.isEmpty) return;
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => RoundTripPassBookingScreen(api: RoundTripApi(token), pass: pass),
                                ),
                              );
                              if (mounted) _refreshPassDetails();
                            },
                            icon: const Icon(Icons.event_available_rounded, color: Colors.white),
                            label: Text(
                              isRtl ? 'احجز بالاشتراك' : 'Book with pass',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: 14.h),
              ],

              // ── 4. Subscription: type, dates and the card used (no prices) ──
              _buildSectionCard(
                title: isRtl ? "الاشتراك" : "Subscription",
                icon: Icons.card_membership_rounded,
                content: Column(
                  children: [
                    _buildInfoRow(Icons.workspace_premium_rounded, AppTheme.gold,
                        isRtl ? "النوع" : "Type", typeLabel),
                    _buildInfoDivider(),
                    _buildInfoRow(pass?.isRoundTrip == true ? Icons.swap_horiz_rounded : Icons.arrow_forward_rounded,
                        AppTheme.primary,
                        isRtl ? "الاتجاه" : "Direction",
                        pass?.isRoundTrip == true
                            ? (isRtl ? "ذهاب وعودة" : "Round trip")
                            : (isRtl ? "ذهاب فقط" : "One way")),
                    if (departureTime != null && departureTime.isNotEmpty) ...[
                      _buildInfoDivider(),
                      _buildInfoRow(Icons.schedule_rounded, AppTheme.primary,
                          isRtl ? "موعد الركوب" : "Pickup time", _formatTime(departureTime, locale)),
                    ],
                    if (ridesLimit != null && ridesLimit > 0) ...[
                      _buildInfoDivider(),
                      _buildInfoRow(Icons.confirmation_number_rounded, AppTheme.gold,
                          isRtl ? "عدد الرحلات" : "Rides",
                          isRtl ? "$ridesLimit رحلة" : "$ridesLimit rides"),
                    ],
                    _buildInfoDivider(),
                    _buildInfoRow(Icons.event_available_rounded, const Color(0xFF16A34A),
                        isRtl ? "يبدأ في" : "Starts", formattedStartDate),
                    _buildInfoDivider(),
                    _buildInfoRow(Icons.event_busy_rounded, const Color(0xFFDC2626),
                        isRtl ? "ينتهي في" : "Ends", formattedExpiryDate),
                    if (pass != null) ...[
                      _buildInfoDivider(),
                      _buildInfoRow(
                          pass.paymentMethod == 'card'
                              ? Icons.credit_card_rounded
                              : Icons.account_balance_wallet_rounded,
                          AppTheme.primary,
                          isRtl ? "طريقة الدفع" : "Paid with",
                          pass.paymentMethodLabel(isRtl)),
                    ],
                  ],
                ),
              ),

              SizedBox(height: 14.h),

              // ── A-11: refund of the unused part (status or request button) ──
              if (pass != null && serviceLocator<ThisApplicationViewModel>().apiToken != null)
                SubscriptionRefundCard(
                  api: WaitlistApi(serviceLocator<ThisApplicationViewModel>().apiToken!),
                  passId: pass.id,
                ),

              // ── Change departure time (A-09): not working yet, button hidden (code kept) ──
              if (_timeChangeEnabled && isActive && pass != null && !pass.isRoundTrip) ...[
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
                    icon: Icon(Icons.schedule_rounded, size: 18.sp, color: Colors.white),
                    label: Text(
                      isRtl ? "تغيير ميعاد الاشتراك" : "Change departure time",
                      style: TextStyle(color: Colors.white, fontSize: 14.sp, fontWeight: FontWeight.w800),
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

  // icon + label on the start side, the value aligned to the end edge on every row (no staircase)
  Widget _buildInfoRow(IconData icon, Color color, String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2.h),
      child: Row(
        children: [
          Container(
            width: 32.r,
            height: 32.r,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Icon(icon, size: 17.sp, color: color),
          ),
          SizedBox(width: 10.w),
          Text(label, style: TextStyle(color: const Color(0xFF64748B), fontSize: 13.sp, fontWeight: FontWeight.w600)),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(color: AppTheme.primary, fontSize: 14.sp, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoDivider() => Padding(
        padding: EdgeInsets.symmetric(vertical: 6.h),
        child: const Divider(height: 1, color: Color(0xFFF1F5F9)),
      );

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
    required String daysText,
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
                color: AppTheme.gold,
                fontSize: 13.sp,
                fontWeight: FontWeight.w800,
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
                label: isRtl ? "الرحلات المتبقية" : "Rides left",
                value: remainingRides != null
                    ? "$remainingRides ${isRtl ? 'رحلة' : 'Trips'}"
                    : "—",
              ),
              Container(width: 1, height: 28.h, color: Colors.white24),
              _buildHeroStatColumn(
                label: isRtl ? "الأيام المتبقية" : "Days left",
                value: daysText,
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
              Container(
                width: 34.r,
                height: 34.r,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF082C69), Color(0xFF0E4AA8)],
                  ),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(icon, color: AppTheme.gold, size: 18.sp),
              ),
              SizedBox(width: 10.w),
              Text(
                title,
                style: TextStyle(
                  color: AppTheme.primary,
                  fontSize: 15.sp,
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

}
