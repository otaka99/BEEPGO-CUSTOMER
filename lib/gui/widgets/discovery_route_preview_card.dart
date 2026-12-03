import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' as intl;
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/utils/app_theme.dart';

const _navy = AppTheme.primary;          // #082C69
const _gold = AppTheme.colorSecondary;   // #F5A114
const _txtPrimary = AppTheme.darkGrey;  // #081A38
const _neutral = AppTheme.normalGrey;    // #64748B

class DiscoveryRoutePreviewCard extends StatelessWidget {
  final String routeTitle;
  final String? routeSubtitle;
  final List<String> previewDates;
  final VoidCallback onTap;
  final ValueChanged<String>? onDateTap;
  final Widget? badge;
  final bool supportsRoundTrip;
  final IconData icon;

  const DiscoveryRoutePreviewCard({
    super.key,
    required this.routeTitle,
    this.routeSubtitle,
    required this.previewDates,
    required this.onTap,
    this.onDateTap,
    this.badge,
    this.supportsRoundTrip = false,
    this.icon = Icons.directions_bus_rounded,
  });

  bool _isToday(String dateStr) {
    try {
      final normalized = dateStr.trim().split(' ').first;
      final dt = DateTime.parse(normalized);
      final now = DateTime.now();
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    } catch (_) {
      return false;
    }
  }

  String _getDayName(String dateStr, BuildContext context) {
    try {
      final normalized = dateStr.trim().split(' ').first;
      final dt = DateTime.parse(normalized);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final target = DateTime(dt.year, dt.month, dt.day);
      final diff = target.difference(today).inDays;
      final isArabic = Localizations.localeOf(context).languageCode == 'ar';

      if (diff == 0) return isArabic ? 'اليوم' : 'Today';
      if (diff == 1) return isArabic ? 'غداً' : 'Tomorrow';
      final formatter = intl.DateFormat('EEEE', isArabic ? 'ar' : 'en');
      return formatter.format(dt);
    } catch (_) {
      return dateStr;
    }
  }

  String _getDateFormatted(String dateStr, BuildContext context) {
    try {
      final normalized = dateStr.trim().split(' ').first;
      final dt = DateTime.parse(normalized);
      final isArabic = Localizations.localeOf(context).languageCode == 'ar';
      final formatter = intl.DateFormat('d MMMM', isArabic ? 'ar' : 'en');
      return formatter.format(dt);
    } catch (_) {
      return dateStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF082C69).withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20.r),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(18.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Header Row: Icon, Route Title & Subtitle, Chevron
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 44.r,
                      height: 44.r,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFFFEDD5)),
                      ),
                      child: Center(
                        child: Icon(
                          icon,
                          color: _navy,
                          size: 22.sp,
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            routeTitle,
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                              color: _txtPrimary,
                            ),
                          ),
                          if (routeSubtitle != null && routeSubtitle!.isNotEmpty) ...[
                            SizedBox(height: 3.h),
                            Text(
                              routeSubtitle!,
                              style: TextStyle(
                                fontSize: 12.5.sp,
                                color: _neutral,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          if (supportsRoundTrip) ...[
                            SizedBox(height: 6.h),
                            const RoundTripBadge(compact: true),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      width: 34.r,
                      height: 34.r,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                          size: 18.sp,
                          color: _navy,
                        ),
                      ),
                    ),
                  ],
                ),

                // Optional Proximity / Matched badge
                if (badge != null) ...[
                  SizedBox(height: 10.h),
                  badge!,
                ],

                Padding(
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  child: const Divider(height: 1, color: Color(0xFFF1F5F9)),
                ),

                // Date Preview Section Header
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(6.r),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Icon(
                        Icons.calendar_month_rounded,
                        size: 16.sp,
                        color: const Color(0xFFD97706),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isRtl ? 'التواريخ المتاحة' : 'Available Dates',
                            style: TextStyle(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.bold,
                              color: _txtPrimary,
                            ),
                          ),
                          Text(
                            isRtl ? 'الأيام القادمة المتاحة لهذا الخط' : 'Upcoming dates available for this route',
                            style: TextStyle(
                              fontSize: 11.sp,
                              color: _neutral,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),

                // 2-Column Responsive Grid of Date Preview Tiles (Interactive)
                if (previewDates.isNotEmpty)
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10.h,
                      crossAxisSpacing: 10.w,
                      mainAxisExtent: 68.h,
                    ),
                    itemCount: previewDates.length,
                    itemBuilder: (context, idx) {
                      final dateStr = previewDates[idx];
                      final isToday = _isToday(dateStr);
                      final dayName = _getDayName(dateStr, context);
                      final dateFormatted = _getDateFormatted(dateStr, context);

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => onDateTap != null ? onDateTap!(dateStr) : onTap(),
                          borderRadius: BorderRadius.circular(14.r),
                          child: Ink(
                            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                            decoration: BoxDecoration(
                              color: isToday ? const Color(0xFFFFFBEB) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14.r),
                              border: Border.all(
                                color: isToday ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0),
                                width: isToday ? 1.4 : 1.0,
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    dayName,
                                    style: TextStyle(
                                      fontSize: 13.5.sp,
                                      fontWeight: FontWeight.bold,
                                      color: isToday ? const Color(0xFFB45309) : _txtPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  SizedBox(height: 3.h),
                                  Text(
                                    dateFormatted,
                                    style: TextStyle(
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w500,
                                      color: isToday ? const Color(0xFFD97706) : _neutral,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  )
                else
                  Text(
                    isRtl ? 'لا توجد رحلات قادمة حالياً' : 'No upcoming trips currently',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: _neutral,
                      fontStyle: FontStyle.italic,
                    ),
                  ),

                // Footer Clickable Hint Row
                SizedBox(height: 14.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isRtl ? 'استعرض الأيام والمواعيد' : 'View days and times',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                    Icon(
                      isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                      size: 18.sp,
                      color: _gold,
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
}
