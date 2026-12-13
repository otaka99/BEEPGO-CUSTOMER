import 'package:beepgo_customer/gui/widgets/route_day_time_selector.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/widgets/clock_text.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

const Color kBeepGoHeaderNavy = Color(0xFF082C69);
const Color kBeepGoHeaderDark = Color(0xFF051D47);
const Color kBeepGoOrange = Color(0xFFF5A114);
const Color kBeepGoPageBg = Color(0xFFF4F6FA);
const Color kBeepGoCardBorder = Color(0xFFE2E8F0);
const Color kBeepGoSelectedCardBg = Color(0xFFEEF5FF);

/// Converts dark navy pixels in `beepgo_logo.png` to crisp white while keeping
/// the brand orange (`Go` + road dashes) untouched on dark navy backgrounds.
const ColorFilter _kDarkBgLogoFilter = ColorFilter.matrix(<double>[
  1.0, 0.0, 2.4, 0.0, 0.0,
  0.0, 1.0, 2.1, 0.0, 0.0,
  0.0, 0.0, 2.5, 0.0, 0.0,
  0.0, 0.0, 0.0, 1.0, 0.0,
]);

bool beepGoMatchesPeriodFilter(
  TripOccurrenceItem occ,
  ShuttleTimeFilter filter, {
  bool useDepartureTimeOnly = true,
}) {
  if (filter == ShuttleTimeFilter.all) return true;
  final rawTime =
      (useDepartureTimeOnly ? occ.departureTime : occ.displayTime).trim();
  if (rawTime.isEmpty) return false;
  final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(rawTime);
  if (match == null) return false;
  final hour = int.tryParse(match.group(1)!);
  if (hour == null) return false;
  switch (filter) {
    case ShuttleTimeFilter.early:
      return hour >= 0 && hour < 12;
    case ShuttleTimeFilter.midday:
      return hour >= 12 && hour < 17;
    case ShuttleTimeFilter.late:
      return hour >= 17 && hour < 24;
    case ShuttleTimeFilter.all:
      return true;
  }
}

String formatArabicFullDate(String yyyyMmDd, {required bool isArabic}) {
  final dt = DateTime.tryParse(yyyyMmDd);
  if (dt == null) return yyyyMmDd;
  if (!isArabic) {
    const daysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const monthsEn = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${daysEn[dt.weekday - 1]}, ${dt.day} ${monthsEn[dt.month - 1]} ${dt.year}';
  }
  const daysAr = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  const monthsAr = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  return '${daysAr[dt.weekday - 1]} ${dt.day} ${monthsAr[dt.month - 1]} ${dt.year}';
}

({String weekday, String dayNum, String month}) splitDateCardParts(
  String yyyyMmDd, {
  required bool isArabic,
}) {
  final dt = DateTime.tryParse(yyyyMmDd);
  if (dt == null) {
    return (weekday: '', dayNum: yyyyMmDd, month: '');
  }
  if (!isArabic) {
    const daysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const monthsEn = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return (
      weekday: daysEn[dt.weekday - 1],
      dayNum: '${dt.day}',
      month: monthsEn[dt.month - 1],
    );
  }
  const daysAr = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  const monthsAr = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  return (
    weekday: daysAr[dt.weekday - 1],
    dayNum: '${dt.day}',
    month: monthsAr[dt.month - 1],
  );
}

/// Dark blue branded header with BeepGo logo, 4-step progress indicator,
/// clear title/subtitle, subtle skyline silhouette, and overlapping rounded
/// One-Way / Round-Trip selector (`MOBILE-01`).
class BeepGoDepartureHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final int currentStep;
  final int totalSteps;
  final bool roundTrip;
  final bool roundTripSupported;
  final bool roundTripLoading;
  final String? roundTripError;
  final VoidCallback? onRetryRoundTripSupport;
  final ValueChanged<bool> onModeChanged;
  final VoidCallback? onBack;
  final bool showModeSelector;

  const BeepGoDepartureHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.currentStep = 2,
    this.totalSteps = 4,
    required this.roundTrip,
    required this.roundTripSupported,
    this.roundTripLoading = false,
    this.roundTripError,
    this.onRetryRoundTripSupport,
    required this.onModeChanged,
    this.onBack,
    this.showModeSelector = true,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF0B3884),
                    kBeepGoHeaderNavy,
                    kBeepGoHeaderDark,
                  ],
                ),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: CustomPaint(
                painter: _SkylineSilhouettePainter(),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, showModeSelector ? 36.h : 22.h),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Top bar: Logo + Step Progress + Back Button
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // back on the leading side (right in Arabic), like every other page
                            _buildBackButton(context, isRtl),
                            Expanded(
                              child: Center(
                                child: _StepProgressIndicator(
                                  currentStep: currentStep,
                                  totalSteps: totalSteps,
                                  isArabic: isRtl,
                                ),
                              ),
                            ),
                            _buildBrandMark(),
                          ],
                        ),
                        SizedBox(height: 14.h),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19.sp,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: const Color(0xFFC5D6F0),
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (showModeSelector)
              Positioned(
                left: 20.w,
                right: 20.w,
                bottom: -23.h,
                child: BeepGoTripModePillSelector(
                  roundTrip: roundTrip,
                  roundTripSupported: roundTripSupported,
                  roundTripLoading: roundTripLoading,
                  onChanged: onModeChanged,
                ),
              ),
          ],
        ),
        SizedBox(height: showModeSelector ? 32.h : 12.h),
        if (roundTripError != null && roundTripError!.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 8.h),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: Colors.red.shade700,
                    size: 18.sp,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      roundTripError!,
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        color: Colors.red.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (onRetryRoundTripSupport != null)
                    TextButton.icon(
                      onPressed: onRetryRoundTripSupport,
                      icon: Icon(Icons.refresh_rounded, size: 15.sp),
                      label: Text(
                        isRtl ? 'إعادة المحاولة' : 'Retry',
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBrandMark() {
    return SizedBox(
      height: 32.h,
      child: ColorFiltered(
        colorFilter: _kDarkBgLogoFilter,
        child: Image.asset(
          'assets/images/beepgo_logo.png',
          height: 46.h,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Beep',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'Go',
                style: TextStyle(
                  color: kBeepGoOrange,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton(BuildContext context, bool isRtl) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      shape: CircleBorder(
        side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onBack ?? () => Navigator.maybePop(context),
        child: Padding(
          padding: EdgeInsets.all(8.r),
          // mirrors itself in Arabic
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
            size: 18.sp,
          ),
        ),
      ),
    );
  }
}

class _StepProgressIndicator extends StatelessWidget {
  final int currentStep;
  final int totalSteps;
  final bool isArabic;

  const _StepProgressIndicator({
    required this.currentStep,
    required this.totalSteps,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int step = 1; step <= totalSteps; step++) ...[
                _buildStepCircle(step),
                if (step < totalSteps)
                  Container(
                    width: 14.w,
                    height: 1.6,
                    color: step < currentStep
                        ? Colors.white.withValues(alpha: 0.85)
                        : Colors.white.withValues(alpha: 0.28),
                  ),
              ],
            ],
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          isArabic
              ? 'الخطوة $currentStep من $totalSteps'
              : 'Step $currentStep of $totalSteps',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.88),
            fontSize: 10.5.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildStepCircle(int step) {
    final isDone = step < currentStep;
    final isActive = step == currentStep;
    final bg = isDone
        ? Colors.white
        : (isActive ? kBeepGoOrange : Colors.white.withValues(alpha: 0.22));
    return Container(
      width: 22.r,
      height: 22.r,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: kBeepGoOrange.withValues(alpha: 0.45),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: isDone
          ? Icon(Icons.check_rounded, size: 14.sp, color: kBeepGoHeaderNavy)
          : Text(
              '$step',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
    );
  }
}

class _SkylineSilhouettePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;

    final baseY = size.height;
    final blocks = <(double, double, double)>[
      (0.00, 0.08, 28),
      (0.08, 0.05, 42),
      (0.13, 0.07, 22),
      (0.20, 0.06, 36),
      (0.26, 0.09, 18),
      (0.66, 0.08, 20),
      (0.74, 0.06, 38),
      (0.80, 0.07, 26),
      (0.87, 0.05, 46),
      (0.92, 0.08, 30),
    ];
    for (final (xFrac, wFrac, h) in blocks) {
      canvas.drawRect(
        Rect.fromLTWH(size.width * xFrac, baseY - h, size.width * wFrac, h),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Large rounded One-Way / Round-Trip selector matching the reference screenshot.
class BeepGoTripModePillSelector extends StatelessWidget {
  final bool roundTrip;
  final bool roundTripSupported;
  final bool roundTripLoading;
  final ValueChanged<bool> onChanged;

  const BeepGoTripModePillSelector({
    super.key,
    required this.roundTrip,
    required this.roundTripSupported,
    this.roundTripLoading = false,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Container(
      height: 48.h,
      padding: EdgeInsets.all(4.r),
      decoration: BoxDecoration(
        // grey track so the selected white pill stands out
        color: const Color(0xFFEEF1F6),
        borderRadius: BorderRadius.circular(28.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF082C69).withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeOptionPill(
              selected: roundTrip,
              enabled: roundTripSupported,
              loading: roundTripLoading,
              label: isRtl ? 'ذهاب وعودة' : 'Round trip',
              icon: Icons.swap_horiz_rounded,
              onTap: () {
                if (roundTripSupported) {
                  onChanged(true);
                } else if (!roundTripLoading) {
                  InAppBanner.show(title: isRtl ? 'خيار الذهاب والعودة غير متاح لهذا الخط حالياً' : 'Round trip is not available for this route', type: InAppBannerType.info);
                }
              },
            ),
          ),
          SizedBox(width: 4.w),
          Expanded(
            child: _ModeOptionPill(
              selected: !roundTrip,
              enabled: true,
              label: isRtl ? 'ذهاب فقط' : 'One way',
              icon: isRtl
                  ? Icons.arrow_back_rounded
                  : Icons.arrow_forward_rounded,
              onTap: () => onChanged(false),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeOptionPill extends StatelessWidget {
  final bool selected;
  final bool enabled;
  final bool loading;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _ModeOptionPill({
    required this.selected,
    required this.enabled,
    this.loading = false,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? kBeepGoHeaderNavy
        : (enabled ? const Color(0xFF1E293B) : const Color(0xFF94A3B8));
    return Material(
      color: selected ? Colors.white : Colors.transparent,
      elevation: selected ? 1.5 : 0,
      shadowColor: AppTheme.primary.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(24.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(24.r),
        onTap: onTap,
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading && !selected) ...[
                SizedBox(
                  width: 13.r,
                  height: 13.r,
                  child: const CircularProgressIndicator(strokeWidth: 1.8),
                ),
                SizedBox(width: 6.w),
              ] else ...[
                Icon(icon, size: 17.sp, color: fg),
                SizedBox(width: 6.w),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact route summary + horizontal date selection cards (`MOBILE-01`).
class BeepGoRouteDateSelectorCard extends StatelessWidget {
  final String originName;
  final String destinationName;
  final String fallbackRouteName;
  final String? primaryRouteTitle;
  final List<String> availableDates;
  final String? selectedDate;
  final ValueChanged<String> onDateSelected;
  final int? seatsCount;
  final int maxSeats;
  final bool seatsEnabled;
  final ValueChanged<int>? onSeatsChanged;
  final String? badgeSubtitle;
  /// When given (yyyy-MM-dd, consecutive), the picker shows exactly these days
  /// as one centred week; days missing from [availableDates] are disabled.
  final List<String>? weekDates;

  const BeepGoRouteDateSelectorCard({
    super.key,
    required this.originName,
    required this.destinationName,
    required this.fallbackRouteName,
    this.primaryRouteTitle,
    required this.availableDates,
    required this.selectedDate,
    required this.onDateSelected,
    this.seatsCount,
    this.maxSeats = 14,
    this.seatsEnabled = true,
    this.onSeatsChanged,
    this.badgeSubtitle,
    this.weekDates,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final hasEndpoints = originName.trim().isNotEmpty && destinationName.trim().isNotEmpty;
    final explicitPrimary = primaryRouteTitle?.trim() ?? '';
    final endpointsText = hasEndpoints
        ? (isRtl
              ? '${originName.trim()} ← ${destinationName.trim()}'
              : '${originName.trim()} → ${destinationName.trim()}')
        : '';
    final displayRoute = explicitPrimary.isNotEmpty
        ? explicitPrimary
        : (endpointsText.isNotEmpty ? endpointsText : fallbackRouteName);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: kBeepGoCardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38.r,
                height: 38.r,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF4FF),
                  borderRadius: BorderRadius.circular(11.r),
                ),
                child: Icon(
                  Icons.directions_bus_filled_rounded,
                  color: kBeepGoHeaderNavy,
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayRoute,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.darkGrey,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Wrap(
                      spacing: 10.w,
                      runSpacing: 4.h,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (selectedDate != null && selectedDate!.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 13.sp,
                                color: AppTheme.normalGrey,
                              ),
                              SizedBox(width: 4.w),
                              Flexible(
                                child: Text(
                                  formatArabicFullDate(
                                    selectedDate!,
                                    isArabic: isRtl,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5.sp,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.normalGrey,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        if (badgeSubtitle != null && badgeSubtitle!.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.workspace_premium_rounded,
                                size: 14.sp,
                                color: kBeepGoOrange,
                              ),
                              SizedBox(width: 3.w),
                              Flexible(
                                child: Text(
                                  badgeSubtitle!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5.sp,
                                    fontWeight: FontWeight.w700,
                                    color: kBeepGoHeaderNavy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          // passengers on their own row so the route name and date get the full width
          if (seatsCount != null && onSeatsChanged != null) ...[
            SizedBox(height: 10.h),
            Row(
              children: [
                Icon(Icons.people_alt_rounded, size: 16.sp, color: AppTheme.normalGrey),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    isRtl ? 'عدد الركاب' : 'Passengers',
                    style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w700, color: AppTheme.darkGrey),
                  ),
                ),
                _CompactSeatsStepper(
                  seats: seatsCount!,
                  maxSeats: maxSeats,
                  enabled: seatsEnabled,
                  isArabic: isRtl,
                  onChanged: onSeatsChanged!,
                ),
              ],
            ),
          ],
          SizedBox(height: 12.h),
          if (weekDates != null && weekDates!.isNotEmpty)
            _BeepGoWeekRow(
              weekDates: weekDates!,
              availableDates: availableDates,
              selectedDate: selectedDate,
              onDateSelected: onDateSelected,
              isArabic: isRtl,
            )
          else if (availableDates.isEmpty)
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 12.w),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Text(
                isRtl
                    ? 'لا توجد أيام متاحة حالياً لهذا الخط'
                    : 'No available dates for this route',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5.sp,
                  color: AppTheme.normalGrey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            SizedBox(
              height: 82.h,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: availableDates.length,
                separatorBuilder: (_, _) => SizedBox(width: 8.w),
                itemBuilder: (context, index) {
                  final d = availableDates[index];
                  final selected = d == selectedDate;
                  final parts = splitDateCardParts(d, isArabic: isRtl);
                  return GestureDetector(
                    onTap: () => onDateSelected(d),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 68.w,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.gold
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14.r),
                        border: Border.all(
                          color: selected
                              ? AppTheme.gold
                              : kBeepGoCardBorder,
                          width: selected ? 1.5 : 1,
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: AppTheme.gold.withValues(
                                    alpha: 0.30,
                                  ),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Stack(
                        children: [
                          Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 4.w,
                                vertical: 4.h,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      parts.weekday,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5.sp,
                                        fontWeight: FontWeight.w600,
                                        color: selected
                                            ? kBeepGoHeaderNavy.withValues(alpha: 0.85)
                                            : AppTheme.normalGrey,
                                      ),
                                    ),
                                    SizedBox(height: 2.h),
                                    Text(
                                      parts.dayNum,
                                      style: TextStyle(
                                        fontSize: 18.sp,
                                        fontWeight: FontWeight.w800,
                                        height: 1.1,
                                        color: selected
                                            ? kBeepGoHeaderNavy
                                            : AppTheme.darkGrey,
                                      ),
                                    ),
                                    SizedBox(height: 2.h),
                                    Text(
                                      parts.month,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5.sp,
                                        fontWeight: FontWeight.w600,
                                        color: selected
                                            ? kBeepGoHeaderNavy.withValues(alpha: 0.85)
                                            : AppTheme.normalGrey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (selected)
                            Positioned(
                              top: 5.r,
                              left: isRtl ? 5.r : null,
                              right: isRtl ? null : 5.r,
                              child: Container(
                                width: 16.r,
                                height: 16.r,
                                decoration: const BoxDecoration(
                                  color: kBeepGoHeaderNavy,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 11.sp,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// The next 7 running days in one row: equal cells on a light track, the
/// selected day a white pill (never gold), days without a bookable trip faded.
class _BeepGoWeekRow extends StatelessWidget {
  final List<String> weekDates;
  final List<String> availableDates;
  final String? selectedDate;
  final ValueChanged<String> onDateSelected;
  final bool isArabic;

  const _BeepGoWeekRow({
    required this.weekDates,
    required this.availableDates,
    required this.selectedDate,
    required this.onDateSelected,
    required this.isArabic,
  });

  static const _ar = {1: 'إثنين', 2: 'ثلاثاء', 3: 'أربعاء', 4: 'خميس', 5: 'جمعة', 6: 'سبت', 7: 'أحد'};
  static const _en = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};

  @override
  Widget build(BuildContext context) {
    final hasAny = weekDates.any(availableDates.contains);
    return Column(
      children: [
        Row(
          children: [
            for (int i = 0; i < weekDates.length; i++) ...[
              if (i > 0) SizedBox(width: 5.w),
              Expanded(child: _cell(weekDates[i], weekDates[i] == _today())),
            ],
          ],
        ),
        if (!hasAny) ...[
          SizedBox(height: 10.h),
          Text(
            isArabic
                ? 'لا توجد رحلات على هذا الخط في الأيام القادمة'
                : 'No trips on this route in the coming days',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: AppTheme.normalGrey,
            ),
          ),
        ],
      ],
    );
  }

  static String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  Widget _cell(String date, bool isToday) {
    final dt = DateTime.tryParse(date);
    final enabled = availableDates.contains(date);
    final selected = enabled && date == selectedDate;
    final weekday = dt == null ? '' : (isToday ? (isArabic ? 'اليوم' : 'Today') : (isArabic ? _ar : _en)[dt.weekday]!);
    final Color bg = selected
        ? Colors.white
        : (enabled ? const Color(0xFFEEF1F6) : const Color(0xFFF7F8FB));
    final Color fg = selected
        ? kBeepGoHeaderNavy
        : (enabled ? AppTheme.darkGrey : const Color(0xFFB8C2D0));
    return GestureDetector(
      onTap: enabled ? () => onDateSelected(date) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 66.h,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: selected ? kBeepGoHeaderNavy : Colors.transparent,
            width: selected ? 1.6 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: kBeepGoHeaderNavy.withValues(alpha: 0.12),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 3.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  weekday,
                  style: TextStyle(
                    fontSize: 10.sp,
                    fontWeight: FontWeight.w700,
                    color: selected ? kBeepGoHeaderNavy : (isToday && enabled ? kBeepGoHeaderNavy : fg),
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  dt == null ? '' : '${dt.day}',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    color: fg,
                  ),
                ),
                SizedBox(height: 3.h),
                Container(
                  width: 5.r,
                  height: 5.r,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: enabled
                        ? (selected ? kBeepGoHeaderNavy : const Color(0xFF16A34A))
                        : Colors.transparent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactSeatsStepper extends StatelessWidget {
  final int seats;
  final int maxSeats;
  final bool enabled;
  final bool isArabic;
  final ValueChanged<int> onChanged;

  const _CompactSeatsStepper({
    required this.seats,
    required this.maxSeats,
    required this.enabled,
    required this.isArabic,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final label = isArabic
        ? (seats == 1 ? '1 راكب' : '$seats ركاب')
        : (seats == 1 ? '1 seat' : '$seats seats');
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: kBeepGoCardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepBtn(
            icon: Icons.remove_rounded,
            onTap: enabled && seats > 1 ? () => onChanged(seats - 1) : null,
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 6.w),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.person_outline_rounded,
                  size: 14.sp,
                  color: kBeepGoHeaderNavy,
                ),
                SizedBox(width: 2.w),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.darkGrey,
                  ),
                ),
              ],
            ),
          ),
          _stepBtn(
            icon: Icons.add_rounded,
            onTap: enabled && seats < maxSeats
                ? () => onChanged(seats + 1)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _stepBtn({required IconData icon, VoidCallback? onTap}) {
    final active = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8.r),
      child: Container(
        width: 22.r,
        height: 22.r,
        decoration: BoxDecoration(
          color: active ? Colors.white : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(7.r),
          border: Border.all(
            color: active ? kBeepGoCardBorder : Colors.transparent,
          ),
        ),
        child: Icon(
          icon,
          size: 14.sp,
          color: active ? kBeepGoHeaderNavy : const Color(0xFFCBD5E1),
        ),
      ),
    );
  }
}

/// Dedicated Outbound or Return departures section card with independent
/// time-period filters and price-free departure cards (`MOBILE-01`, `MOBILE-02`).
class BeepGoDirectionDeparturesSection extends StatelessWidget {
  final String title;
  final bool isReturnDirection;
  final List<TripOccurrenceItem> occurrences;
  final TripOccurrenceItem? selectedOccurrence;
  final ShuttleTimeFilter selectedPeriod;
  final ValueChanged<ShuttleTimeFilter> onPeriodChanged;
  final ValueChanged<TripOccurrenceItem> onOccurrenceSelected;
  final bool Function(TripOccurrenceItem)? isOccurrenceEnabled;
  final String? fallbackOriginName;
  final String? fallbackDestinationName;
  final String emptyMessage;
  final List<String>? returnDates;
  final String? selectedReturnDate;
  final ValueChanged<String>? onReturnDateChanged;
  final Widget? customBody;
  /// B-04: "notify me if a seat opens" on a full departure
  final ValueChanged<TripOccurrenceItem>? onNotifyMe;

  const BeepGoDirectionDeparturesSection({
    super.key,
    required this.title,
    this.isReturnDirection = false,
    this.occurrences = const [],
    this.selectedOccurrence,
    required this.selectedPeriod,
    required this.onPeriodChanged,
    required this.onOccurrenceSelected,
    this.isOccurrenceEnabled,
    this.fallbackOriginName,
    this.fallbackDestinationName,
    this.emptyMessage = 'لا توجد مواعيد متاحة في هذه الفترة',
    this.onNotifyMe,
    this.returnDates,
    this.selectedReturnDate,
    this.onReturnDateChanged,
    this.customBody,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final dirArrow = isReturnDirection
        ? (isRtl ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded)
        : (isRtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: kBeepGoCardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title Row
          Row(
            children: [
              Container(
                width: 8.r,
                height: 8.r,
                decoration: const BoxDecoration(
                  color: kBeepGoOrange,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: 7.w),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5.sp,
                    fontWeight: FontWeight.w800,
                    color: kBeepGoHeaderNavy,
                  ),
                ),
              ),
              SizedBox(width: 5.w),
              Icon(dirArrow, size: 17.sp, color: kBeepGoHeaderNavy),
            ],
          ),
          if (customBody != null) ...[
            SizedBox(height: 12.h),
            customBody!,
          ] else ...[
            if (returnDates != null &&
                returnDates!.length > 1 &&
                onReturnDateChanged != null) ...[
              SizedBox(height: 10.h),
              SizedBox(
                height: 34.h,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: returnDates!.length,
                  separatorBuilder: (_, _) => SizedBox(width: 6.w),
                  itemBuilder: (context, idx) {
                    final d = returnDates![idx];
                    final sel = d == selectedReturnDate;
                    final parts = splitDateCardParts(d, isArabic: isRtl);
                    return ChoiceChip(
                      selected: sel,
                      onSelected: (_) => onReturnDateChanged!(d),
                      selectedColor: kBeepGoHeaderNavy,
                      backgroundColor: const Color(0xFFF8FAFC),
                      labelStyle: TextStyle(
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w700,
                        color: sel ? Colors.white : AppTheme.darkGrey,
                      ),
                      label: Text(
                        '${parts.weekday} ${parts.dayNum} ${parts.month}',
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                        side: BorderSide(
                          color: sel ? kBeepGoHeaderNavy : kBeepGoCardBorder,
                        ),
                      ),
                      showCheckmark: false,
                    );
                  },
                ),
              ),
            ],
            SizedBox(height: 10.h),
            _TimePeriodFilterRow(
              selectedPeriod: selectedPeriod,
              isArabic: isRtl,
              onChanged: onPeriodChanged,
            ),
            SizedBox(height: 12.h),
            if (occurrences.isEmpty)
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(vertical: 20.h, horizontal: 12.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 26.sp,
                      color: AppTheme.normalGrey,
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      emptyMessage,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        color: AppTheme.normalGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              Column(
                children: [
                  for (int i = 0; i < occurrences.length; i++) ...[
                    BeepGoDepartureOptionCard(
                      occurrence: occurrences[i],
                      selected:
                          selectedOccurrence?.plannedTripId ==
                          occurrences[i].plannedTripId,
                      enabled:
                          occurrences[i].isSelectable &&
                          (isOccurrenceEnabled?.call(occurrences[i]) ?? true),
                      fallbackOriginName: fallbackOriginName,
                      fallbackDestinationName: fallbackDestinationName,
                      onTap: () => onOccurrenceSelected(occurrences[i]),
                      onNotifyMe: onNotifyMe == null ? null : () => onNotifyMe!(occurrences[i]),
                    ),
                    // round-trip mode greys out departures without a matching return: say why
                    if (occurrences[i].isSelectable &&
                        !(isOccurrenceEnabled?.call(occurrences[i]) ?? true))
                      Padding(
                        padding: EdgeInsetsDirectional.only(start: 6.w, top: 4.h),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline_rounded, size: 13.sp, color: AppTheme.normalGrey),
                            SizedBox(width: 4.w),
                            Expanded(
                              child: Text(
                                Directionality.of(context) == TextDirection.rtl
                                    ? 'لا توجد رحلة عودة مناسبة بعد هذا الموعد'
                                    : 'No matching return trip after this time',
                                style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (i < occurrences.length - 1) SizedBox(height: 10.h),
                  ],
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _TimePeriodFilterRow extends StatelessWidget {
  final ShuttleTimeFilter selectedPeriod;
  final bool isArabic;
  final ValueChanged<ShuttleTimeFilter> onChanged;

  const _TimePeriodFilterRow({
    required this.selectedPeriod,
    required this.isArabic,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final options = <(ShuttleTimeFilter, String, IconData?)>[
      (ShuttleTimeFilter.all, isArabic ? 'الكل' : 'All', null),
      (
        ShuttleTimeFilter.early,
        isArabic ? 'الصباح' : 'Morning',
        Icons.wb_sunny_outlined,
      ),
      (
        ShuttleTimeFilter.midday,
        isArabic ? 'منتصف اليوم' : 'Midday',
        Icons.light_mode_rounded,
      ),
      (
        ShuttleTimeFilter.late,
        isArabic ? 'المساء' : 'Evening',
        Icons.nightlight_round,
      ),
    ];

    // one segmented control: every period stays visible on narrow screens
    return Container(
      padding: EdgeInsets.all(4.r),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F4F9),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          for (int i = 0; i < options.length; i++)
            Expanded(child: _buildChip(options[i].$1, options[i].$2, options[i].$3)),
        ],
      ),
    );
  }

  Widget _buildChip(ShuttleTimeFilter filter, String label, IconData? icon) {
    final selected = filter == selectedPeriod;
    return InkWell(
      borderRadius: BorderRadius.circular(10.r),
      onTap: () => onChanged(filter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9.r),
          boxShadow: selected
              ? [BoxShadow(color: kBeepGoHeaderNavy.withValues(alpha: 0.10), blurRadius: 6, offset: const Offset(0, 2))]
              : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14.sp,
                color: selected
                    ? const Color(0xFFD97706)
                    : const Color(0xFF64748B),
              ),
              SizedBox(width: 4.w),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? kBeepGoHeaderNavy : const Color(0xFF475569),
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }
}

/// Price-free departure selection card matching `media_1796218343331_7fb65350.png`
/// (`MOBILE-01`: strictly NO prices anywhere on departure selection screen).
class BeepGoDepartureOptionCard extends StatelessWidget {
  final TripOccurrenceItem occurrence;
  final bool selected;
  final bool enabled;
  final String? fallbackOriginName;
  final String? fallbackDestinationName;
  final VoidCallback onTap;
  final VoidCallback? onNotifyMe;

  const BeepGoDepartureOptionCard({
    super.key,
    required this.occurrence,
    required this.selected,
    this.enabled = true,
    this.fallbackOriginName,
    this.fallbackDestinationName,
    required this.onTap,
    this.onNotifyMe,
  });

  bool get _isFull =>
      occurrence.hasBus &&
      (occurrence.isSoldOut ||
          (occurrence.availableSeats != null && occurrence.availableSeats! <= 0));

  @override
  Widget build(BuildContext context) {
    final card = _buildCard(context);
    if (!_isFull || onNotifyMe == null) return card;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    // B-03 / B-04: say why it is full and offer an alert when protected seats open
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card,
        Padding(
          padding: EdgeInsets.only(top: 6.h),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  isRtl
                      ? 'محجوزة بالكامل لمشتركين وحجوزات مؤكدة'
                      : 'Fully booked by subscribers and confirmed bookings',
                  style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                ),
              ),
              TextButton.icon(
                onPressed: onNotifyMe,
                icon: Icon(Icons.notifications_active_outlined, size: 16.sp),
                label: Text(
                  isRtl ? 'نبّهني لو فتح مكان' : 'Notify me',
                  style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _compactSeatsText(bool isArabic) {
    if (!isArabic) {
      return occurrence.getSeatAvailabilityLabel(isArabic: false);
    }
    if (occurrence.hasBus &&
        (occurrence.isSoldOut ||
            (occurrence.availableSeats != null &&
                occurrence.availableSeats! <= 0))) {
      return 'اكتمل الحجز';
    }
    final s = occurrence.availableSeats;
    if (s == null || !occurrence.hasBus) {
      return 'متاح للحجز';
    }
    if (s == 1) return '1 مقعد';
    if (s == 2) return '2 مقاعد';
    if (s == 3) return '3 مقاعد';
    return '+3 مقاعد';
  }

  Widget _buildCard(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final depTime = occurrence.formattedDepartureTime;
    final arrTime = occurrence.formattedArrivalTime;
    final durationMins = occurrence.computedDurationMinutes;
    final origin = (occurrence.originStopName?.trim().isNotEmpty == true)
        ? occurrence.originStopName!.trim()
        : (fallbackOriginName?.trim() ?? '');
    final destination =
        (occurrence.destinationStopName?.trim().isNotEmpty == true)
        ? occurrence.destinationStopName!.trim()
        : (fallbackDestinationName?.trim() ?? '');
    return Opacity(
      opacity: enabled ? 1.0 : 0.48,
      child: Material(
        color: selected ? kBeepGoSelectedCardBg : Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(14.r),
          onTap: enabled ? onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(
                color: selected ? kBeepGoHeaderNavy : kBeepGoCardBorder,
                width: selected ? 1.6 : 1.0,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Radio Selection Indicator
                Container(
                  width: 20.r,
                  height: 20.r,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? kBeepGoHeaderNavy
                          : const Color(0xFF94A3B8),
                      width: selected ? 2.0 : 1.5,
                    ),
                  ),
                  child: selected
                      ? Center(
                          child: Container(
                            width: 10.r,
                            height: 10.r,
                            decoration: const BoxDecoration(
                              color: kBeepGoHeaderNavy,
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      : null,
                ),
                SizedBox(width: 10.w),

                // Departure & Expected Arrival Times + Endpoints
                Expanded(
                  flex: 5,
                  child: Row(
                    children: [
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ClockText(
                              depTime,
                              style: TextStyle(
                                fontSize: 15.5.sp,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.darkGrey,
                                height: 1.15,
                              ),
                            ),
                            if (origin.isNotEmpty) ...[
                              SizedBox(height: 2.h),
                              Text(
                                origin,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: AppTheme.normalGrey,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (arrTime != null || destination.isNotEmpty) ...[
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6.w),
                          child: Icon(
                            isRtl
                                ? Icons.arrow_back_rounded
                                : Icons.arrow_forward_rounded,
                            size: 15.sp,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ClockText(
                                arrTime ?? '—:—',
                                style: TextStyle(
                                  fontSize: 15.5.sp,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.darkGrey,
                                  height: 1.15,
                                ),
                              ),
                              if (destination.isNotEmpty) ...[
                                SizedBox(height: 2.h),
                                Text(
                                  destination,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    color: AppTheme.normalGrey,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Duration Column (when supported)
                if (durationMins != null) ...[
                  SizedBox(width: 6.w),
                  Flexible(
                    flex: 2,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.access_time_rounded,
                                size: 12.sp,
                                color: const Color(0xFF475569),
                              ),
                              SizedBox(width: 3.w),
                              Text(
                                isRtl
                                    ? '$durationMins دقيقة'
                                    : '$durationMins min',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF334155),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                SizedBox(width: 8.w),

                // Available Seats Column (STRICTLY NO PRICE!)
                Flexible(
                  flex: 3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // seats as one pill: the label alone says what it is
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: !enabled ? const Color(0xFFF1F4F9) : const Color(0xFFEEF2FA),
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                          child: Text(
                            _compactSeatsText(isRtl),
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              fontWeight: FontWeight.w800,
                              color: !enabled ? AppTheme.normalGrey : kBeepGoHeaderNavy,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sticky bottom selection summary + vibrant orange continuation button (`MOBILE-01`).
/// Strictly displays NO prices before stop selection.
class BeepGoDepartureBottomBar extends StatelessWidget {
  final bool roundTrip;
  final TripOccurrenceItem? outboundSelection;
  final TripOccurrenceItem? returnSelection;
  final bool canContinue;
  final String buttonLabel;
  final VoidCallback onContinue;

  const BeepGoDepartureBottomBar({
    super.key,
    required this.roundTrip,
    required this.outboundSelection,
    required this.returnSelection,
    required this.canContinue,
    required this.buttonLabel,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    String summaryTitle;
    String summarySubtitle;
    if (roundTrip) {
      if (outboundSelection != null && returnSelection != null) {
        summaryTitle = isRtl ? 'رحلتان محددتان' : '2 departures selected';
        summarySubtitle = isRtl
            ? 'ذهاب (${outboundSelection!.formattedDepartureTime}) + عودة (${returnSelection!.formattedDepartureTime})'
            : 'Outbound (${outboundSelection!.formattedDepartureTime}) + Return (${returnSelection!.formattedDepartureTime})';
      } else if (outboundSelection != null) {
        summaryTitle = isRtl ? 'تم تحديد رحلة الذهاب' : 'Outbound selected';
        summarySubtitle = isRtl
            ? 'اختر موعد رحلة العودة للمتابعة'
            : 'Select a return departure to continue';
      } else {
        summaryTitle = isRtl ? 'رحلة ذهاب وعودة' : 'Round trip';
        summarySubtitle = isRtl
            ? 'اختر موعد الذهاب ثم موعد العودة'
            : 'Select outbound and return times';
      }
    } else {
      if (outboundSelection != null) {
        summaryTitle = isRtl ? 'رحلة محددة' : '1 departure selected';
        summarySubtitle = isRtl
            ? 'ذهاب فقط • ${outboundSelection!.formattedDepartureTime}'
            : 'One way • ${outboundSelection!.formattedDepartureTime}';
      } else {
        summaryTitle = isRtl ? 'لم يتم اختيار موعد' : 'No departure selected';
        summarySubtitle = isRtl
            ? 'اختر موعد الانطلاق للمتابعة'
            : 'Choose a departure time to continue';
      }
    }

    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 14.h),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(7.r),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF4FF),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Icon(
                    Icons.confirmation_number_outlined,
                    size: 18.sp,
                    color: kBeepGoHeaderNavy,
                  ),
                ),
                SizedBox(width: 9.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summaryTitle,
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.darkGrey,
                        ),
                      ),
                      Text(
                        summarySubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.normalGrey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 11.h),
            SizedBox(
              width: double.infinity,
              height: 50.h,
              child: ElevatedButton(
                onPressed: canContinue ? onContinue : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.gold,
                  disabledBackgroundColor: const Color(0xFFE6EBF2),
                  foregroundColor: Colors.white,
                  disabledForegroundColor: const Color(0xFF8A97A8),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        buttonLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Icon(
                      isRtl
                          ? Icons.arrow_back_rounded
                          : Icons.arrow_forward_rounded,
                      size: 19.sp,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
