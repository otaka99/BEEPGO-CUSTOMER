import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';

const _navy = AppTheme.primary;          // #082C69
const _gold = AppTheme.colorSecondary;   // #F5A114
const _txtPrimary = AppTheme.darkGrey;  // #081A38
const _neutral = AppTheme.normalGrey;    // #64748B

/// ISO weekdays (1 = Mon … 7 = Sun) found in a list of `yyyy-MM-dd…` dates.
Set<int> weekdaysFromDates(Iterable<String> dates) {
  final result = <int>{};
  for (final d in dates) {
    final dt = DateTime.tryParse(d.trim().split(' ').first);
    if (dt != null) result.add(dt.weekday);
  }
  return result;
}

/// True when a `yyyy-MM-dd…` date falls in the coming week: today and the 6 days after it.
bool isInComingWeek(String date) {
  final dt = DateTime.tryParse(date.trim().split(' ').first);
  if (dt == null) return false;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(dt.year, dt.month, dt.day);
  return !day.isBefore(today) && day.isBefore(today.add(const Duration(days: 7)));
}

/// The route's operating days: ISO weekdays it runs on during the coming week (today + 6 days).
/// Today counts even when its departure has already left.
Set<int> weekdaysInComingWeek(Iterable<String> dates) =>
    weekdaysFromDates(dates.where(isInComingWeek));

/// "يومياً", a range like "الأحد - الخميس" when the days are consecutive in the
/// Egyptian week (Sat → Fri), otherwise the days listed in that order.
String operatingDaysLabel(Set<int> weekdays, {required bool isArabic}) {
  const order = [6, 7, 1, 2, 3, 4, 5];
  const ar = {6: 'السبت', 7: 'الأحد', 1: 'الإثنين', 2: 'الثلاثاء', 3: 'الأربعاء', 4: 'الخميس', 5: 'الجمعة'};
  const en = {6: 'Sat', 7: 'Sun', 1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri'};
  final names = isArabic ? ar : en;
  if (weekdays.length >= 7) return isArabic ? 'يومياً' : 'Daily';
  final days = order.where(weekdays.contains).toList();
  if (days.isEmpty) return '';
  if (days.length == 1) return names[days.first]!;
  final first = order.indexOf(days.first);
  final consecutive = days.length == order.indexOf(days.last) - first + 1;
  if (consecutive && days.length > 2) return '${names[days.first]} - ${names[days.last]}';
  return days.map((d) => names[d]!).join(isArabic ? '، ' : ', ');
}

class DiscoveryRoutePreviewCard extends StatelessWidget {
  final String routeTitle;
  final String? routeSubtitle;
  final List<String> previewDates;
  final VoidCallback onTap;
  final bool supportsRoundTrip;
  /// false while it isn't known yet whether the route offers round trips: no label then.
  final bool tripTypeKnown;
  final IconData icon;
  final String? nearestStop;
  /// ISO weekdays the route runs on. Falls back to the weekdays of [previewDates].
  final Set<int>? operatingWeekdays;
  final String? originName;
  final String? destinationName;
  final bool isNearest;
  /// Soonest upcoming departure as "yyyy-MM-dd HH:mm".
  final String? nextDeparture;

  const DiscoveryRoutePreviewCard({
    super.key,
    required this.routeTitle,
    this.routeSubtitle,
    required this.previewDates,
    required this.onTap,
    this.supportsRoundTrip = false,
    this.tripTypeKnown = true,
    this.icon = Icons.directions_bus_rounded,
    this.nearestStop,
    this.operatingWeekdays,
    this.originName,
    this.destinationName,
    this.isNearest = false,
    this.nextDeparture,
  });

  Set<int> get _weekdays => (operatingWeekdays != null && operatingWeekdays!.isNotEmpty)
      ? operatingWeekdays!
      : weekdaysFromDates(previewDates);

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final hasEndpoints = (originName != null && originName!.isNotEmpty) &&
        (destinationName != null && destinationName!.isNotEmpty);
    final weekdays = _weekdays;

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: _navy.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildBanner(isRtl),
              Padding(
                padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 14.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Route line: origin -> destination
                    if (hasEndpoints) ...[
                      _buildEndpointRow(
                        name: originName!,
                        caption: isRtl ? 'من' : 'From',
                        dotColor: const Color(0xFF16A34A),
                        filled: false,
                      ),
                      Padding(
                        padding: EdgeInsetsDirectional.only(start: 4.5.w),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Container(
                            width: 1.5,
                            height: 12.h,
                            color: const Color(0xFFCBD5E1),
                          ),
                        ),
                      ),
                      _buildEndpointRow(
                        name: destinationName!,
                        caption: isRtl ? 'إلى' : 'To',
                        dotColor: _navy,
                        filled: true,
                      ),
                      SizedBox(height: 12.h),
                    ],

                    // Operating days as one line: "أيام التشغيل: الأحد - الخميس"
                    if (weekdays.isNotEmpty)
                      Row(
                        children: [
                          Icon(Icons.event_available_rounded, size: 15.sp, color: _navy),
                          SizedBox(width: 6.w),
                          Text(
                            isRtl ? 'أيام التشغيل: ' : 'Operating days: ',
                            style: TextStyle(
                              fontSize: 12.5.sp,
                              fontWeight: FontWeight.w600,
                              color: _neutral,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              operatingDaysLabel(weekdays, isArabic: isRtl),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5.sp,
                                fontWeight: FontWeight.w800,
                                color: _txtPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),

                    if ((nearestStop != null && nearestStop!.isNotEmpty) ||
                        _nextDepartureLabel(isRtl) != null) ...[
                      SizedBox(height: 10.h),
                      Wrap(
                        spacing: 6.w,
                        runSpacing: 6.h,
                        children: [
                          if (_nextDepartureLabel(isRtl) != null)
                            _buildFactChip(Icons.schedule_rounded, _nextDepartureLabel(isRtl)!, navy: true),
                          if (nearestStop != null && nearestStop!.isNotEmpty)
                            _buildFactChip(Icons.location_on_outlined, nearestStop!),
                        ],
                      ),
                    ],
                    SizedBox(height: 14.h),

                    // CTA
                    Container(
                      height: 42.h,
                      decoration: BoxDecoration(
                        color: _gold,
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isRtl ? 'اختر الموعد واحجز' : 'Choose a time & book',
                            style: TextStyle(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 6.w),
                          Icon(Icons.arrow_forward_rounded, size: 16.sp, color: Colors.white),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Plain header: icon tile + route name, then the labels (round trip, nearest).
  Widget _buildBanner(bool isRtl) {
    return Padding(
      padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38.r,
                height: 38.r,
                decoration: BoxDecoration(
                  color: _navy,
                  borderRadius: BorderRadius.circular(11.r),
                ),
                child: Icon(icon, color: _gold, size: 20.sp),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  routeTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5.sp,
                    fontWeight: FontWeight.w800,
                    color: _txtPrimary,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          ...[
            SizedBox(height: 10.h),
            Wrap(
              spacing: 6.w,
              runSpacing: 6.h,
              children: [
                if (tripTypeKnown) RoundTripBadge(oneWay: !supportsRoundTrip),
                if (isNearest)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF7EF),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.near_me_rounded, size: 13.sp, color: const Color(0xFF15803D)),
                        SizedBox(width: 4.w),
                        Text(
                          isRtl ? 'الأقرب إليك' : 'Nearest',
                          style: TextStyle(
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          SizedBox(height: 12.h),
          Divider(height: 1, thickness: 1, color: _navy.withValues(alpha: 0.08)),
        ],
      ),
    );
  }

  Widget _buildEndpointRow({
    required String name,
    required String caption,
    required Color dotColor,
    required bool filled,
  }) {
    return Row(
      children: [
        Container(
          width: 11.r,
          height: 11.r,
          decoration: BoxDecoration(
            color: filled ? dotColor : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: dotColor, width: 2.5),
          ),
        ),
        SizedBox(width: 10.w),
        SizedBox(
          width: 40.w, // fits "From" / "من" on one line
          child: Text(
            caption,
            style: TextStyle(fontSize: 11.sp, color: _neutral),
          ),
        ),
        Expanded(
          child: Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5.sp,
              fontWeight: FontWeight.w700,
              color: _txtPrimary,
            ),
          ),
        ),
      ],
    );
  }

  // "أقرب رحلة: اليوم 06:00" / "Next trip: Wed 06:00"
  String? _nextDepartureLabel(bool isRtl) {
    final key = nextDeparture;
    if (key == null || key.length < 16) return null;
    final dt = DateTime.tryParse(key.substring(0, 10));
    if (dt == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = dt.difference(today).inDays;
    const ar = {1: 'الإثنين', 2: 'الثلاثاء', 3: 'الأربعاء', 4: 'الخميس', 5: 'الجمعة', 6: 'السبت', 7: 'الأحد'};
    const en = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};
    final day = diff == 0
        ? (isRtl ? 'اليوم' : 'Today')
        : diff == 1
            ? (isRtl ? 'بكرة' : 'Tomorrow')
            : (isRtl ? ar : en)[dt.weekday]!;
    return '${isRtl ? 'أقرب رحلة' : 'Next trip'}: $day ${Tools.to12h(key.substring(11, 16), isRtl ? 'ar' : 'en')}';
  }

  Widget _buildFactChip(IconData icon, String label, {bool navy = false}) {
    final Color bg = navy ? const Color(0xFFEEF4FF) : const Color(0xFFF0FDF4);
    final Color fg = navy ? _navy : const Color(0xFF15803D);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.sp, color: navy ? _navy : const Color(0xFF16A34A)),
            SizedBox(width: 4.w),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
