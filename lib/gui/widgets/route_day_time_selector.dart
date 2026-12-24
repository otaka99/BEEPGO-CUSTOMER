import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' as intl;
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';

const _navy = AppTheme.primary;          // #082C69
const _gold = AppTheme.colorSecondary;   // #F5A114
const _txtPrimary = AppTheme.darkGrey;  // #081A38
const _neutral = AppTheme.normalGrey;    // #64748B

/// Departure time filters: morning and evening only (one definition for every screen).
enum ShuttleTimeFilter {
  all,
  early,   // morning: 00:00 <= t < 12:00 (الصباح)
  late,    // evening: 12:00 <= t < 24:00 (المساء)
}

/// Whether a departure hour (0-23) falls in a filter.
bool shuttleHourMatches(int hour, ShuttleTimeFilter filter) {
  switch (filter) {
    case ShuttleTimeFilter.early:
      return hour >= 0 && hour < 12;
    case ShuttleTimeFilter.late:
      return hour >= 12 && hour < 24;
    case ShuttleTimeFilter.all:
      return true;
  }
}

class RouteDayTimeSelector extends StatelessWidget {
  final List<TripOccurrenceItem> occurrences;
  final String? selectedDay;
  final TripOccurrenceItem? selectedOccurrence;
  final ValueChanged<String> onDayChanged;
  final ValueChanged<TripOccurrenceItem> onOccurrenceSelected;
  final String? emptyTimesMessage;
  final bool hidePastTimesToday;
  final bool useDepartureTimeOnly;
  final bool showPeriodFilter;
  final ShuttleTimeFilter selectedPeriod;
  final ValueChanged<ShuttleTimeFilter>? onPeriodChanged;
  final String? directionTitle;
  final IconData directionIcon;
  final bool Function(TripOccurrenceItem)? isOccurrenceEnabled;
  final String? dateTitle;

  const RouteDayTimeSelector({
    super.key,
    required this.occurrences,
    required this.selectedDay,
    required this.selectedOccurrence,
    required this.onDayChanged,
    required this.onOccurrenceSelected,
    this.emptyTimesMessage,
    this.hidePastTimesToday = true,
    this.useDepartureTimeOnly = true,
    this.showPeriodFilter = false,
    this.selectedPeriod = ShuttleTimeFilter.all,
    this.onPeriodChanged,
    this.directionTitle,
    this.directionIcon = Icons.arrow_forward_rounded,
    this.isOccurrenceEnabled,
    this.dateTitle,
  });

  bool _isPassedToday(TripOccurrenceItem occ, String todayStr, String currentTimeStr) {
    if (occ.plannedDate != todayStr) return false;
    final t = useDepartureTimeOnly ? occ.departureTime.trim() : occ.displayTime.trim();
    if (t.isEmpty) return false;
    final comparableTime = t.length == 5 ? '$t:00' : t;
    final comparableCurrent = currentTimeStr.length == 5 ? '$currentTimeStr:00' : currentTimeStr;
    return comparableTime.compareTo(comparableCurrent) <= 0;
  }

  bool _matchesPeriod(TripOccurrenceItem occ, ShuttleTimeFilter filter) {
    if (filter == ShuttleTimeFilter.all) return true;
    final rawTime = (useDepartureTimeOnly ? occ.departureTime : occ.displayTime).trim();
    if (rawTime.isEmpty) return false;
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(rawTime);
    if (match == null) return false;
    final hour = int.tryParse(match.group(1)!);
    if (hour == null) return false;
    return shuttleHourMatches(hour, filter);
  }

  /// Extract sorted unique available dates from occurrences.
  List<String> get availableDates {
    final now = DateTime.now();
    final todayStr = intl.DateFormat('yyyy-MM-dd').format(now);
    final currentTimeStr = intl.DateFormat('HH:mm:ss').format(now);

    final validDates = <String>{};
    for (var occ in occurrences) {
      if (occ.plannedDate.isEmpty) continue;
      // Skip past calendar days
      if (occ.plannedDate.compareTo(todayStr) < 0) continue;

      // On today, check if at least one occurrence hasn't passed
      if (hidePastTimesToday && occ.plannedDate == todayStr) {
        if (_isPassedToday(occ, todayStr, currentTimeStr)) {
          continue;
        }
      }
      validDates.add(occ.plannedDate);
    }
    return validDates.toList()..sort();
  }

  /// Get occurrences for currently selected day, with past times filtered if today.
  List<TripOccurrenceItem> get dayOccurrences {
    if (selectedDay == null || selectedDay!.isEmpty) return [];

    final now = DateTime.now();
    final todayStr = intl.DateFormat('yyyy-MM-dd').format(now);
    final currentTimeStr = intl.DateFormat('HH:mm:ss').format(now);

    return occurrences.where((occ) {
      if (occ.plannedDate != selectedDay) return false;
      if (hidePastTimesToday && occ.plannedDate == todayStr) {
        if (_isPassedToday(occ, todayStr, currentTimeStr)) {
          return false;
        }
      }
      if (showPeriodFilter) {
        if (!_matchesPeriod(occ, selectedPeriod)) {
          return false;
        }
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final timeA = useDepartureTimeOnly ? a.departureTime : a.displayTime;
        final timeB = useDepartureTimeOnly ? b.departureTime : b.displayTime;
        return timeA.compareTo(timeB);
      });
  }

  String _formatDateLabel(String dateStr, BuildContext context) {
    try {
      final now = DateTime.now();
      final dt = DateTime.parse(dateStr);
      final diffDays = dt.difference(DateTime(now.year, now.month, now.day)).inDays;

      final isArabic = Localizations.localeOf(context).languageCode == 'ar';
      if (diffDays == 0) return isArabic ? 'اليوم' : 'Today';
      if (diffDays == 1) return isArabic ? 'غداً' : 'Tomorrow';

      final formatter = intl.DateFormat(isArabic ? 'EEEE d MMMM' : 'EEE, d MMM', isArabic ? 'ar' : 'en');
      return formatter.format(dt);
    } catch (_) {
      return dateStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = availableDates;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final times = dayOccurrences;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Section 1: Day Selector ──────────────────────────────────
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 4.w),
          child: Row(
            children: [
              Icon(Icons.calendar_month_rounded, size: 18.sp, color: _navy),
              SizedBox(width: 8.w),
              Text(
                dateTitle ?? (isRtl ? 'عايز الرحلة يوم إيه؟' : 'Which day would you like to travel?'),
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: _txtPrimary,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 12.h),

        if (dates.isEmpty)
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              isRtl ? 'لا توجد مواعيد متاحة حالياً على هذا المسار' : 'No available departure dates currently.',
              style: TextStyle(fontSize: 13.sp, color: _neutral),
              textAlign: TextAlign.center,
            ),
          )
        else
          SizedBox(
            height: 64.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: dates.length,
              separatorBuilder: (_, __) => SizedBox(width: 10.w),
              itemBuilder: (context, idx) {
                final dStr = dates[idx];
                final isSelected = selectedDay == dStr;

                return InkWell(
                  onTap: () => onDayChanged(dStr),
                  borderRadius: BorderRadius.circular(16.r),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: isSelected ? _navy : Colors.white,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(
                        color: isSelected ? _navy : const Color(0xFFCBD5E1),
                        width: isSelected ? 1.5 : 1,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: _navy.withValues(alpha: 0.18),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isSelected) ...[
                              Icon(Icons.check_rounded, size: 13.sp, color: _gold),
                              SizedBox(width: 4.w),
                            ],
                            Text(
                              _formatDateLabel(dStr, context),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.sp,
                                color: isSelected ? Colors.white : _navy,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          dStr,
                          style: TextStyle(
                            fontSize: 11.sp,
                            color: isSelected ? Colors.white.withValues(alpha: 0.85) : _neutral,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

        if (showPeriodFilter && onPeriodChanged != null && dates.isNotEmpty) ...[
          SizedBox(height: 18.h),
          // ── Section: Trip Period Filter ─────────────────────────────
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            child: Row(
              children: [
                Icon(Icons.schedule_rounded, size: 16.sp, color: _navy),
                SizedBox(width: 8.w),
                Text(
                  isRtl ? 'فترة الرحلة' : 'Trip Period',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: _txtPrimary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 10.h),
          _buildPeriodFilterRow(context, isRtl),
        ],

        SizedBox(height: 20.h),

        // ── Section 2: Available Times Header ────────────────────────
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 4.w),
          child: Row(
            children: [
              Icon(directionTitle == null ? Icons.access_time_filled_rounded : directionIcon,
                  size: 18.sp, color: directionTitle == null ? _navy : _gold),
              SizedBox(width: 8.w),
              Text(
                directionTitle ?? (isRtl ? 'مواعيد انطلاق الرحلة المتاحة' : 'Available Departure Times'),
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: _txtPrimary,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 12.h),

        // ── Section 3: Time Cards Grid (2-Column Responsive Layout) ───
        if (selectedDay == null || selectedDay!.isEmpty || times.isEmpty)
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.event_busy_rounded, size: 36.r, color: _neutral.withValues(alpha: 0.6)),
                SizedBox(height: 8.h),
                Text(
                  (showPeriodFilter && selectedPeriod != ShuttleTimeFilter.all)
                      ? (isRtl ? 'لا توجد مواعيد متاحة في هذه الفترة' : 'No available times in this period')
                      : (emptyTimesMessage ?? (isRtl ? 'لا توجد مواعيد متاحة لهذا اليوم' : 'No available times for this day')),
                  style: TextStyle(fontSize: 13.sp, color: _neutral, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else if (directionTitle != null)
          ...times.map((occ) => _directionRow(context, occ, isRtl))
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final double cardSpacing = 10.w;
              // Strict 2-column width constraint so a single card never stretches across full screen
              final double cardWidth = (constraints.maxWidth - cardSpacing) / 2;

              return Wrap(
                spacing: cardSpacing,
                runSpacing: 10.h,
                children: times.map((occ) {
                  final isSelected = selectedOccurrence != null && selectedOccurrence!.plannedTripId == occ.plannedTripId;
                  final isSelectable = occ.isSelectable;
                  final isSoldOut = occ.hasBus && (occ.isSoldOut || (occ.availableSeats != null && occ.availableSeats! <= 0));
                  
                  final rawTime = useDepartureTimeOnly ? occ.departureTime : occ.displayTime;
                  final timeFormatted = Tools.formatEstimatedTime(rawTime);

                  String statusSubtext;
                  Color subtextColor;
                  if (isSoldOut) {
                    statusSubtext = isRtl ? 'اكتمل الحجز' : 'Sold Out';
                    subtextColor = Colors.red.shade400;
                  } else {
                    statusSubtext = occ.getSeatAvailabilityLabel(isArabic: isRtl);
                    subtextColor = isSelected ? Colors.white.withValues(alpha: 0.95) : const Color(0xFF166534);
                  }

                  return SizedBox(
                    width: cardWidth,
                    child: InkWell(
                      onTap: isSelectable ? () => onOccurrenceSelected(occ) : null,
                      borderRadius: BorderRadius.circular(12.r),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? _navy
                              : (isSelectable ? Colors.white : const Color(0xFFF8FAFC)),
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: isSelected
                                ? _navy
                                : (isSelectable ? _navy.withValues(alpha: 0.22) : const Color(0xFFE2E8F0)),
                            width: isSelected ? 1.8 : 1,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: _navy.withValues(alpha: 0.22),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.02),
                                    blurRadius: 3,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    timeFormatted,
                                    style: TextStyle(
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.bold,
                                      color: isSelected
                                          ? Colors.white
                                          : (isSelectable ? _txtPrimary : _neutral),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isSelected)
                                  Container(
                                    padding: EdgeInsets.all(2.r),
                                    decoration: const BoxDecoration(
                                      color: _gold,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.check_rounded,
                                      size: 11,
                                      color: Colors.white,
                                    ),
                                  ),
                              ],
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              statusSubtext,
                              style: TextStyle(
                                fontSize: 10.5.sp,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                color: isSelected ? Colors.white.withValues(alpha: 0.95) : subtextColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
      ],
    );
  }

  Widget _directionRow(BuildContext context, TripOccurrenceItem occ, bool isRtl) {
    final selected = selectedOccurrence?.plannedTripId == occ.plannedTripId;
    final enabled = occ.isSelectable && (isOccurrenceEnabled?.call(occ) ?? true);
    final arrival = occ.arrivalTime;
    final timeStyle = Theme.of(context).textTheme.titleSmall?.copyWith(
      color: _navy, fontWeight: FontWeight.bold,
    );
    return Padding(
      key: ValueKey(occ.plannedTripId),
      padding: EdgeInsets.only(bottom: 6.h),
      child: Material(
        color: selected ? _navy.withValues(alpha: 0.07) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10.r),
          side: BorderSide(color: selected ? _navy : const Color(0xFFE2E8F0)),
        ),
        child: ListTile(
          dense: true,
          enabled: enabled,
          selected: selected,
          onTap: enabled ? () => onOccurrenceSelected(occ) : null,
          leading: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? _navy : _neutral),
          title: Row(
            children: [
              Expanded(child: Text(Tools.formatEstimatedTime(occ.departureTime), style: timeStyle)),
              if (arrival != null && arrival.isNotEmpty) ...[
                Icon(Icons.arrow_forward_rounded, size: 15.r, color: _neutral),
                SizedBox(width: 10.w),
                Expanded(child: Text(Tools.formatEstimatedTime(arrival.split(' ').last), style: timeStyle)),
              ],
            ],
          ),
          subtitle: Text(occ.getSeatAvailabilityLabel(isArabic: isRtl)),
        ),
      ),
    );
  }

  Widget _buildPeriodFilterRow(BuildContext context, bool isRtl) {
    final filters = [
      {'filter': ShuttleTimeFilter.all, 'title': isRtl ? 'الكل' : 'All'},
      {'filter': ShuttleTimeFilter.early, 'title': isRtl ? 'الصباح' : 'Morning'},
      {'filter': ShuttleTimeFilter.late, 'title': isRtl ? 'المساء' : 'Evening'},
    ];

    return SizedBox(
      height: 38.h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: filters.length,
        separatorBuilder: (_, __) => SizedBox(width: 8.w),
        itemBuilder: (context, index) {
          final item = filters[index];
          final f = item['filter'] as ShuttleTimeFilter;
          final title = item['title'] as String;
          final isSelected = selectedPeriod == f;

          return InkWell(
            onTap: () => onPeriodChanged!(f),
            borderRadius: BorderRadius.circular(20.r),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
              decoration: BoxDecoration(
                color: isSelected ? _navy : Colors.white,
                borderRadius: BorderRadius.circular(20.r),
                border: Border.all(
                  color: isSelected ? _navy : const Color(0xFFCBD5E1),
                  width: isSelected ? 1.5 : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: _navy.withValues(alpha: 0.15),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 3,
                          offset: const Offset(0, 1),
                        ),
                      ],
              ),
              child: Center(
                child: Text(
                  title,
                  style: TextStyle(
                    color: isSelected ? Colors.white : _navy,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    fontSize: 12.5.sp,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
