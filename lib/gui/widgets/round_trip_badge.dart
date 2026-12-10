import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Compact BeepGo Round Trip (`ذهاب وعودة`) pill badge (`MOBILE-03`).
///
/// Used across:
/// - Eligible ordinary Shuttle route & trip cards
/// - Eligible subscription route & plan cards
/// - Purchased Round Trip subscriptions in My Subscriptions
/// - Confirmed Round Trip bookings in My Bookings
class RoundTripBadge extends StatelessWidget {
  final String? legLabel;
  final bool compact;
  final bool inverted;
  /// One-way variant ("ذهاب فقط" / "One way"): white pill, navy outline, so every
  /// route or trip carries one of the two labels.
  final bool oneWay;

  const RoundTripBadge({
    super.key,
    this.legLabel,
    this.compact = false,
    this.inverted = false,
    this.oneWay = false,
  });

  @override
  Widget build(BuildContext context) {
    final leg = legLabel?.trim() ?? '';
    // Arabic or English, following the app language
    final bool ar = Localizations.maybeLocaleOf(context)?.languageCode == 'ar' ||
        (Localizations.maybeLocaleOf(context) == null && Directionality.of(context) == TextDirection.rtl);
    final String label = oneWay ? (ar ? 'ذهاب فقط' : 'One way') : (ar ? 'ذهاب وعودة' : 'Round trip');
    // round trip: navy pill, gold two-way icon, white label; on navy surfaces it flips to gold.
    // one way: white pill with navy outline and text (on navy surfaces: translucent white).
    final Color pillBg = oneWay
        ? (inverted ? Colors.white.withValues(alpha: 0.14) : Colors.white)
        : (inverted ? AppTheme.gold : AppTheme.primary);
    final Color labelFg = oneWay
        ? (inverted ? Colors.white : AppTheme.primary)
        : (inverted ? AppTheme.primary : Colors.white);
    final Color iconFg = oneWay
        ? AppTheme.gold
        : (inverted ? AppTheme.primary : AppTheme.gold);
    final double fs = compact ? 11.sp : 12.sp;

    return Semantics(
      label: oneWay
          ? (ar ? 'رحلة ذهاب فقط' : 'One-way trip')
          : ar
              ? (leg.isEmpty ? 'رحلة ذهاب وعودة' : 'رحلة ذهاب وعودة، $leg')
              : (leg.isEmpty ? 'Round trip' : 'Round trip, $leg'),
      // in tight cards the whole pill scales down rather than cutting the words
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Container(
        padding: EdgeInsetsDirectional.fromSTEB(
          compact ? 8.w : 10.w,
          compact ? 3.h : 4.h,
          leg.isEmpty ? (compact ? 9.w : 11.w) : 3.w,
          compact ? 3.h : 4.h,
        ),
        decoration: BoxDecoration(
          color: pillBg,
          borderRadius: BorderRadius.circular(20.r),
          border: oneWay
              ? Border.all(color: inverted ? Colors.white.withValues(alpha: 0.5) : AppTheme.primary.withValues(alpha: 0.35))
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              oneWay
                  ? (Directionality.of(context) == TextDirection.rtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded)
                  : Icons.sync_alt_rounded,
              size: compact ? 13.sp : 15.sp,
              color: iconFg,
            ),
            SizedBox(width: 5.w),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(fontSize: fs, fontWeight: FontWeight.w800, color: labelFg, height: 1.15),
            ),
            if (leg.isNotEmpty && !oneWay) ...[
              SizedBox(width: 6.w),
              Container(
                  padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 1.5.h),
                  decoration: BoxDecoration(
                    color: inverted ? AppTheme.primary : AppTheme.gold,
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    leg,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: fs,
                      fontWeight: FontWeight.w800,
                      color: inverted ? Colors.white : AppTheme.primary,
                      height: 1.15,
                    ),
                  ),
              ),
            ],
          ],
        ),
      ),
      ),
    );
  }
}
