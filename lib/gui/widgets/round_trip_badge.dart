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

  const RoundTripBadge({
    super.key,
    this.legLabel,
    this.compact = false,
    this.inverted = false,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl ||
        Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    final baseLabel = isRtl ? 'ذهاب وعودة' : 'ذهاب وعودة';
    final text = (legLabel != null && legLabel!.trim().isNotEmpty)
        ? '$baseLabel • ${legLabel!.trim()}'
        : baseLabel;

    final bgColor = inverted
        ? Colors.white.withValues(alpha: 0.16)
        : const Color(0xFFEFF6FF);
    final borderColor = inverted
        ? Colors.white.withValues(alpha: 0.35)
        : AppTheme.primary.withValues(alpha: 0.22);
    final fgColor = inverted ? Colors.white : AppTheme.primary;
    final iconColor = inverted ? const Color(0xFFFBBF24) : const Color(0xFFF58216);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8.w : 10.w,
        vertical: compact ? 3.5.h : 5.h,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.swap_horiz_rounded,
            size: compact ? 13.sp : 15.sp,
            color: iconColor,
          ),
          SizedBox(width: 4.w),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 10.5.sp : 11.5.sp,
                fontWeight: FontWeight.w800,
                color: fgColor,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
