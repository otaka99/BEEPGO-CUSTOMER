import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/gui/widgets/subscription_allowance_breakdown.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/gui/screens/subscription_selection.dart';
import 'package:beepgo_customer/gui/screens/regular_subscription_pass_screen.dart';

class SubscriptionRideCard extends StatelessWidget {
  final SubscriptionPass pass;

  const SubscriptionRideCard({
    super.key,
    required this.pass,
  });

  Widget _buildTopBadge({required bool isArabic, required String status}) {
    final bool isActive = status.toLowerCase() == 'active';
    final Color bg = isActive ? const Color(0xFF10B981).withOpacity(0.1) : Colors.grey.withOpacity(0.12);
    final Color fg = isActive ? const Color(0xFF10B981) : AppTheme.normalGrey;
    final Color border = isActive ? const Color(0xFF10B981).withOpacity(0.3) : Colors.grey.withOpacity(0.3);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isActive ? Icons.verified_rounded : Icons.info_outline_rounded,
            color: fg,
            size: 13.sp,
          ),
          SizedBox(width: 4.w),
          Text(
            isActive
                ? (isArabic ? 'اشتراك نشط' : 'Active Pass')
                : (isArabic ? 'منتهي' : 'Expired'),
            style: TextStyle(
              color: fg,
              fontSize: 11.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  /// [confirmed]: the "booked, not taken yet" counter (navy) instead of rides left (green).
  Widget _buildSeatsBox({required bool isArabic, int? remainingRides, bool confirmed = false}) {
    final String valText = remainingRides != null ? "$remainingRides" : "—";
    final String labelText = confirmed ? (isArabic ? "مؤكدة" : "Booked") : (isArabic ? "متبقي" : "Left");
    final Color fg = confirmed ? AppTheme.primary : const Color(0xFF16A36D);

    return Container(
      width: 50.w,
      height: 52.h,
      decoration: BoxDecoration(
        color: confirmed ? const Color(0xFFEEF2FA) : const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: confirmed ? AppTheme.primary.withOpacity(0.25) : const Color(0xFF86EFAC), width: 1.2),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: EdgeInsets.all(4.r),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                valText,
                style: TextStyle(
                  color: fg,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                labelText,
                style: TextStyle(
                  color: fg,
                  fontSize: 9.5.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashedBusLine() {
    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final boxWidth = constraints.constrainWidth();
              const dashWidth = 4.0;
              final dashCount = (boxWidth / (2 * dashWidth)).floor().clamp(1, 15);
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(dashCount, (_) {
                  return SizedBox(
                    width: dashWidth,
                    height: 1.2.h,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(color: Color(0xFFCBD5E1)),
                    ),
                  );
                }),
              );
            },
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 6.w),
          child: Container(
            padding: EdgeInsets.all(5.r),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.directions_bus_rounded,
              color: const Color(0xFF082C69),
              size: 15.sp,
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final boxWidth = constraints.constrainWidth();
              const dashWidth = 4.0;
              final dashCount = (boxWidth / (2 * dashWidth)).floor().clamp(1, 15);
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(dashCount, (_) {
                  return SizedBox(
                    width: dashWidth,
                    height: 1.2.h,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(color: Color(0xFFCBD5E1)),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildInfoColumn({
    required IconData icon,
    required String label,
    required String topValue,
    String? bottomValue,
    Color? valueColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.sp, color: const Color(0xFF8A94A6)),
            SizedBox(width: 3.w),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10.sp,
                  color: const Color(0xFF8A94A6),
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        SizedBox(height: 4.h),
        Text(
          topValue,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.sp,
            color: valueColor ?? const Color(0xFF082C69),
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (bottomValue != null && bottomValue.isNotEmpty) ...[
          SizedBox(height: 2.h),
          Text(
            bottomValue,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.sp,
              color: const Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String localeCode = Localizations.localeOf(context).languageCode;
    final String passRef = pass.passCode.isNotEmpty ? pass.passCode : "BG-${pass.id}";

    final String fromStop = pass.fromStop.isNotEmpty
        ? getLocalizedValue(context, pass.fromStop)
        : (isArabic ? "نقطة الركوب" : "Pickup Stop");

    final String toStop = pass.toStop.isNotEmpty
        ? getLocalizedValue(context, pass.toStop)
        : (isArabic ? "الوجهة" : "Destination");

    final String configuredRouteTitle = pass.primaryRouteTitle();
    final String primaryTitle = configuredRouteTitle.isNotEmpty
        ? getLocalizedValue(context, configuredRouteTitle)
        : "$fromStop ${isArabic ? '←' : '→'} $toStop";
    final String? returnRouteTitle =
        (pass.isRoundTrip && pass.returnRouteName != null && pass.returnRouteName!.trim().isNotEmpty)
            ? getLocalizedValue(context, pass.returnRouteName!.trim())
            : null;

    // Pass start / expiry formatting
    String startDateFormatted = "—";
    if (pass.startDate.isNotEmpty) {
      try {
        final parsedDate = DateTime.parse(pass.startDate);
        startDateFormatted = Tools.toLatinDigits(DateFormat('d MMM yyyy', localeCode).format(parsedDate));
      } catch (_) {
        startDateFormatted = pass.startDate;
      }
    }

    String expiryDateFormatted = "—";
    if (pass.expiryDate != null && pass.expiryDate!.isNotEmpty) {
      try {
        final parsedExpiry = DateTime.parse(pass.expiryDate!);
        expiryDateFormatted = Tools.toLatinDigits(DateFormat('d MMM yyyy', localeCode).format(parsedExpiry));
      } catch (_) {
        expiryDateFormatted = pass.expiryDate!;
      }
    }

    final String effectiveStatus = (pass.computedStatus ?? pass.status).toLowerCase();
    final bool isActiveStatus = effectiveStatus == 'active' && pass.isExpired != true;
    final String statusLabel = isActiveStatus
        ? (isArabic ? "نشط" : "Active")
        : (effectiveStatus == 'pending'
            ? (isArabic ? "قيد الدفع" : "Pending")
            : (isArabic ? "منتهي" : "Expired"));

    final String subscriptionType = pass.subscriptionTypeLabel(isArabic);
    final totalRides = pass.ridesLimit;
    final usedRides = pass.ridesUsed;
    // left = total − completed (booked rides still count); confirmed shown alongside
    final remRides = pass.ridesLeftToTake ?? (totalRides != null && usedRides != null
        ? (totalRides - usedRides).clamp(0, totalRides).toInt()
        : null);

    String priceFormatted = "—";
    if (pass.totalPrice != null) {
      final p = pass.totalPrice!;
      final numStr = (p - p.roundToDouble()).abs() < 0.005 ? p.round().toString() : p.toStringAsFixed(2);
      priceFormatted = isArabic ? "$numStr ج.م" : "EGP $numStr";
    }

    void openDetails() {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => RegularSubscriptionPassScreen(pass: pass),
        ),
      );
    }

    return InkWell(
      onTap: openDetails,
      borderRadius: BorderRadius.circular(18.r),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        padding: EdgeInsets.all(14.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── 1. Top Row: Status Badge, Round Trip Badge & Pass Reference ────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Wrap(
                  spacing: 6.w,
                  runSpacing: 4.h,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildTopBadge(isArabic: isArabic, status: effectiveStatus),
                    RoundTripBadge(compact: true, oneWay: !pass.isRoundTrip),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: passRef));
                  InAppBanner.show(title: isArabic ? "تم نسخ رقم الاشتراك" : "Pass reference copied", type: InAppBannerType.success);
                },
                behavior: HitTestBehavior.opaque,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      isArabic ? "رقم الاشتراك" : "Pass Ref",
                      style: TextStyle(
                        color: const Color(0xFF8A94A6),
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          passRef,
                          style: TextStyle(
                            color: const Color(0xFF082C69),
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                        SizedBox(width: 4.w),
                        Icon(
                          Icons.copy_rounded,
                          size: 12.sp,
                          color: const Color(0xFF8A94A6),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),

          // ── 2. Primary Route Making Title in Center ────────────────────────
          Center(
            child: Text(
              primaryTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: const Color(0xFF082C69),
                fontSize: 15.5.sp,
                fontWeight: FontWeight.w800,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (returnRouteTitle != null && returnRouteTitle != primaryTitle) ...[
            SizedBox(height: 4.h),
            Center(
              child: Text(
                isArabic
                    ? 'مسار العودة: $returnRouteTitle'
                    : 'Return: $returnRouteTitle',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: const Color(0xFF64748B),
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          SizedBox(height: 14.h),

          // ── 3. Middle Section: Stops Line + Remaining Rides Box ────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (pass.isRoundTrip)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(isArabic ? 'ذهاب ${pass.outboundRidesRemaining ?? '—'}' : 'Outbound ${pass.outboundRidesRemaining ?? '—'}'),
                    Text(isArabic ? 'عودة ${pass.returnRidesRemaining ?? '—'}' : 'Return ${pass.returnRidesRemaining ?? '—'}'),
                  ],
                )
              else
                _buildSeatsBox(isArabic: isArabic, remainingRides: remRides),
              if (!pass.isRoundTrip) ...[
                SizedBox(width: 6.w),
                _buildSeatsBox(isArabic: isArabic, remainingRides: pass.confirmedRides, confirmed: true),
              ],
              SizedBox(width: 10.w),
              Expanded(
                child: Row(
                  children: [
                    // Pickup Stop
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.radio_button_checked_rounded,
                                color: const Color(0xFF10B981),
                                size: 12.sp,
                              ),
                              SizedBox(width: 4.w),
                              Flexible(
                                child: Text(
                                  isArabic ? "نقطة الركوب" : "Pickup Stop",
                                  style: TextStyle(
                                    color: const Color(0xFF8A94A6),
                                    fontSize: 10.sp,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            fromStop,
                            style: TextStyle(
                              color: const Color(0xFF082C69),
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),

                    // Middle Bus Dotted Line
                    Expanded(
                      flex: 3,
                      child: _buildDashedBusLine(),
                    ),

                    // Dropoff Stop
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_rounded,
                                color: const Color(0xFFEF4444),
                                size: 12.sp,
                              ),
                              SizedBox(width: 4.w),
                              Flexible(
                                child: Text(
                                  isArabic ? "نقطة الوصول" : "Dropoff Stop",
                                  style: TextStyle(
                                    color: const Color(0xFF8A94A6),
                                    fontSize: 10.sp,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            toStop,
                            style: TextStyle(
                              color: const Color(0xFF082C69),
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),

          // ── 3b. Authoritative Allowance & Directional Progress Panel ──────
          SubscriptionAllowanceSummaryPanel(pass: pass, compact: true),

          SizedBox(height: 12.h),

          // ── 4. Complete Pass Details Grid (Type, Price, Rides, Dates, Status) ─
          Container(
            padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 8.w),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    // Col 1: Subscription Type (أسبوعي / شهري)
                    Expanded(
                      child: _buildInfoColumn(
                        icon: Icons.card_membership_rounded,
                        label: isArabic ? "نوع الاشتراك" : "Type",
                        topValue: subscriptionType,
                        valueColor: AppTheme.primary,
                      ),
                    ),
                    Container(width: 1, height: 34.h, color: const Color(0xFFE2E8F0)),

                    // Col 2: Purchase Price
                    Expanded(
                      child: _buildInfoColumn(
                        icon: Icons.payments_outlined,
                        label: isArabic ? "سعر الشراء" : "Price",
                        topValue: priceFormatted,
                        valueColor: AppTheme.gold,
                      ),
                    ),
                    Container(width: 1, height: 34.h, color: const Color(0xFFE2E8F0)),

                    // Col 3: Total Allowed Rides
                    Expanded(
                      child: _buildInfoColumn(
                        icon: Icons.confirmation_number_outlined,
                        label: isArabic ? "إجمالي الرحلات" : "Total Rides",
                        topValue: totalRides == null ? "—" : (isArabic ? "$totalRides رحلة" : "$totalRides"),
                      ),
                    ),
                    Container(width: 1, height: 34.h, color: const Color(0xFFE2E8F0)),

                    // Col 4: Used / Remaining Rides
                    Expanded(
                      child: _buildInfoColumn(
                        icon: Icons.directions_bus_outlined,
                        label: isArabic ? "مستخدم / متبقي" : "Used / Left",
                        topValue: "${usedRides ?? '—'} / ${remRides ?? '—'}",
                        valueColor: const Color(0xFF16A36D),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.h),
                  child: const Divider(height: 1, color: Color(0xFFE2E8F0)),
                ),
                Row(
                  children: [
                    // Start Date
                    Expanded(
                      child: _buildInfoColumn(
                        icon: Icons.calendar_today_outlined,
                        label: isArabic ? "تاريخ البدء" : "Start Date",
                        topValue: startDateFormatted,
                      ),
                    ),
                    Container(width: 1, height: 34.h, color: const Color(0xFFE2E8F0)),

                    // Expiry Date
                    Expanded(
                      child: _buildInfoColumn(
                        icon: Icons.event_busy_outlined,
                        label: isArabic ? "تاريخ الانتهاء" : "Expiry Date",
                        topValue: expiryDateFormatted,
                      ),
                    ),
                    Container(width: 1, height: 34.h, color: const Color(0xFFE2E8F0)),

                    // Status
                    Expanded(
                      child: _buildInfoColumn(
                        icon: isActiveStatus ? Icons.check_circle_outline_rounded : Icons.info_outline_rounded,
                        label: isArabic ? "الحالة" : "Status",
                        topValue: statusLabel,
                        valueColor: isActiveStatus ? const Color(0xFF10B981) : AppTheme.normalGrey,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: 14.h),

          // ── 5. Bottom Action: Details Button ───────────────────────────────
          SizedBox(
            height: 42.h,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => RegularSubscriptionPassScreen(pass: pass),
                  ),
                );
              },
              icon: Icon(
                Icons.card_membership_rounded,
                color: const Color(0xFF082C69),
                size: 16.sp,
              ),
              label: Text(
                isArabic ? "تفاصيل الاشتراك" : "Pass Details",
                style: TextStyle(
                  color: const Color(0xFF082C69),
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
                backgroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }
}
