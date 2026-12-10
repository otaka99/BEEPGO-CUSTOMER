import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Displays authoritative subscription ride allowance metrics (`MOBILE-06`,
/// `MOBILE-07`, `MOBILE-08`), including:
/// - Total allowance, remaining unconsumed (`X/Y`), reserved upcoming, completed,
///   and available-for-new-bookings when provided by authoritative backend data.
/// - Independent Outbound and Return progress indicators for Round Trip passes.
/// - Safe non-faking presentation when legacy backend payloads do not yet separate
///   reserved from consumed rides (never misrepresenting reserved rides as free).
class SubscriptionAllowanceSummaryPanel extends StatelessWidget {
  final SubscriptionPass pass;
  final bool compact;

  const SubscriptionAllowanceSummaryPanel({
    super.key,
    required this.pass,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl ||
        Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    final hasBreakdown = pass.hasAuthoritativeConsumptionBreakdown;
    final total = pass.ridesLimit;
    final availForNew = pass.effectiveAvailableForBooking;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 10.w : 12.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasBreakdown) ...[
            // Top highlight bar: Unconsumed X/Y vs Available for new bookings
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.confirmation_number_rounded,
                      size: 16.sp,
                      color: AppTheme.primary,
                    ),
                    SizedBox(width: 6.w),
                    Text(
                      isRtl ? 'الرصيد غير المستهلك' : 'Unconsumed balance',
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.darkGrey,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF5FF),
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(
                      color: AppTheme.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    total != null
                        ? '${pass.unconsumedRidesRemaining ?? 0}/$total'
                        : '${pass.unconsumedRidesRemaining ?? '—'}',
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 10.h),
            Row(
              children: [
                Expanded(
                  child: _MetricBox(
                    label: isRtl ? 'إجمالي الرصيد' : 'Total',
                    value: '${total ?? '—'}',
                    color: AppTheme.primary,
                  ),
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: _MetricBox(
                    label: isRtl ? 'محجوز قادم' : 'Reserved',
                    value: '${pass.ridesReserved ?? 0}',
                    color: const Color(0xFFD97706),
                  ),
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: _MetricBox(
                    label: isRtl ? 'مكتمل' : 'Completed',
                    value: '${pass.ridesConsumed ?? 0}',
                    color: const Color(0xFF475569),
                  ),
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: _MetricBox(
                    label: isRtl ? 'متاح للحجز' : 'Available',
                    value: '$availForNew',
                    color: const Color(0xFF15803D),
                    highlighted: true,
                  ),
                ),
              ],
            ),
          ] else ...[
            // Honest non-faking display when backend returns combined rides_used
            Row(
              children: [
                Expanded(
                  child: _MetricBox(
                    label: isRtl ? 'إجمالي الرصيد' : 'Total',
                    value: '${total ?? '—'}',
                    color: AppTheme.primary,
                  ),
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: _MetricBox(
                    label: isRtl ? 'محجوز / مستخدم' : 'Reserved/Used',
                    value: '${pass.ridesUsed ?? 0}',
                    color: const Color(0xFFD97706),
                  ),
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: _MetricBox(
                    label: isRtl ? 'متاح لحجوزات جديدة' : 'Available to book',
                    value: '$availForNew',
                    color: const Color(0xFF15803D),
                    highlighted: true,
                  ),
                ),
              ],
            ),
          ],

          // Independent Outbound & Return Progress Indicators for Round Trip (`MOBILE-07`)
          if (pass.isRoundTrip) ...[
            SizedBox(height: 12.h),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            SizedBox(height: 10.h),
            _DirectionProgressRow(
              title: isRtl ? 'رصيد الذهاب' : 'Outbound allowance',
              icon: isRtl
                  ? Icons.arrow_back_rounded
                  : Icons.arrow_forward_rounded,
              accentColor: AppTheme.primary,
              limit: pass.outboundRidesLimit ??
                  (total != null ? total ~/ 2 : null),
              usedOrConsumed: hasBreakdown
                  ? pass.outboundRidesConsumed
                  : pass.outboundRidesUsed,
              reserved: hasBreakdown ? pass.outboundRidesReserved : null,
              unconsumed: hasBreakdown ? pass.outboundUnconsumedRemaining : null,
              availableForBooking: pass.effectiveOutboundAvailableForBooking,
              hasAuthoritativeBreakdown: hasBreakdown,
              isArabic: isRtl,
            ),
            SizedBox(height: 10.h),
            _DirectionProgressRow(
              title: isRtl ? 'رصيد العودة' : 'Return allowance',
              icon: isRtl
                  ? Icons.arrow_forward_rounded
                  : Icons.arrow_back_rounded,
              accentColor: const Color(0xFFF5A114),
              limit: pass.returnRidesLimit ??
                  (total != null ? total - (total ~/ 2) : null),
              usedOrConsumed: hasBreakdown
                  ? pass.returnRidesConsumed
                  : pass.returnRidesUsed,
              reserved: hasBreakdown ? pass.returnRidesReserved : null,
              unconsumed: hasBreakdown ? pass.returnUnconsumedRemaining : null,
              availableForBooking: pass.effectiveReturnAvailableForBooking,
              hasAuthoritativeBreakdown: hasBreakdown,
              isArabic: isRtl,
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool highlighted;

  const _MetricBox({
    required this.label,
    required this.value,
    required this.color,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: highlighted ? const Color(0xFFECFDF5) : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: highlighted
              ? const Color(0xFF86EFAC)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w900,
              color: color,
              height: 1.1,
            ),
          ),
          SizedBox(height: 3.h),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 9.5.sp,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}

class _DirectionProgressRow extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accentColor;
  final int? limit;
  final int? usedOrConsumed;
  final int? reserved;
  final int? unconsumed;
  final int availableForBooking;
  final bool hasAuthoritativeBreakdown;
  final bool isArabic;

  const _DirectionProgressRow({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.limit,
    required this.usedOrConsumed,
    required this.reserved,
    required this.unconsumed,
    required this.availableForBooking,
    required this.hasAuthoritativeBreakdown,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    final safeLimit = (limit != null && limit! > 0) ? limit! : 0;
    final double progress = safeLimit > 0
        ? ((safeLimit - availableForBooking) / safeLimit).clamp(0.0, 1.0)
        : 0.0;

    final badgeText = hasAuthoritativeBreakdown && safeLimit > 0
        ? '${unconsumed ?? (safeLimit - (usedOrConsumed ?? 0))}/$safeLimit'
        : (safeLimit > 0
              ? '$availableForBooking/$safeLimit'
              : '$availableForBooking');

    final subText = hasAuthoritativeBreakdown
        ? (isArabic
              ? 'مكتمل: ${usedOrConsumed ?? 0} • محجوز: ${reserved ?? 0} • متاح للحجز: $availableForBooking'
              : 'Completed: ${usedOrConsumed ?? 0} • Reserved: ${reserved ?? 0} • Available: $availableForBooking')
        : (isArabic
              ? 'متاح لحجوزات جديدة: $availableForBooking${usedOrConsumed != null ? ' • محجوز/مستخدم: $usedOrConsumed' : ''}'
              : 'Available to book: $availableForBooking');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15.sp, color: accentColor),
                SizedBox(width: 5.w),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.darkGrey,
                  ),
                ),
              ],
            ),
            Text(
              badgeText,
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w900,
                color: accentColor,
              ),
            ),
          ],
        ),
        SizedBox(height: 5.h),
        ClipRRect(
          borderRadius: BorderRadius.circular(6.r),
          child: LinearProgressIndicator(
            value: 1.0 - progress,
            minHeight: 7.h,
            backgroundColor: const Color(0xFFE2E8F0),
            valueColor: AlwaysStoppedAnimation<Color>(accentColor),
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          subText,
          style: TextStyle(
            fontSize: 10.5.sp,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF64748B),
          ),
        ),
      ],
    );
  }
}
