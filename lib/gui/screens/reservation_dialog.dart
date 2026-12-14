import 'package:beepgo_customer/widgets.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/utils/config.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:barcode_widget/barcode_widget.dart';
import 'package:beepgo_customer/gui/screens/track_bus_screen.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:share_plus/share_plus.dart';
import 'package:beepgo_customer/gui/widgets/refund_section_widget.dart';
import 'package:beepgo_customer/gui/screens/refund_request_wizard_screen.dart';
import 'package:beepgo_customer/gui/screens/refund_request_details_screen.dart';

/// [openCancel]: open straight into the cancel confirmation (the "Cancel booking" button on trip cards).
void showReservationDetailsModal(BuildContext context, Reservation reservation, {int index = 0, bool openCancel = false}) {
  Navigator.of(context).push(
    PageRouteBuilder(
      opaque: false,
      barrierDismissible: true,
      transitionDuration: const Duration(milliseconds: 300),
      maintainState: true,
      barrierColor: Colors.black54,
      fullscreenDialog: false,
      transitionsBuilder: (BuildContext context, anim1, anim2, Widget child) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: anim1,
            curve: Curves.easeOut,
          ),
          child: child,
        );
      },
      pageBuilder: (BuildContext context, anim1, anim2) {
        return ReservationDetails(
          index: index,
          reservation: reservation,
          openCancel: openCancel,
        );
      },
    ),
  );
}

/// Same rule as the Cancel button in the details sheet (refund state is checked there).
bool reservationCanBeCancelled(Reservation res) {
  final int rideStatus = res.rideStatus ?? 0;
  return rideStatus == 0 && res.trip?.startedAt == null && res.trip?.endedAt == null && res.id > 0 && !res.isSubscription;
}

class ReservationDetails extends StatefulWidget {
  final int index;
  final Widget? ticketContent;
  final Reservation? reservation;
  final bool openCancel;

  const ReservationDetails({
    super.key,
    required this.index,
    this.ticketContent,
    this.reservation,
    this.openCancel = false,
  });

  @override
  ReservationDetailsState createState() => ReservationDetailsState();
}

class ReservationDetailsState extends State<ReservationDetails> {
  late int i;
  final ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();
  // Set by RefundSectionWidget: an active RefundRequest exists for this logical booking.
  bool _hasActiveRefundRequest = false;

  @override
  void initState() {
    i = widget.index;
    super.initState();
    final res = widget.reservation;
    if (widget.openCancel && res != null && reservationCanBeCancelled(res)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showCancelConfirmationDialog(context, res);
      });
    }
  }

  // ── Share Trip Details ──────────────────────────────────────────────────────
  void _shareTripDetails(BuildContext context, Reservation res, String startPoint, String endPoint, String dateStr, String timeStr) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String bookingRef = "BG-${res.ticketNumber ?? res.id}";
    final String priceStr = res.paidPrice != null
        ? (Tools.formatPrice(res.paidPrice!, Localizations.localeOf(context).languageCode) ?? "${res.paidPrice} EGP")
        : "";

    final StringBuffer buffer = StringBuffer();
    buffer.writeln(isArabic ? "تفاصيل تذكرة بيب جو 🎫" : "BeepGo Ticket Details 🎫");
    buffer.writeln("━━━━━━━━━━━━━━━━━━━");
    buffer.writeln("${isArabic ? 'رقم الحجز' : 'Booking Ref'}: $bookingRef");
    buffer.writeln("${isArabic ? 'مسار الرحلة' : 'Route'}: $startPoint ${isArabic ? '←' : '→'} $endPoint");
    buffer.writeln("${isArabic ? 'نقطة الركوب' : 'Pickup'}: $startPoint");
    buffer.writeln("${isArabic ? 'الوجهة' : 'Dropoff'}: $endPoint");
    buffer.writeln("${isArabic ? 'التاريخ' : 'Date'}: $dateStr");
    if (timeStr.isNotEmpty) {
      buffer.writeln("${isArabic ? 'موعد الركوب' : 'Pickup Time'}: $timeStr");
    }
    if (res.seatNumber != null) {
      buffer.writeln("${isArabic ? 'رقم المقعد' : 'Seat'}: ${res.seatNumber}");
    }
    if (priceStr.isNotEmpty) {
      buffer.writeln("${isArabic ? 'السعر' : 'Price'}: $priceStr");
    }
    if (res.trip?.bus?.license != null && res.trip!.bus!.license.isNotEmpty) {
      buffer.writeln("${isArabic ? 'رقم الحافلة' : 'Bus Plate'}: ${res.trip!.bus!.license}");
    }
    if (res.trip?.driver?.name != null && res.trip!.driver!.name!.isNotEmpty) {
      buffer.writeln("${isArabic ? 'السائق' : 'Driver'}: ${res.trip!.driver!.name}");
    }
    buffer.writeln("━━━━━━━━━━━━━━━━━━━");
    buffer.writeln(isArabic ? "نتمنى لك رحلة سعيدة مع بيب جو! 🚌" : "Have a great trip with BeepGo! 🚌");

    Share.share(
      buffer.toString(),
      subject: isArabic ? "تذكرة حجز بيب جو - $bookingRef" : "BeepGo Booking Ticket - $bookingRef",
    );
  }

  /// True once the trip ended or its day is over (bookings the trip never closed).
  bool _tripIsOver(Reservation res) {
    if (res.trip?.endedAt != null) return true;
    final raw = res.trip?.plannedDate ?? res.reservationDate;
    if (raw == null || raw.isEmpty) return false;
    final d = DateTime.tryParse(raw.trim().split(' ').first);
    if (d == null) return false;
    final now = DateTime.now();
    return d.isBefore(DateTime(now.year, now.month, now.day));
  }

  /// Header status: a boarded ride on a finished trip reads "completed", and a booking
  /// whose trip is over (never closed) reads "ended" instead of "confirmed".
  int _headerStatus(Reservation res, int rideStatus) {
    if (!_tripIsOver(res)) return rideStatus;
    if (rideStatus == 1) return 3;
    if (rideStatus == 0) return 5;
    return rideStatus;
  }

  // ── Status Header Helper ───────────────────────────────────────────────────
  Widget _buildStatusHeader(BuildContext context, int rideStatus) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    Color iconBgColor;
    Color iconColor;
    IconData iconData;
    String title;
    String subtitle;

    switch (rideStatus) {
      case 4: // Cancelled
        iconBgColor = const Color(0xFFFFEBEE);
        iconColor = const Color(0xFFD32F2F);
        iconData = Icons.cancel_rounded;
        title = isArabic ? "تم إلغاء الحجز" : "Booking Cancelled";
        subtitle = isArabic
            ? "تم إلغاء هذه الرحلة. إذا كان لديك مبلغ مدفوع مؤهل، يمكنك تقديم طلب استرداد لمراجعته."
            : "This trip has been cancelled. If you paid an eligible amount, you can submit a refund request for review.";
        break;

      case 2: // Missed / No-Show
        iconBgColor = const Color(0xFFFFF3E0);
        iconColor = const Color(0xFFE65100);
        iconData = Icons.warning_amber_rounded;
        title = widget.reservation!.nonBoardingLabel(isArabic);
        subtitle = widget.reservation?.noShowReasonText ?? (isArabic
            ? "لم يتم الصعود إلى الحافلة في الموعد المحدد"
            : "Boarding did not occur at the scheduled pickup time");
        break;

      case 3: // Completed
        iconBgColor = const Color(0xFFE8F5E9);
        iconColor = const Color(0xFF2E7D32);
        iconData = Icons.check_circle_outline_rounded;
        title = isArabic ? "رحلة مكتملة" : "Trip Completed";
        subtitle = isArabic
            ? "شكراً لاختيارك بيب جو. نتمنى رؤيتك قريباً!"
            : "Thank you for riding with BeepGo. See you soon!";
        break;

      case 1: // Boarded
        iconBgColor = const Color(0xFFE3F2FD);
        iconColor = const Color(0xFF1976D2);
        iconData = Icons.directions_bus_rounded;
        title = isArabic ? "تم صعودك إلى الرحلة" : "Boarded Successfully";
        subtitle = isArabic
            ? "رحلتك جارية الآن، نتمنى لك وصولاً آمناً"
            : "Your trip is in progress. Have a safe journey!";
        break;

      case 5: // Trip over, booking never closed
        iconBgColor = const Color(0xFFF1F5F9);
        iconColor = const Color(0xFF64748B);
        iconData = Icons.history_rounded;
        title = isArabic ? "انتهت الرحلة" : "Trip ended";
        subtitle = isArabic ? "هذه الرحلة انتهى موعدها." : "This trip's date has passed.";
        break;

      case 0: // Confirmed / Upcoming
      default:
        iconBgColor = const Color(0xFFE6F7F1);
        iconColor = const Color(0xFF16A36D);
        iconData = Icons.check_rounded;
        // a ticket is opened many times, not only right after booking
        title = isArabic ? "حجزك مؤكد" : "Your booking is confirmed";
        subtitle = isArabic ? "نتمنى لك رحلة ممتعة وآمنة مع بيب جو" : "We wish you an enjoyable and safe trip with BeepGo";
        break;
    }

    return Column(
      children: [
        Container(
          width: 64.r,
          height: 64.r,
          decoration: BoxDecoration(
            color: iconBgColor,
            shape: BoxShape.circle,
            border: Border.all(color: iconColor.withOpacity(0.25), width: 2),
          ),
          child: Center(
            child: Icon(
              iconData,
              color: iconColor,
              size: 34.sp,
            ),
          ),
        ),
        SizedBox(height: 12.h),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: const Color(0xFF082C69),
            fontSize: 18.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 4.h),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.normalGrey,
              fontSize: 12.sp,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }

  // ── Status Badge inside Ticket ─────────────────────────────────────────────
  Widget _buildTicketStatusBadge(BuildContext context, int rideStatus) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    Color bg;
    Color fg;
    String label;

    switch (rideStatus) {
      case 4:
        bg = const Color(0xFFFFEBEE);
        fg = const Color(0xFFD32F2F);
        label = translation(context)?.cancelled ?? (isArabic ? 'ملغي' : 'Cancelled');
        break;
      case 2:
        bg = const Color(0xFFFFF3E0);
        fg = const Color(0xFFE65100);
        label = widget.reservation!.nonBoardingLabel(isArabic);
        break;
      case 3:
        bg = const Color(0xFFEDE7F6);
        fg = const Color(0xFF512DA8);
        label = isArabic ? 'مكتمل' : 'Completed';
        break;
      case 1:
        bg = const Color(0xFFE3F2FD);
        fg = const Color(0xFF1976D2);
        label = isArabic ? 'تم صعودك إلى الرحلة' : 'Boarded';
        break;
      case 0:
      default:
        bg = const Color(0xFFE6F7F1);
        fg = const Color(0xFF16A36D);
        label = translation(context)?.confirmed ?? (isArabic ? 'مؤكد' : 'Confirmed');
        break;
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ── Detail Grid Cell Helper ────────────────────────────────────────────────
  Widget _buildDetailCell({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: const Color(0xFF8A94A6), size: 13.sp),
            SizedBox(width: 4.w),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: const Color(0xFF8A94A6),
                  fontSize: 11.sp,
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
          value,
          style: TextStyle(
            color: valueColor ?? const Color(0xFF082C69),
            fontSize: 12.5.sp,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.reservation;
    if (res == null) {
      return AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24.r),
        ),
        content: SizedBox(
          height: 350.h,
          child: widget.ticketContent ?? const SizedBox.shrink(),
        ),
      );
    }

    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final int rideStatus = res.rideStatus ?? 0;

    // stop names first; addresses only as a fallback, without map codes
    final String startPoint = res.firstStop?.name ?? Tools.cleanAddress(res.startAddress) ?? (isArabic ? "نقطة المغادرة" : "Departure Point");
    final String endPoint = res.lastStop?.name ?? Tools.cleanAddress(res.destinationAddress) ?? (isArabic ? "الوجهة" : "Destination Point");

    final String dateStr = res.trip?.plannedDate != null
        ? Tools.getFormattedDateOnly(
            DateTime.parse(res.trip!.plannedDate!).millisecondsSinceEpoch,
            Localizations.localeOf(context),
          )
        : (res.reservationDate ?? "—");

    final String pickupTimeStr = res.plannedStartTime != null
        ? Tools.formatEstimatedTime(Tools.formatTimeLocalized(res.plannedStartTime, Localizations.localeOf(context).languageCode))
        : "—";

    final String seatStr = res.seatNumber != null
        ? (isArabic ? "مقعد ${res.seatNumber}" : "Seat ${res.seatNumber}")
        : (isArabic ? "مقعد واحد" : "1 Seat");

    String paymentMethodStr;
    if (res.paymentMethod == 0) {
      paymentMethodStr = isArabic ? "محفظة بيب جو" : "BeepGo Wallet";
    } else if (res.paymentMethod == 1) {
      paymentMethodStr = isArabic ? "كاش للسائق" : "Cash to Driver";
    } else if (res.paymentMethod == 2) {
      paymentMethodStr = isArabic ? "اشتراك مسار" : "Route Pass";
    } else {
      paymentMethodStr = isArabic ? "دفع إلكتروني" : "Online Payment";
    }

    final String bookingRef = "BG-${res.ticketNumber ?? res.id}";
    // Booking is still active and cancellable (STATE 1). Hidden if an active RefundRequest exists (STATE 4) or if it's a subscription entitlement.
    final bool isActiveCancellable = rideStatus == 0 && res.trip?.startedAt == null && res.trip?.endedAt == null;
    // subscription rides can't be cancelled for now (company policy: every day counts)
    final bool canCancel = isActiveCancellable && !_hasActiveRefundRequest && !res.isSubscription && res.id > 0;
    final bool isCompletedOrEnded = rideStatus >= 2 ||
        res.trip?.endedAt != null;
    final bool isTripMovingOrStarted = res.trip?.startedAt != null || res.trip?.movementStartedAt != null;
    final bool canTrack = !isCompletedOrEnded &&
        (rideStatus == 0 || rideStatus == 1) &&
        res.trip?.channel != null &&
        isTripMovingOrStarted;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24.r),
      ),
      backgroundColor: const Color(0xFFF6F8FB),
      insetPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 20.h),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: EdgeInsets.all(18.r),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── 1. Status Header ───────────────────────────────────────────
              _buildStatusHeader(context, _headerStatus(res, rideStatus)),
              SizedBox(height: 18.h),

              // ── 2. Reference-Style White Ticket Card ───────────────────────
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20.r),
                  border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Card Top: Booking Reference & Status Badge
                    Padding(
                      padding: EdgeInsets.all(16.r),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Container(
                                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(8.r),
                                    border: Border.all(color: const Color(0xFFCBD5E1), width: 0.8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.confirmation_number_outlined,
                                        color: const Color(0xFF082C69),
                                        size: 14.sp,
                                      ),
                                      SizedBox(width: 5.w),
                                      Flexible(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            bookingRef,
                                            maxLines: 1,
                                            style: TextStyle(
                                              color: const Color(0xFF082C69),
                                              fontSize: 12.sp,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              SizedBox(width: 8.w),
                              _buildTicketStatusBadge(context, rideStatus),
                            ],
                          ),
                          SizedBox(height: 14.h),

                          // Route Direction (startStop ← endStop in RTL, → in LTR)
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(color: const Color(0xFFEDF2F7)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.all(6.r),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF082C69),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.directions_bus_filled_rounded,
                                    color: Colors.white,
                                    size: 16.sp,
                                  ),
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Text(
                                    isArabic ? "$startPoint ← $endPoint" : "$startPoint → $endPoint",
                                    style: TextStyle(
                                      color: const Color(0xFF082C69),
                                      fontSize: 13.5.sp,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Scalloped / Dashed Cutout Divider
                    const _DashedTicketCutout(),

                    // Core Details Grid
                    Padding(
                      padding: EdgeInsets.all(16.r),
                      child: Column(
                        children: [
                          // Row 1: Pickup & Dropoff
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _buildDetailCell(
                                  icon: Icons.trip_origin_rounded,
                                  label: isArabic ? "نقطة الركوب" : "Pickup Stop",
                                  value: startPoint,
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: _buildDetailCell(
                                  icon: Icons.location_on_rounded,
                                  label: isArabic ? "الوجهة" : "Dropoff Stop",
                                  value: endPoint,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 14.h),

                          // Row 2: Date & Pickup Time
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _buildDetailCell(
                                  icon: Icons.calendar_today_rounded,
                                  label: isArabic ? "التاريخ" : "Date",
                                  value: dateStr,
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: _buildDetailCell(
                                  icon: Icons.access_time_rounded,
                                  label: isArabic ? "موعد الركوب" : "Pickup Time",
                                  value: pickupTimeStr,
                                  // navy: gold text on white is too faint
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 14.h),

                          // Row 3: Seat Count & Payment Method
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _buildDetailCell(
                                  icon: Icons.event_seat_rounded,
                                  label: isArabic ? "المقاعد" : "Seats",
                                  value: seatStr,
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: _buildDetailCell(
                                  icon: Icons.payment_rounded,
                                  label: isArabic ? "طريقة الدفع" : "Payment",
                                  value: paymentMethodStr,
                                ),
                              ),
                            ],
                          ),

                          // Row 4 (Optional): Bus Plate & Driver Name
                          if ((res.trip?.bus?.license != null && res.trip!.bus!.license.isNotEmpty) ||
                              (res.trip?.driver?.name != null && res.trip!.driver!.name!.isNotEmpty)) ...[
                            SizedBox(height: 14.h),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (res.trip?.bus?.license != null && res.trip!.bus!.license.isNotEmpty)
                                  Expanded(
                                    child: _buildDetailCell(
                                      icon: Icons.directions_bus_outlined,
                                      label: isArabic ? "رقم الحافلة" : "Bus Plate",
                                      value: res.trip!.bus!.license,
                                    ),
                                  )
                                else
                                  const Spacer(),
                                SizedBox(width: 12.w),
                                if (res.trip?.driver?.name != null && res.trip!.driver!.name!.isNotEmpty)
                                  Expanded(
                                    child: _buildDetailCell(
                                      icon: Icons.person_outline_rounded,
                                      label: isArabic ? "السائق" : "Driver",
                                      value: res.trip!.driver!.name ?? "",
                                    ),
                                  )
                                else
                                  const Spacer(),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    // QR only while the ticket can still be used (not after the trip / cancellation)
                    if (rideStatus <= 1 && !_tripIsOver(res)) ...[
                    // Scalloped / Dashed Cutout Divider before QR
                    const _DashedTicketCutout(),

                    // ── 3. Repositioned QR Section (Side-by-Side Layout) ─────
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                      child: Row(
                        children: [
                          // Existing QR moved to the side
                          Container(
                            padding: EdgeInsets.all(8.r),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14.r),
                              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.02),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: BarcodeWidget(
                              barcode: Barcode.qrCode(),
                              data: '${res.ticketNumber ?? res.id}',
                              width: 80.r,
                              height: 80.r,
                              color: Colors.black,
                            ),
                          ),
                          SizedBox(width: 14.w),

                          // Instructions beside the QR
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.qr_code_scanner_rounded,
                                      color: const Color(0xFF082C69),
                                      size: 16.sp,
                                    ),
                                    SizedBox(width: 6.w),
                                    Text(
                                      isArabic ? "رمز الصعود (QR)" : "Boarding QR",
                                      style: TextStyle(
                                        color: const Color(0xFF082C69),
                                        fontSize: 13.sp,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 4.h),
                                Text(
                                  isArabic
                                      ? "امسح رمز QR عند الصعود إلى الحافلة للتحقق من التذكرة."
                                      : "Scan QR code upon boarding the bus to validate your ticket.",
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w500,
                                    height: 1.35,
                                  ),
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  bookingRef,
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    color: const Color(0xFF082C69),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    ],
                  ],
                ),
              ),
              // BeepGo cancelled the trip: full refund to wallet or a replacement trip (terms section 6)
              if (rideStatus == 4 && !res.isSubscription && res.id > 0)
                _CompanyCancelChoiceCard(reservationId: res.id),
              // ── Refund Section (sequential: only after cancellation, or to track an existing request) ──
              RefundSectionWidget(
                reservation: res,
                bookingActive: isActiveCancellable,
                onActiveRequestChanged: (hasActive) {
                  if (mounted && hasActive != _hasActiveRefundRequest) {
                    setState(() => _hasActiveRefundRequest = hasActive);
                  }
                },
              ),
              SizedBox(height: 14.h),

              // ── 4. Action Buttons ──────────────────────────────────────────
              // Share Action Button
              SizedBox(
                height: 48.h,
                child: ElevatedButton.icon(
                  onPressed: () => _shareTripDetails(context, res, startPoint, endPoint, dateStr, pickupTimeStr),
                  icon: Icon(Icons.share_rounded, color: Colors.white, size: 18.sp),
                  label: Text(
                    isArabic ? "مشاركة تفاصيل الرحلة" : "Share Ticket Details",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.gold,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 10.h),

              // Track Bus (if eligible)
              if (canTrack) ...[
                SizedBox(
                  height: 48.h,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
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
                    },
                    icon: Icon(Icons.location_on_rounded, color: Colors.white, size: 18.sp),
                    label: Text(
                      translation(context)?.trackBus ?? (isArabic ? "تتبع الحافلة" : "Track Bus"),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF5A114),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 10.h),
              ],

              // Subscription rides can't be cancelled (policy): say so instead of showing nothing
              if (!canCancel && isActiveCancellable && res.isSubscription) ...[
                Container(
                  padding: EdgeInsets.all(12.r),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FA),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 18.sp, color: AppTheme.primary),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          isArabic
                              ? "رحلات الاشتراك لا يمكن إلغاؤها حالياً، وتُحسب كل رحلة من رصيد اشتراكك."
                              : "Subscription rides can't be cancelled for now; each ride counts toward your pass.",
                          style: TextStyle(fontSize: 12.sp, color: AppTheme.primary, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 10.h),
              ],

              // Cancel Booking Button (if eligible)
              if (canCancel) ...[
                SizedBox(
                  height: 48.h,
                  child: OutlinedButton.icon(
                    onPressed: () => _showCancelConfirmationDialog(context, res),
                    icon: Icon(Icons.cancel_outlined, color: Colors.red[700], size: 18.sp),
                    label: Text(
                      isArabic ? "إلغاء الحجز" : "Cancel booking",
                      style: TextStyle(
                        color: Colors.red[700],
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.red[300]!, width: 1.2),
                      backgroundColor: const Color(0xFFFFEBEE).withOpacity(0.3),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 10.h),
              ],

              // Close / Done Button
              SizedBox(
                height: 48.h,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    translation(context)?.done ?? (isArabic ? "إغلاق" : "Done"),
                    style: TextStyle(
                      color: AppTheme.primary,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Post-Cancellation Result (backend-authoritative next step) ─────────────
  // STATE 3: has_refundable_payment -> "طلب استرداد"
  // STATE 4: refund_request_exists  -> "متابعة طلب الاسترداد"
  // STATE 5: neither                -> confirmation only
  void _showCancellationResultSheet(NavigatorState rootNav, Reservation res, Map<String, dynamic> result) {
    final BuildContext navCtx = rootNav.context;
    final bool isArabic = Localizations.localeOf(navCtx).languageCode == 'ar';
    final bool requestExists = result['refund_request_exists'] == true;
    final int? requestId = result['refund_request_id'] != null ? int.tryParse(result['refund_request_id'].toString()) : null;
    final String? requestCode = result['refund_request_code']?.toString();
    final bool hasRefundable = result['has_refundable_payment'] == true;

    showModalBottomSheet(
      context: navCtx,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        Widget? primaryAction;
        String body;

        if (requestExists && requestId != null) {
          body = isArabic
              ? "يوجد طلب استرداد قائم لهذا الحجز${requestCode != null ? ' ($requestCode)' : ''}. يمكنك متابعة حالته."
              : "A refund request already exists for this booking${requestCode != null ? ' ($requestCode)' : ''}. You can track its status.";
          primaryAction = ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(sheetCtx);
              rootNav.push(MaterialPageRoute(
                builder: (_) => RefundRequestDetailsScreen(requestId: requestId),
              ));
            },
            icon: Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18.sp),
            label: Text(isArabic ? "متابعة طلب الاسترداد" : "Track Refund Request",
                style: TextStyle(color: Colors.white, fontSize: 14.sp, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.gold,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
            ),
          );
        } else if (hasRefundable) {
          body = isArabic
              ? "يوجد مبلغ مدفوع مؤهل للمراجعة. يمكنك تقديم طلب استرداد لمتابعة إعادة المبلغ."
              : "There is a paid amount eligible for review. You can submit a refund request to follow up on returning it.";
          primaryAction = ElevatedButton.icon(
            onPressed: () async {
              Navigator.pop(sheetCtx);
              final dynamic bookingId = res.bookingGroupId ??
                  ((res.ticketNumber != null && res.ticketNumber!.isNotEmpty) ? res.ticketNumber : res.id);
              final elig = await thisAppModel.checkRefundEligibility(bookingId);
              if (elig != null && elig.isEligible) {
                await rootNav.push(MaterialPageRoute(
                  builder: (_) => RefundRequestWizardScreen(reservation: res, eligibility: elig),
                ));
                thisAppModel.getRefundRequestsEndpoint(forceRefresh: true);
              } else {
                InAppBanner.show(title: elig?.reason ?? (isArabic ? "تعذر التحقق من أهلية الاسترداد حالياً." : "Could not verify refund eligibility right now."), type: InAppBannerType.error);
              }
            },
            icon: Icon(Icons.assignment_return_outlined, color: Colors.white, size: 18.sp),
            label: Text(isArabic ? "طلب استرداد" : "Request Refund",
                style: TextStyle(color: Colors.white, fontSize: 14.sp, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.gold,
          foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
            ),
          );
        } else {
          // the policy share (if any) is already back in the wallet
          final double refunded = double.tryParse(result['refunded_amount']?.toString() ?? '') ?? 0.0;
          final String tier = result['refund_tier']?.toString() ?? '';
          if (refunded > 0) {
            body = isArabic
                ? "تم إلغاء حجزك وإعادة ${refunded.toStringAsFixed(2)} ج.م إلى محفظتك."
                : "Your booking has been cancelled and EGP ${refunded.toStringAsFixed(2)} was returned to your wallet.";
          } else if (tier == 'none') {
            body = isArabic
                ? "تم إلغاء حجزك. لا يوجد استرداد لأن الإلغاء تم قبل موعد الرحلة بأقل من ساعة."
                : "Your booking has been cancelled. No refund applies because it was cancelled less than 1 hour before the trip.";
          } else {
            body = isArabic ? "تم إلغاء حجزك." : "Your booking has been cancelled.";
          }
        }

        return Container(
          padding: EdgeInsets.all(24.r),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60.r,
                height: 60.r,
                decoration: BoxDecoration(color: const Color(0xFFE8F5E9), shape: BoxShape.circle),
                child: Center(child: Icon(Icons.check_circle_rounded, color: const Color(0xFF2E7D32), size: 34.sp)),
              ),
              SizedBox(height: 16.h),
              Text(
                isArabic ? "تم إلغاء الرحلة بنجاح" : "Trip cancelled successfully",
                style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: const Color(0xFF082C69)),
              ),
              SizedBox(height: 10.h),
              Text(
                body,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey, height: 1.45),
              ),
              SizedBox(height: 22.h),
              if (primaryAction != null) ...[
                SizedBox(width: double.infinity, height: 48.h, child: primaryAction),
                SizedBox(height: 8.h),
              ],
              SizedBox(
                width: double.infinity,
                height: 46.h,
                child: TextButton(
                  onPressed: () => Navigator.pop(sheetCtx),
                  child: Text(
                    isArabic ? "إغلاق" : "Close",
                    style: TextStyle(color: AppTheme.gold, fontSize: 14.sp, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // what cancelling now refunds, from GET cancellation-status (null -> generic text)
  Widget _buildCancelQuote(Map<String, dynamic>? q, bool isArabic) {
    final textStyle = TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey, height: 1.4);
    if (q == null || q['state'] != 'cancellable') {
      return Text(
        isArabic ? "سيتم إلغاء الحجز وفق سياسة الإلغاء والاسترداد." : "Your booking will be cancelled under the cancellation & refund policy.",
        textAlign: TextAlign.center,
        style: textStyle,
      );
    }
    final double paid = double.tryParse(q['paid_amount']?.toString() ?? '') ?? 0.0;
    final double refund = double.tryParse(q['refund_amount']?.toString() ?? '') ?? 0.0;
    final String tier = q['tier']?.toString() ?? '';
    final Map policy = q['policy'] is Map ? q['policy'] as Map : const {};
    String num(dynamic v, String d) {
      final x = double.tryParse(v?.toString() ?? '');
      if (x == null) return d;
      return x == x.roundToDouble() ? x.toInt().toString() : x.toString();
    }
    final fullH = num(policy['full_refund_min_hours'], '3');
    final partH = num(policy['partial_refund_min_hours'], '1');
    final pct = num(policy['partial_refund_percent'], '50');

    String headline;
    Color color = AppTheme.primary;
    if (paid <= 0) {
      headline = isArabic ? "لم تدفع مبلغاً مقدماً لهذا الحجز، لذلك لا يوجد مبلغ للاسترداد." : "You didn't pay in advance for this booking, so there is nothing to refund.";
    } else if (tier == 'full') {
      headline = isArabic
          ? "سيُعاد إليك ${refund.toStringAsFixed(2)} ج.م بالكامل إلى محفظتك فوراً."
          : "EGP ${refund.toStringAsFixed(2)} (full amount) will go back to your wallet right away.";
    } else if (tier == 'partial') {
      headline = isArabic
          ? "سيُعاد إليك ${refund.toStringAsFixed(2)} ج.م ($pct٪) إلى محفظتك لأن الإلغاء قبل الموعد بأقل من $fullH ساعات."
          : "EGP ${refund.toStringAsFixed(2)} ($pct%) will go back to your wallet, because you're cancelling less than $fullH hours before the trip.";
    } else {
      color = Colors.red[700]!;
      headline = isArabic
          ? "لن يُسترد أي مبلغ لأن الإلغاء قبل موعد الرحلة بأقل من $partH ساعة."
          : "No refund, because you're cancelling less than $partH hour before the trip.";
    }

    return Column(
      children: [
        Text(headline, textAlign: TextAlign.center, style: textStyle.copyWith(color: color, fontWeight: FontWeight.w700)),
        SizedBox(height: 8.h),
        Text(
          isArabic
              ? "سياسة الإلغاء: استرداد كامل قبل الموعد بـ $fullH ساعات أو أكثر، و$pct٪ حتى $partH ساعة قبل الموعد، ولا استرداد بعد ذلك أو عند عدم الحضور."
              : "Policy: full refund $fullH+ hours before the trip, $pct% until $partH hour before, no refund after that or for a no-show.",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5.sp, color: AppTheme.normalGrey, height: 1.4),
        ),
      ],
    );
  }

  // ── Cancellation Bottom Sheet ──────────────────────────────────────────────
  void _showCancelConfirmationDialog(BuildContext context, Reservation res) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    bool isCancelling = false;
    // terms section 6: what the customer gets back if they cancel now (server decides)
    final Future<Map<String, dynamic>?>? quoteFuture =
        res.isSubscription ? null : thisAppModel.getCancellationStatusDirect(res.id).catchError((_) => null);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (bottomSheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: EdgeInsets.all(24.r),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40.w,
                    height: 4.h,
                    margin: EdgeInsets.only(bottom: 20.h),
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  Container(
                    width: 60.r,
                    height: 60.r,
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(Icons.cancel_outlined, color: Colors.red[700], size: 32.sp),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    isArabic ? "إلغاء الحجز" : "Cancel Booking",
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF082C69),
                    ),
                  ),
                  SizedBox(height: 10.h),
                  if (res.isSubscription)
                    Text(
                      isArabic
                          ? "سيتم إلغاء الحجز وإرجاع الرحلة إلى رصيد اشتراكك."
                          : "Your booking will be cancelled and the ride returned to your subscription balance.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AppTheme.normalGrey,
                        height: 1.4,
                      ),
                    )
                  else
                    FutureBuilder<Map<String, dynamic>?>(
                      future: quoteFuture,
                      builder: (context, snap) {
                        if (snap.connectionState != ConnectionState.done) {
                          return Padding(
                            padding: EdgeInsets.symmetric(vertical: 8.h),
                            child: SizedBox(
                              height: 20.r,
                              width: 20.r,
                              child: const CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary),
                            ),
                          );
                        }
                        return _buildCancelQuote(snap.data, isArabic);
                      },
                    ),
                  SizedBox(height: 24.h),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48.h,
                          child: OutlinedButton(
                            onPressed: isCancelling ? null : () => Navigator.pop(bottomSheetContext),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: Colors.grey[400]!),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                            child: Text(
                              isArabic ? "تراجع" : "Keep Booking",
                              style: TextStyle(
                                color: AppTheme.darkGrey,
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: SizedBox(
                          height: 48.h,
                          child: ElevatedButton(
                            onPressed: isCancelling
                                ? null
                                : () async {
                                    setSheetState(() {
                                      isCancelling = true;
                                    });
                                    try {
                                      final NavigatorState rootNav = Navigator.of(context);
                                      final result = await thisAppModel.cancelReservationEndpoint(res.id);
                                      if (context.mounted) {
                                        Navigator.pop(bottomSheetContext);
                                        Navigator.pop(context);
                                        _showCancellationResultSheet(rootNav, res, result ?? const {});
                                      }
                                    } catch (e) {
                                      setSheetState(() {
                                        isCancelling = false;
                                      });
                                      InAppBanner.show(title: e.toString().replaceAll('Exception: ', ''), type: InAppBannerType.error);
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red[700],
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                            child: isCancelling
                                ? SizedBox(
                                    height: 20.h,
                                    width: 20.h,
                                    child: const CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    isArabic ? "تأكيد الإلغاء" : "Confirm Cancel",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ── Dashed Cutout Component ──────────────────────────────────────────────────
class _DashedTicketCutout extends StatelessWidget {
  const _DashedTicketCutout();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Left notch
        Transform.translate(
          offset: const Offset(-1, 0),
          child: Container(
            width: 14.w,
            height: 24.h,
            decoration: const BoxDecoration(
              color: Color(0xFFF6F8FB),
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(14),
                bottomRight: Radius.circular(14),
              ),
            ),
          ),
        ),
        // Dashed line
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final boxWidth = constraints.constrainWidth();
              const dashWidth = 5.0;
              final dashHeight = 1.2.h;
              final dashCount = (boxWidth / (2 * dashWidth)).floor();
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(dashCount, (_) {
                  return SizedBox(
                    width: dashWidth,
                    height: dashHeight,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(color: Color(0xFFCBD5E1)),
                    ),
                  );
                }),
              );
            },
          ),
        ),
        // Right notch
        Transform.translate(
          offset: const Offset(1, 0),
          child: Container(
            width: 14.w,
            height: 24.h,
            decoration: const BoxDecoration(
              color: Color(0xFFF6F8FB),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(14),
                bottomLeft: Radius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "إلغاء رحلة اليوم" for a day covered by a route subscription pass (no reservation behind it):
/// confirm, ask the server to skip that day, then refresh the trips list.
Future<void> confirmSkipSubscriptionDay(BuildContext context, Reservation res) async {
  final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
  final int? passId = res.subscriptionId;
  final int plannedTripId = res.trip?.id ?? ((-res.id) % 1000000);
  if (passId == null || plannedTripId <= 0) return;

  final ok = await showBeepGoActionSheet(
    context,
    icon: Icons.event_busy_rounded,
    title: isArabic ? 'إلغاء رحلة هذا اليوم؟' : 'Skip this day?',
    message: isArabic
        ? 'لن تُحسب هذه الرحلة من اشتراكك، وسيعرف السائق أنك لن تركب.'
        : "This ride won't count against your pass, and the driver will know you're not coming.",
    confirmText: isArabic ? 'إلغاء رحلة اليوم' : 'Skip this day',
    cancelText: isArabic ? 'تراجع' : 'Back',
    destructive: true,
  );
  if (ok != true) return;

  final vm = serviceLocator<ThisApplicationViewModel>();
  try {
    final resp = await http
        .post(
          Uri.parse('${Config.serverUrl}/api/customer/subscription-rides/skip'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer ${vm.apiToken}',
          },
          body: jsonEncode({'subscription_id': passId, 'planned_trip_id': plannedTripId}),
        )
        .timeout(Duration(seconds: Constant.timeOut));
    final body = jsonDecode(resp.body);
    final message = body is Map ? body['message']?.toString() : null;
    InAppBanner.show(
      title: message ?? (isArabic ? 'تم الإلغاء' : 'Done'),
      type: resp.statusCode == 200 ? InAppBannerType.success : InAppBannerType.error,
    );
    if (resp.statusCode == 200) vm.getReservationsEndpoint();
  } catch (e) {
    InAppBanner.show(title: Tools.friendlyError(e), type: InAppBannerType.error);
  }
}

// ── BeepGo cancelled the trip: customer picks full wallet refund or a replacement trip ──
class _CompanyCancelChoiceCard extends StatefulWidget {
  final int reservationId;
  const _CompanyCancelChoiceCard({required this.reservationId});

  @override
  State<_CompanyCancelChoiceCard> createState() => _CompanyCancelChoiceCardState();
}

class _CompanyCancelChoiceCardState extends State<_CompanyCancelChoiceCard> {
  final ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();
  Map<String, dynamic>? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    thisAppModel.getCancellationStatusDirect(widget.reservationId).then((s) {
      if (mounted) setState(() => _status = s);
    }).catchError((_) {});
  }

  Future<void> _choose(String choice) async {
    setState(() => _busy = true);
    try {
      final res = await thisAppModel.chooseCompanyCancelRemedyDirect(widget.reservationId, choice);
      if (!mounted) return;
      final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
      final double refunded = double.tryParse(res?['refunded_amount']?.toString() ?? '') ?? 0.0;
      final String msg = isArabic
          ? (res?['message']?.toString() ?? "تم تسجيل اختيارك.")
          : (choice == 'wallet'
              ? (refunded > 0 ? "EGP ${refunded.toStringAsFixed(2)} was returned to your wallet." : "Your choice was saved.")
              : "Customer service will contact you to book a replacement trip${res?['ticket_code'] != null ? ' (ticket ${res!['ticket_code']})' : ''}.");
      InAppBanner.show(title: msg, type: InAppBannerType.success);
      setState(() {
        _busy = false;
        _status = {...?_status, 'choice_required': false, 'choice': choice};
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      InAppBanner.show(title: e.toString().replaceAll('Exception: ', ''), type: InAppBannerType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _status;
    if (s == null || s['state'] != 'company_cancelled') return const SizedBox.shrink();
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final double amount = double.tryParse(s['refund_amount']?.toString() ?? '') ?? 0.0;
    final String? choice = s['choice']?.toString();
    final bool required = s['choice_required'] == true;

    Widget body;
    if (!required) {
      body = Text(
        choice == 'rebook'
            ? (isArabic ? "طلبت رحلة بديلة، وستتواصل معك خدمة العملاء." : "You asked for a replacement trip; customer service will contact you.")
            : (isArabic ? "تم تعويضك عن إلغاء الرحلة." : "You've been compensated for this cancellation."),
        style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey, height: 1.4),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isArabic
                ? "ألغت BeepGo هذه الرحلة. اختر التعويض المناسب لك:"
                : "BeepGo cancelled this trip. Choose how you'd like to be compensated:",
            style: TextStyle(fontSize: 13.sp, color: AppTheme.darkGrey, height: 1.4, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 12.h),
          if (amount > 0) ...[
            SizedBox(
              height: 46.h,
              child: ElevatedButton(
                onPressed: _busy ? null : () => _choose('wallet'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.gold,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                child: Text(
                  isArabic
                      ? "استرداد ${amount.toStringAsFixed(2)} ج.م كاملة إلى المحفظة"
                      : "Refund EGP ${amount.toStringAsFixed(2)} in full to my wallet",
                  style: TextStyle(color: Colors.white, fontSize: 13.5.sp, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            SizedBox(height: 8.h),
          ],
          SizedBox(
            height: 46.h,
            child: OutlinedButton(
              onPressed: _busy ? null : () => _choose('rebook'),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppTheme.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
              ),
              child: Text(
                isArabic ? "احجزوا لي رحلة بديلة" : "Book me a replacement trip",
                style: TextStyle(color: AppTheme.primary, fontSize: 13.5.sp, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      );
    }

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFEFF2F6)),
      ),
      child: body,
    );
  }
}
