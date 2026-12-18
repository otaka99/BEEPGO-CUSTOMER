import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' as intl;
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/subscription_selection.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';

class SubscriptionPaymentSummaryCard extends StatelessWidget {
  final SubscriptionSelectionState subscriptionState;
  final SubscriptionQuote? quote;

  const SubscriptionPaymentSummaryCard({
    super.key,
    required this.subscriptionState,
    this.quote,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Localizations.localeOf(context).languageCode == 'ar';
    final localeCode = Localizations.localeOf(context).languageCode;

    final route = subscriptionState.selectedRoute;
    final plan = subscriptionState.selectedPlan;

    // Boarding Stop & Drop-off Stop
    final startStop = route.stops.firstWhere(
      (s) => s.id == subscriptionState.startStopId,
      orElse: () => route.stops.isNotEmpty
          ? route.stops.first
          : SubscriptionStop(name: route.from, timeOffset: '', description: ''),
    );

    final endStop = route.stops.firstWhere(
      (s) => s.id == subscriptionState.endStopId,
      orElse: () => route.stops.isNotEmpty
          ? route.stops.last
          : SubscriptionStop(name: route.to, timeOffset: '', description: ''),
    );

    final startName = getLocalizedValue(context, startStop.name);
    final endName = getLocalizedValue(context, endStop.name);

    // 1. Subscription Type: أسبوعي / شهري
    final subscriptionTypeText = plan.localizedTypeLabel(isRtl);

    // 2. Formatted Start Date
    String formattedStartDate = '';
    try {
      formattedStartDate = Tools.toLatinDigits(intl.DateFormat('EEEE d MMMM yyyy', localeCode).format(subscriptionState.startDate));
    } catch (_) {
      formattedStartDate = "${subscriptionState.startDate.day}/${subscriptionState.startDate.month}/${subscriptionState.startDate.year}";
    }

    // 3. Departure / Pickup Time
    String formattedPickupTime = subscriptionState.selectedTime.trim();
    if (formattedPickupTime.isEmpty) {
      formattedPickupTime = startStop.timeOffset.isNotEmpty ? Tools.formatEstimatedTime(startStop.timeOffset) : route.displayStartTime;
    } else {
      formattedPickupTime = Tools.formatEstimatedTime(formattedPickupTime);
    }

    // 4. Canonical Expected Arrival / Dropoff Time (omit cleanly if absent)
    String? canonicalDropoffTimeRaw = (endStop.plannedTime != null && endStop.plannedTime!.isNotEmpty)
        ? endStop.plannedTime!
        : (endStop.timeOffset.isNotEmpty ? endStop.timeOffset : null);
    // The stop times belong to the route's reference trip, so shift the arrival to the
    // departure the customer picked: picked pickup + (drop-off - pickup) of the reference trip.
    final bool bothPlanned = (startStop.plannedTime?.isNotEmpty ?? false) && (endStop.plannedTime?.isNotEmpty ?? false);
    final int? refStart = _clockMinutes(bothPlanned ? startStop.plannedTime : startStop.timeOffset);
    final int? refEnd = _clockMinutes(bothPlanned ? endStop.plannedTime : endStop.timeOffset);
    final int? pickedPickup = _clockMinutes(subscriptionState.selectedTime);
    if (pickedPickup != null && refStart != null && refEnd != null) {
      var travel = refEnd - refStart;
      if (travel < 0) travel += 24 * 60;
      final arrival = (pickedPickup + travel) % (24 * 60);
      canonicalDropoffTimeRaw =
          '${(arrival ~/ 60).toString().padLeft(2, '0')}:${(arrival % 60).toString().padLeft(2, '0')}';
    }
    final String? formattedDropoffTime = (canonicalDropoffTimeRaw != null && canonicalDropoffTimeRaw.isNotEmpty)
        ? Tools.formatEstimatedTime(canonicalDropoffTimeRaw)
        : null;


    return Container(
      padding: EdgeInsets.all(18.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF082C69).withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          )
        ],
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Primary Route Title & Pre-Payment Badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      route.primaryRouteTitle().isNotEmpty
                          ? getLocalizedValue(context, route.primaryRouteTitle())
                          : "$startName ${isRtl ? '←' : '→'} $endName",
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                        height: 1.3,
                      ),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 6.h),
                    RoundTripBadge(compact: true, oneWay: !route.supportsRoundTrip),
                  ],
                ),
              ),
              SizedBox(width: 10.w),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.12)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.card_membership_rounded,
                      size: 13.sp,
                      color: AppTheme.primary,
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      isRtl ? "تأكيد الاشتراك" : "Subscription Info",
                      style: TextStyle(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          const Divider(color: Color(0xFFEFF2F6), height: 1, thickness: 1),
          SizedBox(height: 16.h),

          // Information grid (2 columns x 3 rows matching the Shuttle card layout):
          // pickup and drop-off, start date and plan type, pickup and arrival times
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Field 1: نقطة الركوب
              Expanded(
                child: _buildGridItem(
                  icon: Icons.place_outlined,
                  iconColor: AppTheme.primary,
                  label: translation(context)?.pickupPoint ?? (isRtl ? "نقطة الركوب" : "Pickup Point"),
                  value: startName,
                ),
              ),
              SizedBox(width: 12.w),
              // Field 2: نقطة النزول
              Expanded(
                child: _buildGridItem(
                  icon: Icons.flag_outlined,
                  iconColor: AppTheme.gold,
                  label: isRtl ? "نقطة النزول" : "Drop-off Point",
                  value: endName,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Field 3: تاريخ بداية الاشتراك
              Expanded(
                child: _buildGridItem(
                  icon: Icons.calendar_today_rounded,
                  iconColor: AppTheme.primary,
                  // short labels: the long question form was cut off in the half-width column
                  label: isRtl ? "تاريخ البدء" : "Start date",
                  value: formattedStartDate,
                ),
              ),
              SizedBox(width: 12.w),
              // Field 4: نوع الاشتراك
              Expanded(
                child: _buildGridItem(
                  icon: Icons.alt_route_rounded,
                  iconColor: AppTheme.gold,
                  label: isRtl ? "نوع الاشتراك" : "Subscription Type",
                  value: subscriptionTypeText,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Field 5: موعد الركوب
              Expanded(
                child: _buildGridItem(
                  icon: Icons.access_time_rounded,
                  iconColor: AppTheme.primary,
                  label: isRtl ? "موعد الركوب" : "Pickup time",
                  value: formattedPickupTime,
                ),
              ),
              SizedBox(width: 12.w),
              // Field 6: موعد الوصول (empty half when the arrival time is unknown)
              Expanded(
                child: formattedDropoffTime != null
                    ? _buildGridItem(
                        icon: Icons.schedule_rounded,
                        iconColor: AppTheme.gold,
                        label: isRtl ? "موعد الوصول" : "Arrival time",
                        value: formattedDropoffTime,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGridItem({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(6.r),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.08),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Icon(icon, size: 16.sp, color: iconColor),
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.sp,
                  color: AppTheme.normalGrey,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: 2.h),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.darkPrimary,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// "16:45", "4:45 PM" or "4:45 م" -> minutes after midnight (null if not a time).
  static int? _clockMinutes(String? value) {
    if (value == null) return null;
    final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(value);
    if (m == null) return null;
    var h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    final rest = value.substring(m.end).toLowerCase();
    final isPm = rest.contains('pm') || rest.contains('م');
    final isAm = rest.contains('am') || rest.contains('ص');
    if (isPm && h < 12) h += 12;
    if (isAm && h == 12) h = 0;
    return h * 60 + min;
  }
}
