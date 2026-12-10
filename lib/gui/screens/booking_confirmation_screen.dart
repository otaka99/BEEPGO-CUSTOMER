import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:barcode_widget/barcode_widget.dart';
import 'package:dotted_line/dotted_line.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/main.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

const _navy = AppTheme.primary;          // #082C69
const _gold = AppTheme.colorSecondary;   // #F5A114
const _bg = AppTheme.backgroundColor;   // #F7F8FC
const _txtPrimary = AppTheme.darkGrey;  // #081A38
const _neutral = AppTheme.normalGrey;    // #64748B

/// Booking details known on the payment screen, shown immediately after a
/// successful booking while the created reservation is being resolved.
class BookingConfirmationData {
  final int? plannedTripId;
  final String routeTitle;
  final String pickupName;
  final String destinationName;
  final String dateText;
  final String timeText;
  final int seatsCount;
  final String paymentLabel;
  final bool isPaid;
  final String? startDate; // yyyy-MM-dd
  final String? startTime; // HH:mm[:ss]

  const BookingConfirmationData({
    this.plannedTripId,
    required this.routeTitle,
    required this.pickupName,
    required this.destinationName,
    required this.dateText,
    required this.timeText,
    required this.seatsCount,
    required this.paymentLabel,
    required this.isPaid,
    this.startDate,
    this.startTime,
  });
}

class BookingConfirmationScreen extends StatefulWidget {
  final BookingConfirmationData data;
  final int? reservationId; // returned by the pay endpoint when available

  const BookingConfirmationScreen({Key? key, required this.data, this.reservationId}) : super(key: key);

  @override
  State<BookingConfirmationScreen> createState() => _BookingConfirmationScreenState();
}

class _BookingConfirmationScreenState extends State<BookingConfirmationScreen> {
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();
  Reservation? _reservation;
  bool _isResolving = true;

  @override
  void initState() {
    super.initState();
    _resolveReservation();
  }

  // Resolve the created reservation: by the id returned from the pay endpoint,
  // otherwise as the newest reservation of this planned trip.
  Future<void> _resolveReservation() async {
    final token = thisAppModel.apiToken;
    if (token == null || token.isEmpty) {
      setState(() => _isResolving = false);
      return;
    }
    try {
      final resp = await AllApis().getReservations(token);
      final items = resp.items ?? [];
      Reservation? match;
      for (final r in items) {
        if (widget.reservationId != null) {
          if (r.id == widget.reservationId) {
            match = r;
            break;
          }
          continue;
        }
        if (widget.data.plannedTripId != null && r.trip?.id != widget.data.plannedTripId) continue;
        if (match == null || r.id > match.id) match = r;
      }
      if (!mounted) return;
      setState(() {
        _reservation = match;
        _isResolving = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isResolving = false);
    }
    thisAppModel.getReservationsEndpoint();
  }

  String? get _bookingRef {
    final res = _reservation;
    if (res == null) return null;
    final ticket = res.ticketNumber;
    if (ticket != null && ticket.isNotEmpty) {
      return ticket.toUpperCase().startsWith('BG-') ? ticket : 'BG-$ticket';
    }
    return 'BG-${res.id}';
  }

  void _copyBookingRef(bool isRtl) {
    final ref = _bookingRef;
    if (ref == null) return;
    Clipboard.setData(ClipboardData(text: ref));
    InAppBanner.show(title: isRtl ? 'تم نسخ رقم الحجز' : 'Booking number copied', type: InAppBannerType.success);
  }

  void _shareTripDetails(bool isRtl) {
    final d = widget.data;
    final StringBuffer buffer = StringBuffer();
    buffer.writeln(isRtl ? "تفاصيل تذكرة بيب جو 🎫" : "BeepGo Ticket Details 🎫");
    buffer.writeln("━━━━━━━━━━━━━━━━━━━");
    if (_bookingRef != null) {
      buffer.writeln("${isRtl ? 'رقم الحجز' : 'Booking Ref'}: $_bookingRef");
    }
    buffer.writeln("${isRtl ? 'مسار الرحلة' : 'Route'}: ${d.routeTitle}");
    buffer.writeln("${isRtl ? 'نقطة الركوب' : 'Pickup'}: ${d.pickupName}");
    buffer.writeln("${isRtl ? 'الوجهة' : 'Dropoff'}: ${d.destinationName}");
    buffer.writeln("${isRtl ? 'التاريخ' : 'Date'}: ${d.dateText}");
    buffer.writeln("${isRtl ? 'وقت المغادرة' : 'Departure'}: ${d.timeText}");
    buffer.writeln("${isRtl ? 'عدد المقاعد' : 'Seats'}: ${d.seatsCount}");
    buffer.writeln("━━━━━━━━━━━━━━━━━━━");
    buffer.writeln(isRtl ? "نتمنى لك رحلة سعيدة مع بيب جو! 🚌" : "Have a great trip with BeepGo! 🚌");

    Share.share(
      buffer.toString(),
      subject: isRtl ? "تذكرة حجز بيب جو" : "BeepGo Booking Ticket",
    );
  }

  Future<void> _addToCalendar(bool isRtl) async {
    final d = widget.data;
    DateTime? start;
    if (d.startDate != null && d.startDate!.isNotEmpty) {
      final time = (d.startTime ?? '00:00').trim();
      start = DateTime.tryParse('${d.startDate!.trim().split(' ').first} ${time.length == 5 ? '$time:00' : time}');
    }
    if (start == null) {
      InAppBanner.show(title: isRtl ? 'تعذر تحديد موعد الرحلة' : 'Trip time unavailable', type: InAppBannerType.info);
      return;
    }
    final end = start.add(const Duration(hours: 1));
    String fmt(DateTime t) =>
        '${t.year.toString().padLeft(4, '0')}${t.month.toString().padLeft(2, '0')}${t.day.toString().padLeft(2, '0')}'
        'T${t.hour.toString().padLeft(2, '0')}${t.minute.toString().padLeft(2, '0')}00';
    final uri = Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': 'BeepGo: ${d.routeTitle}',
      'dates': '${fmt(start)}/${fmt(end)}',
      'ctz': 'Africa/Cairo',
      'location': d.pickupName,
      'details': _bookingRef != null ? '${isRtl ? 'رقم الحجز' : 'Booking'}: $_bookingRef' : '',
    });
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _openMyTrips() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    MyHomePage.homeKey.currentState?.setIndex(2);
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Navy Success Header with overlapping Ticket Card
              Stack(
                children: [
                  _buildSuccessHeader(isRtl),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        16.w, MediaQuery.of(context).padding.top + 200.h, 16.w, 0),
                    child: _buildTicketCard(isRtl),
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                    16.w, 18.h, 16.w, 20.h + MediaQuery.of(context).padding.bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Share Trip Details
                    SizedBox(
                      height: 50.h,
                      child: OutlinedButton.icon(
                        onPressed: () => _shareTripDetails(isRtl),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: _gold, width: 1.4),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                        ),
                        icon: Icon(Icons.share_rounded, color: _gold, size: 20.sp),
                        label: Text(
                          isRtl ? 'مشاركة تفاصيل الرحلة' : 'Share Trip Details',
                          style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: const Color(0xFFD97706)),
                        ),
                      ),
                    ),
                    SizedBox(height: 12.h),
                    Row(
                      children: [
                        // View My Trips
                        Expanded(
                          child: SizedBox(
                            height: 50.h,
                            child: ElevatedButton.icon(
                              onPressed: _openMyTrips,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _gold,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                              ),
                              icon: Icon(Icons.confirmation_number_outlined, color: AppTheme.primary, size: 20.sp),
                              label: Text(
                                isRtl ? 'عرض رحلتي' : 'View My Trip',
                                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: AppTheme.primary),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        // Add To Calendar
                        Expanded(
                          child: SizedBox(
                            height: 50.h,
                            child: OutlinedButton.icon(
                              onPressed: () => _addToCalendar(isRtl),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: AppTheme.gold, width: 1.4),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                              ),
                              icon: Icon(Icons.event_available_rounded, color: _navy, size: 20.sp),
                              label: Text(
                                isRtl ? 'إضافة للتقويم' : 'Add to Calendar',
                                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: _navy),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessHeader(bool isRtl) {
    return Container(
      height: MediaQuery.of(context).padding.top + 250.h,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF082C69), // Navy primary
            Color(0xFF061B40), // Dark navy
          ],
        ),
      ),
      child: Stack(
        children: [
          // ── Decorative background circles ───────────────────
          PositionedDirectional(
            top: -80.h,
            end: -60.w,
            child: Container(
              width: 220.r,
              height: 220.r,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.06), width: 1.2),
              ),
            ),
          ),
          PositionedDirectional(
            bottom: -40.h,
            start: -70.w,
            child: Container(
              width: 200.r,
              height: 200.r,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _gold.withOpacity(0.05),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, MediaQuery.of(context).padding.top + 10.h, 16.w, 0),
            child: Column(
              children: [
                // Top bar: Logo + Back Button
                Row(
                  children: [
                    // back on the leading side (right in Arabic), logo at the end
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: EdgeInsets.all(8.r),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 17.sp,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Image.asset(
                      'assets/images/beepgo_logo.png',
                      height: 32.h,
                      fit: BoxFit.contain,
                      color: Colors.white,
                      colorBlendMode: BlendMode.srcIn,
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                // Success Badge
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.6, end: 1.0),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                  child: Container(
                    width: 62.r,
                    height: 62.r,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF4ADE80), Color(0xFF16A34A)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF22C55E).withOpacity(0.45),
                          blurRadius: 22,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Icon(Icons.check_rounded, color: Colors.white, size: 38.sp),
                  ),
                ),
                SizedBox(height: 14.h),
                Text(
                  isRtl ? 'تم تأكيد الحجز بنجاح' : 'Booking Confirmed',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  isRtl ? 'نتمنى لك رحلة ممتعة وآمنة' : 'We wish you a pleasant and safe trip',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.75),
                    fontSize: 12.5.sp,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketCard(bool isRtl) {
    final d = widget.data;
    final ref = _bookingRef;
    final qrData = _reservation != null ? '${_reservation!.ticketNumber ?? _reservation!.id}' : null;

    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: [
          BoxShadow(
            color: _navy.withOpacity(0.10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: Booking Number & Payment Status
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isRtl ? 'رقم الحجز' : 'Booking Number',
                      style: TextStyle(fontSize: 10.5.sp, color: _neutral),
                    ),
                    SizedBox(height: 2.h),
                    if (ref != null)
                      GestureDetector(
                        onTap: () => _copyBookingRef(isRtl),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                ref,
                                textDirection: TextDirection.ltr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w800,
                                  color: _txtPrimary,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                            SizedBox(width: 6.w),
                            Icon(Icons.copy_rounded, size: 15.sp, color: _navy),
                          ],
                        ),
                      )
                    else
                      _buildSkeleton(width: 140.w, height: 16.h, show: _isResolving),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                decoration: BoxDecoration(
                  color: d.isPaid ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      d.isPaid ? Icons.check_rounded : Icons.payments_outlined,
                      size: 13.sp,
                      color: d.isPaid ? const Color(0xFF16A34A) : const Color(0xFFB45309),
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      d.isPaid
                          ? (isRtl ? 'مدفوع' : 'Paid')
                          : (isRtl ? 'الدفع عند الركوب' : 'Pay on boarding'),
                      style: TextStyle(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                        color: d.isPaid ? const Color(0xFF16A34A) : const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 12.h),
            child: const DottedLine(dashColor: Color(0xFFCBD5E1), dashLength: 5, dashGapLength: 4),
          ),

          // Row 2: Trip Details & QR Code
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(6.r),
                          decoration: BoxDecoration(
                            color: _navy.withOpacity(0.08),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.directions_bus_rounded, size: 16.sp, color: _navy),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            d.routeTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: _txtPrimary),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 6.h),
                    _buildDetailRow(Icons.location_on_rounded, isRtl ? 'أقرب نقطة ركوب' : 'Pickup', d.pickupName),
                    _buildDetailRow(Icons.location_on_rounded, isRtl ? 'الوجهة' : 'Destination', d.destinationName),
                    _buildDetailRow(Icons.calendar_today_rounded, isRtl ? 'التاريخ' : 'Date', d.dateText),
                    _buildDetailRow(Icons.access_time_rounded, isRtl ? 'وقت المغادرة' : 'Departure', d.timeText),
                    _buildDetailRow(Icons.people_outline_rounded, isRtl ? 'عدد المقاعد' : 'Seats', '${d.seatsCount}'),
                    _buildDetailRow(Icons.account_balance_wallet_outlined, isRtl ? 'طريقة الدفع' : 'Payment', d.paymentLabel,
                        isLast: true),
                  ],
                ),
              ),
              SizedBox(width: 10.w),
              // QR Code Box
              Container(
                width: 112.w,
                padding: EdgeInsets.all(8.r),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    qrData != null
                        ? BarcodeWidget(
                            barcode: Barcode.qrCode(),
                            data: qrData,
                            width: 94.r,
                            height: 94.r,
                            color: Colors.black,
                          )
                        : _buildSkeleton(width: 94.r, height: 94.r, show: _isResolving),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Icon(Icons.info_outline_rounded, size: 11.sp, color: _neutral),
                        SizedBox(width: 3.w),
                        Expanded(
                          child: Text(
                            isRtl ? 'اعرض هذا الرمز عند الصعود' : 'Show this code when boarding',
                            style: TextStyle(fontSize: 8.5.sp, color: _neutral, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, {bool isLast = false}) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 7.h),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14.sp, color: _navy),
          SizedBox(width: 6.w),
          Text(
            label,
            style: TextStyle(fontSize: 10.5.sp, color: _neutral),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: 11.5.sp, fontWeight: FontWeight.w700, color: _txtPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeleton({required double width, required double height, required bool show}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: show ? const Color(0xFFF1F5F9) : Colors.transparent,
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: show
          ? null
          : Center(child: Icon(Icons.qr_code_2_rounded, color: const Color(0xFFCBD5E1), size: height * 0.6)),
    );
  }
}
