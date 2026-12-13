import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

enum TripTypeFilterValue { all, oneWay, roundTrip }

extension TripTypeFilterMatch on TripTypeFilterValue {
  /// Whether a route that does (or doesn't) offer round trips passes this filter.
  bool accepts(bool supportsRoundTrip) {
    switch (this) {
      case TripTypeFilterValue.all:
        return true;
      case TripTypeFilterValue.oneWay:
        return !supportsRoundTrip;
      case TripTypeFilterValue.roundTrip:
        return supportsRoundTrip;
    }
  }
}

/// Segmented "All / One way / Round trip" filter for the route lists
/// (booking and subscription). Selected segment is gold with navy text.
class TripTypeFilter extends StatelessWidget {
  final TripTypeFilterValue value;
  final ValueChanged<TripTypeFilterValue> onChanged;

  const TripTypeFilter({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    final items = <(TripTypeFilterValue, IconData, String)>[
      (TripTypeFilterValue.all, Icons.apps_rounded, ar ? 'الكل' : 'All'),
      (TripTypeFilterValue.oneWay, ar ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded, ar ? 'ذهاب فقط' : 'One way'),
      (TripTypeFilterValue.roundTrip, Icons.sync_alt_rounded, ar ? 'ذهاب وعودة' : 'Round trip'),
    ];
    return Container(
      padding: EdgeInsets.all(4.r),
      decoration: BoxDecoration(
        // grey track so the selected white pill stands out
        color: const Color(0xFFEEF1F6),
        borderRadius: BorderRadius.circular(14.r),
      ),
      child: Row(
        children: [
          for (final (v, icon, label) in items)
            Expanded(
              child: Semantics(
                selected: v == value,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(v),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 36.h,
                    decoration: BoxDecoration(
                      color: v == value ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(10.r),
                      boxShadow: v == value ? [BoxShadow(color: AppTheme.primary.withValues(alpha: 0.12), blurRadius: 6, offset: const Offset(0, 2))] : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 15.sp, color: v == value ? AppTheme.primary : AppTheme.normalGrey),
                        SizedBox(width: 5.w),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5.sp,
                              fontWeight: v == value ? FontWeight.w800 : FontWeight.w600,
                              color: v == value ? AppTheme.primary : AppTheme.normalGrey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
