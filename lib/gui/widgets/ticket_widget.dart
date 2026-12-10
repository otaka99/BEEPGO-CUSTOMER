import 'package:flutter/material.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/utils/tools.dart';
import '../screens/reservation_dialog.dart';
import '../screens/track_bus_screen.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/model/refund_request.dart';

class TicketContentWidget extends StatefulWidget {
  final bool isDialog;
  final int index;
  final Reservation reservation;

  const TicketContentWidget({
    super.key,
    required this.isDialog,
    required this.index,
    required this.reservation,
  });

  @override
  State<StatefulWidget> createState() => _TicketWidgetState();
}

class _TicketWidgetState extends State<TicketContentWidget> {
  int _getBookedSeatsCount(Reservation res) {
    // Each individual ticket card represents ONE individual reserved seat.
    // Total booking seat count should NOT be used inside an individual ticket card.
    return 1;
  }

  String _getSeatLabel(int count, bool isArabic) {
    if (!isArabic) {
      return count == 1 ? "Seat" : "Seats";
    }
    if (count == 1) return "مقعد";
    if (count == 2) return "مقعدين";
    if (count >= 3 && count <= 10) return "مقاعد";
    return "مقعد";
  }

  Widget _buildTopStatusBadge(BuildContext context, int rideStatus, bool isArabic) {
    Color bg;
    Color fg;
    Color border;
    IconData icon;
    String text;

    switch (rideStatus) {
      case 4: // Cancelled
        bg = const Color(0xFFFFEBEE);
        fg = const Color(0xFFD32F2F);
        border = const Color(0xFFFECACA);
        icon = Icons.cancel_rounded;
        text = isArabic ? "ملغية" : "Cancelled";
        break;

      case 2: // Missed
        bg = const Color(0xFFFFF3E0);
        fg = const Color(0xFFE65100);
        border = const Color(0xFFFED7AA);
        icon = Icons.warning_amber_rounded;
        text = widget.reservation.nonBoardingLabel(isArabic);
        break;

      case 3: // Completed
        bg = const Color(0xFFEDE7F6);
        fg = const Color(0xFF512DA8);
        border = const Color(0xFFDDD6FE);
        icon = Icons.check_circle_outline_rounded;
        text = isArabic ? "مكتملة" : "Completed";
        break;

      case 1: // Boarded
        bg = const Color(0xFFE3F2FD);
        fg = const Color(0xFF1976D2);
        border = const Color(0xFFBFDBFE);
        icon = Icons.directions_bus_rounded;
        text = isArabic ? "تم الصعود" : "Boarded";
        break;

      case 0: // Active (trip started) / Upcoming (confirmed, not started yet)
      default:
        final trip = widget.reservation.trip;
        final bool isTripStarted = trip?.endedAt == null &&
            (trip?.startedAt != null || trip?.movementStartedAt != null);
        if (isTripStarted) {
          bg = const Color(0xFFE6F7F1);
          fg = const Color(0xFF10B981);
          border = const Color(0xFFA7F3D0);
          icon = Icons.wifi_tethering_rounded;
          text = isArabic ? "رحلة نشطة" : "Active Trip";
        } else {
          bg = const Color(0xFFEFF6FF);
          fg = const Color(0xFF082C69);
          border = const Color(0xFFBFDBFE);
          icon = Icons.event_rounded;
          text = isArabic ? "رحلة قادمة" : "Upcoming Trip";
        }
        break;
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: fg, size: 12.sp),
          SizedBox(width: 4.w),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  RefundRequest? _getRefundForReservation(ThisApplicationViewModel model, Reservation res) {
    final bId = res.id;
    final bGrp = res.bookingGroupId;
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

  Widget _buildRefundStatusChip(BuildContext context, RefundRequest refundReq, bool isArabic) {
    final isCompleted = refundReq.isCompleted;
    final bg = isCompleted ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB);
    final border = isCompleted ? const Color(0xFF86EFAC) : const Color(0xFFFDE68A);
    final fg = isCompleted ? const Color(0xFF15803D) : const Color(0xFFB45309);
    final text = isCompleted
        ? (isArabic ? "تم الاسترداد" : "Refunded")
        : (isArabic ? "طلب استرداد قيد المراجعة" : "Refund in Review");

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isCompleted ? Icons.check_circle_outline_rounded : Icons.hourglass_empty_rounded,
            color: fg,
            size: 11.sp,
          ),
          SizedBox(width: 4.w),
          Text(
            text,
            style: TextStyle(
              color: fg,
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSeatsBox(BuildContext context, int seatCount, bool isArabic) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: const Color(0xFF86EFAC), width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            isArabic ? "المقاعد المحجوزة" : "Booked Seats",
            style: TextStyle(
              color: const Color(0xFF16A36D),
              fontSize: 9.5.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            "$seatCount",
            style: TextStyle(
              color: const Color(0xFF16A36D),
              fontSize: 22.sp,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            _getSeatLabel(seatCount, isArabic),
            style: TextStyle(
              color: const Color(0xFF16A36D),
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashedBusLine() {
    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final boxWidth = constraints.constrainWidth();
              const dashWidth = 4.0;
              if (boxWidth < dashWidth) return const SizedBox.shrink();
              final dashCount = (boxWidth / (2 * dashWidth)).floor().clamp(1, 15);
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(dashCount, (_) {
                  return SizedBox(
                    width: dashWidth,
                    height: 1.2.h,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(color: Color(0xFFCBD5E1)),
                    ),
                  );
                }),
              );
            },
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 6.w),
          child: Container(
            padding: EdgeInsets.all(5.r),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.directions_bus_rounded,
              color: const Color(0xFF082C69),
              size: 15.sp,
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final boxWidth = constraints.constrainWidth();
              const dashWidth = 4.0;
              if (boxWidth < dashWidth) return const SizedBox.shrink();
              final dashCount = (boxWidth / (2 * dashWidth)).floor().clamp(1, 15);
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(dashCount, (_) {
                  return SizedBox(
                    width: dashWidth,
                    height: 1.2.h,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(color: Color(0xFFCBD5E1)),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildInfoColumn({
    required IconData icon,
    required String label,
    required String topValue,
    String? bottomValue,
    Color? valueColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.sp, color: const Color(0xFF8A94A6)),
            SizedBox(width: 3.w),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10.sp,
                  color: const Color(0xFF8A94A6),
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        SizedBox(height: 4.h),
        Text(
          topValue,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.sp,
            color: valueColor ?? const Color(0xFF082C69),
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (bottomValue != null && bottomValue.isNotEmpty) ...[
          SizedBox(height: 2.h),
          Text(
            bottomValue,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.sp,
              color: const Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.reservation;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final int rideStatus = res.rideStatus ?? 0;
    final String bookingRef = "BG-${res.ticketNumber ?? res.id}";

    final String fromStop = res.firstStop?.name ?? Tools.cleanAddress(res.startAddress) ?? (isArabic ? "نقطة الركوب" : "Pickup Stop");
    final String toStop = res.lastStop?.name ?? Tools.cleanAddress(res.destinationAddress) ?? (isArabic ? "الوجهة" : "Destination");

    final int seatCount = _getBookedSeatsCount(res);

    // Date values
    String weekdayStr = "—";
    String dateStr = "—";
    if (res.trip?.plannedDate != null && res.trip!.plannedDate!.isNotEmpty) {
      try {
        final parsedDate = DateTime.parse(res.trip!.plannedDate!);
        weekdayStr = DateFormat('EEEE', Localizations.localeOf(context).languageCode).format(parsedDate);
        dateStr = DateFormat('d MMMM yyyy', Localizations.localeOf(context).languageCode).format(parsedDate);
      } catch (_) {
        dateStr = res.trip!.plannedDate!;
      }
    } else if (res.reservationDate != null) {
      dateStr = res.reservationDate!;
    }

    // Departure time
    final String timeStr = res.plannedStartTime != null
        ? Tools.formatEstimatedTime(Tools.formatTimeLocalized(res.plannedStartTime, Localizations.localeOf(context).languageCode))
        : "—";

    // Status text in grid
    String gridStatusText;
    Color gridStatusColor;
    if (rideStatus == 4) {
      gridStatusText = isArabic ? "ملغية" : "Cancelled";
      gridStatusColor = const Color(0xFFD32F2F);
    } else if (rideStatus == 2) {
      gridStatusText = [res.nonBoardingLabel(isArabic), if (res.noShowReasonText?.isNotEmpty == true) res.noShowReasonText!].join(' · ');
      gridStatusColor = const Color(0xFFE65100);
    } else if (rideStatus == 3) {
      gridStatusText = isArabic ? "مكتملة" : "Completed";
      gridStatusColor = const Color(0xFF512DA8);
    } else if (rideStatus == 1) {
      gridStatusText = isArabic ? "قيد التنفيذ" : "In Progress";
      gridStatusColor = const Color(0xFF10B981);
    } else {
      gridStatusText = isArabic ? "مؤكدة" : "Confirmed";
      gridStatusColor = const Color(0xFF10B981);
    }

    // Payment method text
    String paymentText;
    if (res.paymentMethod == 0) {
      paymentText = isArabic ? "مدفوعة" : "Paid";
    } else if (res.paymentMethod == 1) {
      paymentText = isArabic ? "كاش" : "Cash";
    } else if (res.paymentMethod == 2) {
      paymentText = isArabic ? "اشتراك" : "Pass";
    } else {
      paymentText = isArabic ? "إلكتروني" : "Online";
    }

    final bool isCompletedOrEnded = rideStatus >= 2 ||
        res.trip?.endedAt != null;
    final bool isTripMovingOrStarted = res.trip?.startedAt != null || res.trip?.movementStartedAt != null;
    final bool canTrack = !isCompletedOrEnded &&
        (rideStatus == 0 || rideStatus == 1) &&
        res.trip?.channel != null &&
        isTripMovingOrStarted;

    return Container(
      decoration: BoxDecoration(
        color: canTrack ? const Color(0xFFF7FEF9) : Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: canTrack ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: EdgeInsets.all(14.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── 1. Top Row: Booking Reference & Status Badge ───────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Booking Reference
              Flexible(
                flex: 3,
                child: GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: bookingRef));
                    InAppBanner.show(title: isArabic ? "تم نسخ رقم الحجز" : "Booking reference copied", type: InAppBannerType.success);
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isArabic ? "رقم الحجز" : "Booking Ref",
                        style: TextStyle(
                          color: const Color(0xFF8A94A6),
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              bookingRef,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: const Color(0xFF082C69),
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          SizedBox(width: 4.w),
                          Icon(
                            Icons.copy_rounded,
                            size: 12.sp,
                            color: const Color(0xFF8A94A6),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // Status Badge, Round Trip Badge & Refund Chip
              SizedBox(width: 8.w),
              Flexible(
                flex: 2,
                child: Consumer<ThisApplicationViewModel>(
                  builder: (context, model, child) {
                    final refund = _getRefundForReservation(model, res);
                    return Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 6.w,
                      runSpacing: 4.h,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildTopStatusBadge(context, rideStatus, isArabic),
                          RoundTripBadge(
                            oneWay: !res.isRoundTrip,
                            compact: true,
                            legLabel: res.roundTripLegLabel(isArabic),
                          ),
                        if (refund != null && (refund.isActive || refund.isCompleted))
                          _buildRefundStatusChip(context, refund, isArabic),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),

          // ── 2. Route Title in Center ───────────────────────────────────────
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    fromStop,
                    style: TextStyle(
                      color: const Color(0xFF082C69),
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w800,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8.w),
                  child: Text(
                    isArabic ? "←" : "→",
                    style: TextStyle(
                      color: const Color(0xFF8A94A6),
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    toStop,
                    style: TextStyle(
                      color: const Color(0xFF082C69),
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w800,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 14.h),

          // ── 3. Middle Section: Stops Line + Seats Highlight Box ────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Connecting Stops Line
              Expanded(
                child: Row(
                  children: [
                    // Pickup Stop
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.radio_button_checked_rounded,
                                color: const Color(0xFF10B981),
                                size: 12.sp,
                              ),
                              SizedBox(width: 4.w),
                              Flexible(
                                child: Text(
                                  isArabic ? "نقطة الركوب" : "Pickup Stop",
                                  style: TextStyle(
                                    color: const Color(0xFF8A94A6),
                                    fontSize: 10.sp,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            fromStop,
                            style: TextStyle(
                              color: const Color(0xFF082C69),
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (res.startAddress != null && res.startAddress!.isNotEmpty && res.startAddress != fromStop) ...[
                            SizedBox(height: 2.h),
                            Text(
                              res.startAddress!,
                              style: TextStyle(
                                color: const Color(0xFF8A94A6),
                                fontSize: 9.5.sp,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Middle Bus Dotted Line
                    Expanded(
                      flex: 3,
                      child: _buildDashedBusLine(),
                    ),

                    // Dropoff Stop
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_rounded,
                                color: const Color(0xFFEF4444),
                                size: 12.sp,
                              ),
                              SizedBox(width: 4.w),
                              Flexible(
                                child: Text(
                                  isArabic ? "نقطة الوصول" : "Dropoff Stop",
                                  style: TextStyle(
                                    color: const Color(0xFF8A94A6),
                                    fontSize: 10.sp,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            toStop,
                            style: TextStyle(
                              color: const Color(0xFF082C69),
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 10.w),

              // Seats Highlight Box
              _buildSeatsBox(context, seatCount, isArabic),
            ],
          ),
          SizedBox(height: 14.h),

          // ── 4. Structured 4-Column Trip Info Box ───────────────────────────
          Container(
            padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 6.w),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
            ),
            child: Row(
              children: [
                // Col 1: Date
                Expanded(
                  child: _buildInfoColumn(
                    icon: Icons.calendar_month_outlined,
                    label: isArabic ? "التاريخ" : "Date",
                    topValue: weekdayStr,
                    bottomValue: dateStr,
                  ),
                ),
                Container(width: 1, height: 34.h, color: const Color(0xFFE2E8F0)),

                // Col 2: Departure Time
                Expanded(
                  child: _buildInfoColumn(
                    icon: Icons.access_time_rounded,
                    label: isArabic ? "وقت الانطلاق" : "Departure",
                    topValue: timeStr,
                  ),
                ),
                Container(width: 1, height: 34.h, color: const Color(0xFFE2E8F0)),

                // Col 3: Status
                Expanded(
                  child: _buildInfoColumn(
                    icon: Icons.check_circle_outline_rounded,
                    label: isArabic ? "الحالة" : "Status",
                    topValue: gridStatusText,
                    valueColor: gridStatusColor,
                  ),
                ),
                Container(width: 1, height: 34.h, color: const Color(0xFFE2E8F0)),

                // Col 4: Payment Method
                Expanded(
                  child: _buildInfoColumn(
                    icon: Icons.credit_card_rounded,
                    label: isArabic ? "طريقة الدفع" : "Payment",
                    topValue: paymentText,
                    valueColor: const Color(0xFF10B981),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 14.h),

          // ── 5. Bottom Action Buttons: Two Buttons Only ─────────────────────
          Row(
            children: [
              // Button A — "تفاصيل الرحلة" (Outlined White)
              Expanded(
                flex: 4,
                child: SizedBox(
                  height: 42.h,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      showReservationDetailsModal(context, res, index: widget.index);
                    },
                    icon: Icon(
                      Icons.info_outline_rounded,
                      color: const Color(0xFF082C69),
                      size: 16.sp,
                    ),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isArabic ? "تفاصيل الرحلة" : "Trip Details",
                        maxLines: 1,
                        style: TextStyle(
                          color: const Color(0xFF082C69),
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ),
              if (canTrack) ...[
              SizedBox(width: 10.w),

              // Button B — "تتبع الرحلة" (Solid Orange/Gold)
              Expanded(
                flex: 5,
                child: SizedBox(
                  height: 42.h,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      if (canTrack) {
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
                      } else {
                        InAppBanner.show(title: isArabic ? "التتبع غير متاح لهذه الرحلة حالياً" : "Tracking is not available for this trip currently", type: InAppBannerType.info);
                      }
                    },
                    icon: Icon(
                      Icons.location_on_rounded,
                      color: Colors.white,
                      size: 16.sp,
                    ),
                    label: Text(
                      isArabic ? "تتبع الرحلة" : "Track Bus",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: canTrack ? const Color(0xFFF5A114) : const Color(0xFFCBD5E1),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                    ),
                  ),
                ),
              ),
              ] else if (!isCompletedOrEnded) ...[
              SizedBox(width: 10.w),

              // Button B — "عرض التذكرة" (Solid Navy) for upcoming trips
              Expanded(
                flex: 5,
                child: SizedBox(
                  height: 42.h,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      showReservationDetailsModal(context, res, index: widget.index);
                    },
                    icon: Icon(
                      Icons.qr_code_2_rounded,
                      color: AppTheme.primary,
                      size: 16.sp,
                    ),
                    label: Text(
                      isArabic ? "عرض التذكرة" : "View Ticket",
                      style: TextStyle(
                        color: AppTheme.primary,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.gold,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                    ),
                  ),
                ),
              ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}