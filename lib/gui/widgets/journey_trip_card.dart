import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' as intl;
import 'package:provider/provider.dart';
import 'package:beepgo_customer/gui/screens/reservation_dialog.dart';
import 'package:beepgo_customer/gui/screens/track_bus_screen.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/model/refund_request.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

const _navy = AppTheme.primary;          // #082C69
const _gold = AppTheme.colorSecondary;   // #F5A114
const _txtPrimary = AppTheme.darkGrey;  // #081A38
const _neutral = AppTheme.normalGrey;    // #64748B
const _green = Color(0xFF16A34A);

/// Clean trip card for the My Trips tabs (active / upcoming / past).
class JourneyTripCard extends StatelessWidget {
  final Reservation reservation;
  final int index;

  const JourneyTripCard({
    super.key,
    required this.reservation,
    this.index = 0,
  });

  bool get _isEnded =>
      (reservation.rideStatus ?? 0) >= 2 || reservation.trip?.endedAt != null || _dateHasPassed;

  // A booking whose day is over but was never closed by the trip (still "reserved" / "on board")
  bool get _dateHasPassed {
    final raw = reservation.trip?.plannedDate ?? reservation.reservationDate;
    if (raw == null || raw.isEmpty) return false;
    final d = DateTime.tryParse(raw.trim().split(' ').first);
    if (d == null) return false;
    final now = DateTime.now();
    return d.isBefore(DateTime(now.year, now.month, now.day));
  }

  bool get _isStarted =>
      !_isEnded &&
      (reservation.trip?.startedAt != null || reservation.trip?.movementStartedAt != null);

  bool get _canTrack =>
      _isStarted &&
      ((reservation.rideStatus ?? 0) == 0 || (reservation.rideStatus ?? 0) == 1) &&
      reservation.trip?.channel != null;

  RefundRequest? _findRefund(ThisApplicationViewModel model) {
    final bId = reservation.id;
    final bGrp = reservation.bookingGroupId;
    for (var r in model.refundRequests) {
      if (bGrp != null && r.bookingRef != null && (r.bookingRef!.contains(bGrp) || (bGrp.length >= 8 && r.bookingRef!.contains(bGrp.substring(0, 8))))) {
        return r;
      }
      if (r.bookingRef != null && r.bookingRef!.contains("$bId")) {
        return r;
      }
    }
    return null;
  }

  ({String text, Color fg, Color bg, IconData icon}) _status(bool isArabic) {
    switch (reservation.rideStatus ?? 0) {
      case 4:
        return (text: isArabic ? 'ملغية' : 'Cancelled', fg: const Color(0xFFDC2626), bg: const Color(0xFFFEF2F2), icon: Icons.cancel_outlined);
      case 3:
        return (text: isArabic ? 'مكتملة' : 'Completed', fg: const Color(0xFF475569), bg: const Color(0xFFF1F5F9), icon: Icons.check_circle_outline_rounded);
      case 2:
        return (text: reservation.nonBoardingLabel(isArabic), fg: const Color(0xFFC2410C), bg: const Color(0xFFFFF7ED), icon: Icons.warning_amber_rounded);
      case 1:
        if (_dateHasPassed) {
          return (text: isArabic ? 'انتهت' : 'Ended', fg: const Color(0xFF475569), bg: const Color(0xFFF1F5F9), icon: Icons.history_rounded);
        }
        return (text: isArabic ? 'على متن الحافلة' : 'On board', fg: _green, bg: const Color(0xFFDCFCE7), icon: Icons.directions_bus_rounded);
      default:
        if (_dateHasPassed) {
          return (text: isArabic ? 'انتهت' : 'Ended', fg: const Color(0xFF475569), bg: const Color(0xFFF1F5F9), icon: Icons.history_rounded);
        }
        if (_isStarted) {
          return (text: isArabic ? 'رحلة نشطة' : 'Active trip', fg: _green, bg: const Color(0xFFDCFCE7), icon: Icons.wifi_tethering_rounded);
        }
        return (text: isArabic ? 'رحلة قادمة' : 'Upcoming', fg: const Color(0xFF082C69), bg: const Color(0xFFEFF6FF), icon: Icons.event_rounded);
    }
  }

  bool _isPlainUpcoming(String text, bool isArabic) =>
      text == (isArabic ? 'رحلة قادمة' : 'Upcoming');

  void _openTracking(BuildContext context) {
    final res = reservation;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TrackBusScreen(
          reservationId: res.id,
          channelId: res.trip!.channel!,
          startTime: Tools.formatTimeLocalized(res.plannedStartTime, Localizations.localeOf(context).languageCode),
          startDate: res.trip!.plannedDate!,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = reservation;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final localeCode = Localizations.localeOf(context).languageCode;
    final status = _status(isArabic);
    final bool muted = _isEnded;

    final String fromStop = res.firstStop?.name ?? Tools.cleanAddress(res.startAddress) ?? (isArabic ? 'نقطة الركوب' : 'Pickup');
    final String toStop = res.lastStop?.name ?? Tools.cleanAddress(res.destinationAddress) ?? (isArabic ? 'الوجهة' : 'Destination');
    final String bookingRef = "BG-${res.ticketNumber ?? res.id}";

    String dateText = '';
    final rawDate = res.trip?.plannedDate ?? res.reservationDate;
    if (rawDate != null && rawDate.isNotEmpty) {
      try {
        final d = DateTime.parse(rawDate.trim().split(' ').first);
        dateText = Tools.toLatinDigits(intl.DateFormat('EEEE، d MMMM', localeCode).format(d));
      } catch (_) {
        dateText = rawDate;
      }
    }

    final String timeText = res.plannedStartTime != null
        ? Tools.formatTimeLocalized(res.plannedStartTime, localeCode)
        : '--:--';

    final String paymentText = res.paymentMethod == 0
        ? (isArabic ? 'مدفوعة' : 'Paid')
        : res.paymentMethod == 2
            ? (isArabic ? 'اشتراك' : 'Pass')
            : (isArabic ? 'كاش' : 'Cash');
    final int seats = res.seatsCount > 0 ? res.seatsCount : 1;
    final String seatsText = isArabic
        ? (seats == 1 ? 'مقعد واحد' : seats == 2 ? 'مقعدان' : '$seats مقاعد')
        : (seats == 1 ? '1 seat' : '$seats seats');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: _canTrack ? const Color(0xFFBBF7D0) : const Color(0xFFE6EBF2)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20.r),
          onTap: () => showReservationDetailsModal(context, res, index: index),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Header: Status & Date ───────────────────────────────────
                Row(
                  children: [
                    if (!_isPlainUpcoming(status.text, isArabic))
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: status.bg,
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_canTrack) ...[
                            Container(
                              width: 6.r,
                              height: 6.r,
                              decoration: const BoxDecoration(color: _green, shape: BoxShape.circle),
                            ),
                            SizedBox(width: 5.w),
                          ] else ...[
                            Icon(status.icon, size: 12.sp, color: status.fg),
                            SizedBox(width: 4.w),
                          ],
                          Text(
                            status.text,
                            style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w700, color: status.fg),
                          ),
                        ],
                      ),
                    ),
                    if (!_isPlainUpcoming(status.text, isArabic)) SizedBox(width: 6.w),
                    RoundTripBadge(
                      compact: true,
                      oneWay: !res.isRoundTrip,
                      legLabel: res.isRoundTrip ? res.roundTripLegLabel(isArabic) : null,
                    ),
                    const Spacer(),
                    Text(
                      dateText,
                      style: TextStyle(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: _neutral),
                    ),
                  ],
                ),
                SizedBox(height: 14.h),

                // ── Route Timeline ──────────────────────────────────────────
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Pickup time
                      SizedBox(
                        width: 62.w,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              timeText,
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w800,
                                color: muted ? _neutral : _txtPrimary,
                              ),
                            ),
                            Text(
                              isArabic ? 'موعد الركوب' : 'Pickup',
                              style: TextStyle(fontSize: 9.5.sp, color: _neutral),
                            ),
                          ],
                        ),
                      ),
                      // Line & dots
                      SizedBox(
                        width: 18.w,
                        child: Column(
                          children: [
                            SizedBox(height: 5.h),
                            Container(
                              width: 11.r,
                              height: 11.r,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(color: muted ? const Color(0xFF94A3B8) : _green, width: 2.5),
                              ),
                            ),
                            Expanded(
                              child: Container(
                                width: 1.5,
                                margin: EdgeInsets.symmetric(vertical: 3.h),
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            Container(
                              width: 11.r,
                              height: 11.r,
                              decoration: BoxDecoration(
                                color: muted ? const Color(0xFF94A3B8) : _navy,
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(height: 5.h),
                          ],
                        ),
                      ),
                      SizedBox(width: 8.w),
                      // Stop names
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              fromStop,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: muted ? _neutral : _txtPrimary),
                            ),
                            SizedBox(height: 14.h),
                            Text(
                              toStop,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: muted ? _neutral : _txtPrimary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 12.h),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                SizedBox(height: 10.h),

                // ── Meta: Seats · Payment · Booking Ref ────────────────────
                Row(
                  children: [
                    Icon(Icons.person_outline_rounded, size: 14.sp, color: _neutral),
                    SizedBox(width: 3.w),
                    Text(seatsText, style: TextStyle(fontSize: 11.5.sp, color: _neutral, fontWeight: FontWeight.w600)),
                    _buildDot(),
                    Text(paymentText, style: TextStyle(fontSize: 11.5.sp, color: _neutral, fontWeight: FontWeight.w600)),
                    _buildDot(),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: bookingRef));
                          InAppBanner.show(
                            title: isArabic ? 'تم نسخ رقم الحجز' : 'Booking reference copied',
                            type: InAppBannerType.success,
                          );
                        },
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                bookingRef,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.sp, color: _neutral, fontWeight: FontWeight.w600),
                              ),
                            ),
                            SizedBox(width: 3.w),
                            Icon(Icons.copy_rounded, size: 12.sp, color: const Color(0xFF94A3B8)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                // Refund status (if any)
                Consumer<ThisApplicationViewModel>(
                  builder: (context, model, _) {
                    final refund = _findRefund(model);
                    if (refund == null || !(refund.isActive || refund.isCompleted)) return const SizedBox.shrink();
                    final done = refund.isCompleted;
                    return Padding(
                      padding: EdgeInsets.only(top: 10.h),
                      child: Row(
                        children: [
                          Icon(done ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
                              size: 14.sp, color: done ? _green : const Color(0xFFB45309)),
                          SizedBox(width: 5.w),
                          Text(
                            done
                                ? (isArabic ? 'تم الاسترداد' : 'Refunded')
                                : (isArabic ? 'طلب استرداد قيد المراجعة' : 'Refund in review'),
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              fontWeight: FontWeight.w700,
                              color: done ? _green : const Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                // ── Primary Action ─────────────────────────────────────────
                if (!_isEnded) ...[
                  SizedBox(height: 12.h),
                  SizedBox(
                    height: 44.h,
                    // buttons are gold with navy text (palette: navy + gold accent)
                    child: ElevatedButton.icon(
                      onPressed: _canTrack
                          ? () => _openTracking(context)
                          : () => showReservationDetailsModal(context, res, index: index),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _gold,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                      ),
                      icon: Icon(
                        _canTrack ? Icons.near_me_rounded : Icons.qr_code_2_rounded,
                        color: Colors.white,
                        size: 18.sp,
                      ),
                      label: Text(
                        _canTrack
                            ? (isArabic ? 'تتبع الرحلة الآن' : 'Track trip now')
                            : (isArabic ? 'عرض التذكرة' : 'View ticket'),
                        style: TextStyle(
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  // Cancel booking: upcoming trips that haven't started and have no refund in progress
                  Consumer<ThisApplicationViewModel>(
                    builder: (context, model, _) {
                      final refund = _findRefund(model);
                      final refundOpen = refund != null && (refund.isActive || refund.isCompleted);
                      // a day covered by a route pass (no reservation): skip that day instead
                      final skipDay = !_canTrack && res.id <= 0 && res.canSkipDay;
                      if (!skipDay && (_canTrack || refundOpen || !reservationCanBeCancelled(res))) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: EdgeInsets.only(top: 6.h),
                        child: SizedBox(
                          height: 40.h,
                          child: TextButton.icon(
                            onPressed: () => skipDay
                                ? confirmSkipSubscriptionDay(context, res)
                                : showReservationDetailsModal(context, res, index: index, openCancel: true),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFB91C1C),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                            ),
                            icon: Icon(Icons.cancel_outlined, size: 17.sp),
                            label: Text(
                              isArabic ? 'إلغاء الحجز' : 'Cancel booking',
                              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDot() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 7.w),
      child: Container(
        width: 3.r,
        height: 3.r,
        decoration: const BoxDecoration(color: Color(0xFFCBD5E1), shape: BoxShape.circle),
      ),
    );
  }
}
