import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/model/trip_details.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/gui/widgets/trip_driver_card.dart';

/// Journey stages of the customer's own segment (pickup -> drop-off).
class TrackingStage {
  static const int waiting = 0;
  static const int toPickup = 1;
  static const int atPickup = 2;
  static const int toDropoff = 3;
  static const int arrived = 4;
}

class LiveTrackingCard extends StatelessWidget {
  final Reservation reservation;
  final bool isTripStarted;
  final double? busLat;
  final double? busLng;
  final bool isLiveLocationAvailable;
  final Widget? mapView;
  final VoidCallback? onViewFullRoute;
  final VoidCallback? onCallDriver;
  final Future<void> Function()? onRefresh;

  const LiveTrackingCard({
    super.key,
    required this.reservation,
    required this.isTripStarted,
    this.busLat,
    this.busLng,
    this.isLiveLocationAvailable = false,
    this.mapView,
    this.onViewFullRoute,
    this.onCallDriver,
    this.onRefresh,
  });

  static const Color brandNavy = Color(0xFF082C69);
  static const Color brandDarkNavy = Color(0xFF061B40);
  static const Color brandGold = Color(0xFFF5A114);
  static const Color successGreen = Color(0xFF16A34A);
  static const Color slate = Color(0xFF64748B);
  static const Color border = Color(0xFFE2E8F0);

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final lang = isArabic ? 'ar' : 'en';
    final trip = reservation.trip;
    final driver = trip?.driver;
    final bus = trip?.bus;

    // Driver real details
    String? driverName = driver?.name;
    if (driverName == null || driverName.trim().isEmpty) {
      final fName = driver?.driverData?.firstName?.trim() ?? '';
      final lName = driver?.driverData?.lastName?.trim() ?? '';
      final full = '$fName $lName'.trim();
      if (full.isNotEmpty) driverName = full;
    }
    final driverAvatar = driver?.avatar;

    // Bus real details
    final busLicense = bus?.license.trim() ?? '';
    final rawVehicleType = bus?.vehicleType?.trim();
    final vehicleType = (rawVehicleType != null && rawVehicleType.isNotEmpty) ? rawVehicleType : null;

    // ─── Resolve the customer's pickup / drop-off rows in the planned trip ───
    final details = (trip?.plannedTripDetail ?? const []).whereType<TripDetails>().toList();
    final pickupStopId = reservation.firstStop?.id ?? reservation.startStopId;
    final dropoffStopId = reservation.lastStop?.id ?? reservation.endStopID;
    final pickupIdx = pickupStopId == null ? -1 : details.indexWhere((d) => d.stopId == pickupStopId);
    final dropoffIdx = dropoffStopId == null ? -1 : details.lastIndexWhere((d) => d.stopId == dropoffStopId);
    final TripDetails? pickupDetail = pickupIdx != -1 ? details[pickupIdx] : null;
    final TripDetails? dropoffDetail = dropoffIdx != -1 ? details[dropoffIdx] : null;

    final pickupName = reservation.firstStop?.name ??
        pickupDetail?.stop?.name ??
        reservation.startAddress ??
        (isArabic ? 'محطة الركوب' : 'Pickup Stop');
    final dropoffName = reservation.lastStop?.name ??
        dropoffDetail?.stop?.name ??
        reservation.destinationAddress ??
        (isArabic ? 'محطة الوصول' : 'Drop-off Stop');

    final pickupLat = _toDouble(reservation.firstStop?.lat ?? pickupDetail?.stop?.lat);
    final pickupLng = _toDouble(reservation.firstStop?.lng ?? pickupDetail?.stop?.lng);
    final dropoffLat = _toDouble(reservation.lastStop?.lat ?? dropoffDetail?.stop?.lat) ?? reservation.endPointLatitude;
    final dropoffLng = _toDouble(reservation.lastStop?.lng ?? dropoffDetail?.stop?.lng) ?? reservation.endPointLongitude;

    final hasBusPosition = busLat != null && busLng != null && (busLat != 0 || busLng != 0);
    double? distanceTo(double? lat, double? lng) {
      if (!hasBusPosition || lat == null || lng == null || (lat == 0 && lng == 0)) return null;
      return Tools.calculateDistance(busLat, busLng, lat, lng);
    }

    final distToPickupKm = distanceTo(pickupLat, pickupLng);
    final distToDropoffKm = distanceTo(dropoffLat, dropoffLng);

    final isBoarded = reservation.isBoarded;
    final pickupSkipped = pickupDetail?.isSkipped ?? false;

    // ─── Stage resolution ────────────────────────────────────────────────────
    // The bus has left the customer's stop once the driver marks departure,
    // skips it, reaches any later stop, or (boarded) drives 300 m away.
    final laterStopReached = pickupIdx != -1 &&
        details.skip(pickupIdx + 1).any((d) => d.hasArrived);
    final pickupPassed = (pickupDetail?.hasDeparted ?? false) ||
        pickupSkipped ||
        laterStopReached ||
        (isBoarded && distToPickupKm != null && distToPickupKm > 0.3);
    final atPickup = (pickupDetail?.hasArrived ?? false) ||
        isBoarded ||
        (distToPickupKm != null && distToPickupKm <= 0.1);
    final dropoffReached = reservation.rideStatus == 3 ||
        (dropoffDetail?.hasArrived ?? false) ||
        (pickupPassed && distToDropoffKm != null && distToDropoffKm <= 0.1);

    int stage;
    if (dropoffReached) {
      stage = TrackingStage.arrived;
    } else if (!isTripStarted) {
      stage = TrackingStage.waiting;
    } else if (pickupPassed || isBoarded) {
      // on board: show the arrival time and the stops left right away
      stage = TrackingStage.toDropoff;
    } else if (atPickup) {
      stage = TrackingStage.atPickup;
    } else {
      stage = TrackingStage.toPickup;
    }
    final missedPickup = pickupSkipped && !isBoarded && stage == TrackingStage.toDropoff;

    // ─── ETA (road distance ≈ 1.3 × straight line, ~25 km/h city average) ────
    int? etaMinutes;
    final etaDistance = stage == TrackingStage.toPickup
        ? distToPickupKm
        : (stage == TrackingStage.toDropoff ? distToDropoffKm : null);
    if (etaDistance != null && isLiveLocationAvailable) {
      etaMinutes = ((etaDistance * 1.3) / 25 * 60).ceil();
      if (etaMinutes < 1) etaMinutes = 1;
    }

    // ─── Expected time row ───────────────────────────────────────────────────
    String formatTime(String? raw) {
      if (raw == null || raw.trim().isEmpty) return '--:--';
      return Tools.formatTimeLocalized(raw, lang);
    }

    final String timeLabel;
    final String timeValue;
    if (stage == TrackingStage.arrived) {
      timeLabel = isArabic ? 'وقت الوصول' : 'Arrived at';
      timeValue = formatTime(dropoffDetail?.arrivedAt ?? dropoffDetail?.actualTimestamp ?? dropoffDetail?.plannedTimeStamp);
    } else if (stage == TrackingStage.toDropoff) {
      timeLabel = isArabic ? 'الوصول المتوقع لوجهتك' : 'Expected at destination';
      timeValue = etaMinutes != null
          ? Tools.formatTimeLocalized(_clock(DateTime.now().add(Duration(minutes: etaMinutes))), lang)
          : Tools.formatEstimatedTime(formatTime(dropoffDetail?.plannedTimeStamp));
    } else {
      timeLabel = isArabic ? 'موعد الوصول المتوقع' : 'Expected Arrival';
      timeValue = Tools.formatEstimatedTime(formatTime(
          reservation.plannedStartTime ?? pickupDetail?.plannedTimeStamp ?? trip?.firstStopTime));
    }

    // ─── Status row ──────────────────────────────────────────────────────────
    final String statusText;
    final Color statusColor;
    switch (stage) {
      case TrackingStage.toPickup:
        statusText = isArabic ? 'السائق في الطريق إلى محطتك' : 'Driver on the way to your stop';
        statusColor = successGreen;
        break;
      case TrackingStage.atPickup:
        statusText = isArabic ? 'السائق في محطتك' : 'Driver at your stop';
        statusColor = brandGold;
        break;
      case TrackingStage.toDropoff:
        statusText = missedPickup
            ? (isArabic ? 'تم تخطي محطتك' : 'Your stop was skipped')
            : (isBoarded
                ? (isArabic ? 'على متن الحافلة' : 'On board')
                : (isArabic ? 'في الطريق إلى وجهتك' : 'Heading to destination'));
        statusColor = missedPickup ? const Color(0xFFDC2626) : successGreen;
        break;
      case TrackingStage.arrived:
        statusText = isArabic ? 'وصلت إلى وجهتك' : 'Arrived';
        statusColor = brandNavy;
        break;
      default:
        statusText = isArabic ? 'بانتظار انطلاق الرحلة' : 'Waiting for departure';
        statusColor = slate;
    }

    // ─── Next stop row ───────────────────────────────────────────────────────
    String nextStopLabel = isArabic ? 'المحطة القادمة' : 'Next Stop';
    String nextStopName;
    if (stage == TrackingStage.arrived) {
      nextStopLabel = isArabic ? 'محطة الوصول' : 'Drop-off Stop';
      nextStopName = dropoffName;
    } else if (stage == TrackingStage.toDropoff) {
      nextStopName = dropoffName;
      if (pickupIdx != -1 && dropoffIdx > pickupIdx) {
        for (var i = pickupIdx + 1; i <= dropoffIdx; i++) {
          final d = details[i];
          if (!d.hasArrived && !d.isSkipped) {
            nextStopName = d.stop?.name ?? dropoffName;
            break;
          }
        }
      }
    } else {
      nextStopName = pickupName;
    }

    final content = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 24.h + MediaQuery.of(context).padding.bottom),
      children: [
        _buildHeadline(isArabic, stage, etaMinutes, isBoarded, dropoffName: dropoffName),
        SizedBox(height: 12.h),
        if (mapView != null) ...[
          _buildMapCard(isArabic, stage),
          SizedBox(height: 12.h),
        ],
        _buildInfoCardsRow(
          timeLabel: timeLabel,
          timeValue: timeValue,
          statusLabel: isArabic ? 'حالة الرحلة' : 'Trip Status',
          statusText: statusText,
          statusColor: statusColor,
          nextStopLabel: nextStopLabel,
          nextStopName: nextStopName,
        ),
        SizedBox(height: 12.h),
        // started trip with driver data: shared driver & vehicle card (with call button)
        if (isTripStarted && TripDriverInfo.of(reservation, isArabic: isArabic) != null)
          TripDriverCard(reservation: reservation)
        else
        _buildDriverVehicleSection(
          isArabic: isArabic,
          driverName: driverName,
          driverAvatar: driverAvatar,
          busLicense: busLicense,
          vehicleType: vehicleType,
        ),
        SizedBox(height: 12.h),
        // on the way to the destination: the stops left up to the customer's drop-off
        if (stage == TrackingStage.toDropoff && pickupIdx != -1 && dropoffIdx > pickupIdx) ...[
          _buildRemainingStops(
            isArabic: isArabic,
            lang: lang,
            details: details,
            pickupIdx: pickupIdx,
            dropoffIdx: dropoffIdx,
            onViewFullRoute: onViewFullRoute,
          ),
          SizedBox(height: 12.h),
        ],
        _buildProgressSection(isArabic: isArabic, stage: stage),
      ],
    );

    if (onRefresh == null) return content;
    return RefreshIndicator(
      color: brandNavy,
      onRefresh: onRefresh!,
      child: content,
    );
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  // ─── Sub-widgets ──────────────────────────────────────────────────────────

  static String _clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Widget _buildHeadline(bool isArabic, int stage, int? etaMinutes, bool isBoarded, {required String dropoffName}) {
    String lead;
    String? highlight;
    String trail = '';
    switch (stage) {
      case TrackingStage.toPickup:
        if (etaMinutes != null) {
          lead = isArabic ? 'السائق في الطريق إلى محطتك، يصل خلال ' : 'Your driver is on the way, arriving in ';
          highlight = _minutesValue(etaMinutes, isArabic);
          trail = _minutesUnit(etaMinutes, isArabic);
        } else {
          lead = isArabic ? 'السائق في الطريق إلى محطتك' : 'Your driver is on the way to your stop';
        }
        break;
      case TrackingStage.atPickup:
        lead = isArabic ? 'السائق في محطتك الآن، توجّه إلى الحافلة' : 'Your driver is at your stop, head to the bus';
        break;
      case TrackingStage.toDropoff:
        if (etaMinutes != null) {
          lead = isArabic ? 'ستصل إلى $dropoffName خلال ' : 'You reach $dropoffName in ';
          highlight = _minutesValue(etaMinutes, isArabic);
          trail = _minutesUnit(etaMinutes, isArabic);
        } else {
          lead = isBoarded
              ? (isArabic ? 'أنت على متن الحافلة في الطريق إلى $dropoffName' : 'You are on board, heading to $dropoffName')
              : (isArabic ? 'في الطريق إلى $dropoffName' : 'On the way to $dropoffName');
        }
        break;
      case TrackingStage.arrived:
        lead = isArabic ? 'وصلت إلى وجهتك بسلامة' : 'You have arrived safely';
        break;
      default:
        lead = isArabic ? 'الرحلة لم تبدأ بعد' : 'The trip has not started yet';
    }

    final bool isLive = stage >= TrackingStage.toPickup && stage <= TrackingStage.toDropoff;
    final Color chipColor = isLive
        ? successGreen
        : (stage == TrackingStage.arrived ? brandNavy : slate);
    final String chipText = isLive
        ? (isArabic ? 'رحلة نشطة' : 'Active trip')
        : (stage == TrackingStage.arrived
            ? (isArabic ? 'مكتملة' : 'Completed')
            : (isArabic ? 'لم تبدأ' : 'Not started'));

    return Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: lead),
                if (highlight != null)
                  TextSpan(
                    text: highlight,
                    style: TextStyle(color: brandGold, fontSize: 17.sp, fontWeight: FontWeight.w900),
                  ),
                if (trail.isNotEmpty)
                  TextSpan(
                    text: ' $trail',
                    style: const TextStyle(color: brandGold),
                  ),
              ],
            ),
            style: TextStyle(
              color: brandDarkNavy,
              fontSize: 14.sp,
              fontWeight: FontWeight.w800,
              height: 1.4,
            ),
          ),
        ),
        SizedBox(width: 10.w),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
          decoration: BoxDecoration(
            color: chipColor.withOpacity(0.08),
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(color: chipColor.withOpacity(0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (stage == TrackingStage.arrived)
                Icon(Icons.check_circle_rounded, size: 13.sp, color: chipColor)
              else
                Container(
                  width: 7.r,
                  height: 7.r,
                  decoration: BoxDecoration(color: chipColor, shape: BoxShape.circle),
                ),
              SizedBox(width: 5.w),
              Text(
                chipText,
                style: TextStyle(color: chipColor, fontSize: 11.sp, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _minutesValue(int minutes, bool isArabic) {
    if (isArabic && minutes == 1) return 'دقيقة';
    if (isArabic && minutes == 2) return 'دقيقتين';
    return '$minutes';
  }

  String _minutesUnit(int minutes, bool isArabic) {
    if (!isArabic) return minutes == 1 ? 'minute' : 'minutes';
    if (minutes <= 2) return '';
    return minutes <= 10 ? 'دقائق' : 'دقيقة';
  }

  Widget _buildMapCard(bool isArabic, int stage) {
    return Container(
      height: 250.h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18.r),
        child: Stack(
          children: [
            Positioned.fill(child: mapView!),
            if (isTripStarted && !isLiveLocationAvailable && stage != TrackingStage.arrived)
              Positioned(
                top: 10.h,
                left: 10.w,
                right: 10.w,
                child: Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: brandDarkNavy.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.gps_not_fixed_rounded, size: 14.sp, color: brandGold),
                        SizedBox(width: 6.w),
                        Text(
                          isArabic ? 'بانتظار موقع الحافلة المباشر' : 'Waiting for live bus location',
                          style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (onViewFullRoute != null)
              PositionedDirectional(
                bottom: 10.h,
                end: 10.w,
                child: Material(
                  color: Colors.white,
                  elevation: 2,
                  shadowColor: Colors.black26,
                  borderRadius: BorderRadius.circular(12.r),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12.r),
                    onTap: onViewFullRoute,
                    child: Padding(
                      padding: EdgeInsets.all(9.r),
                      child: Icon(Icons.my_location_rounded, size: 20.sp, color: brandNavy),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCardsRow({
    required String timeLabel,
    required String timeValue,
    required String statusLabel,
    required String statusText,
    required Color statusColor,
    required String nextStopLabel,
    required String nextStopName,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          _buildInfoListRow(
            icon: Icons.schedule_rounded,
            label: timeLabel,
            value: timeValue,
            valueColor: brandNavy,
            valueSize: 15.sp,
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          _buildInfoListRow(
            icon: Icons.directions_bus_rounded,
            label: statusLabel,
            value: statusText,
            valueColor: statusColor,
            valueSize: 14.sp,
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          _buildInfoListRow(
            icon: Icons.place_rounded,
            label: nextStopLabel,
            value: nextStopName,
            valueColor: brandDarkNavy,
            valueSize: 13.5.sp,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoListRow({
    required IconData icon,
    required String label,
    required String value,
    required Color valueColor,
    required double valueSize,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      child: Row(
        children: [
          Icon(icon, size: 19.sp, color: brandNavy),
          SizedBox(width: 8.w),
          Text(
            label,
            style: TextStyle(
              color: slate,
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: valueColor,
                fontSize: valueSize,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDriverVehicleSection({
    required bool isArabic,
    required String? driverName,
    required String? driverAvatar,
    required String busLicense,
    required String? vehicleType,
  }) {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.person_rounded, color: brandNavy, size: 18.sp),
              SizedBox(width: 6.w),
              Text(
                isArabic ? 'بيانات السائق والمركبة' : 'Driver & Vehicle',
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w800,
                  color: brandDarkNavy,
                ),
              ),
            ],
          ),
          const Divider(height: 20, color: Color(0xFFF1F5F9)),
          if (!isTripStarted)
            Row(
              children: [
                Icon(Icons.info_outline_rounded, color: const Color(0xFF94A3B8), size: 16.sp),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    isArabic
                        ? 'ستظهر بيانات السائق والمركبة فور انطلاق الرحلة'
                        : 'Driver & vehicle details will appear once the trip starts',
                    style: TextStyle(fontSize: 11.5.sp, color: slate, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            )
          else
            IntrinsicHeight(
              child: Row(
                children: [
                  // Driver
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 48.r,
                          height: 48.r,
                          decoration: BoxDecoration(
                            color: brandNavy.withOpacity(0.08),
                            shape: BoxShape.circle,
                          ),
                          child: ClipOval(
                            child: driverAvatar != null && driverAvatar.isNotEmpty
                                ? Image.network(
                                    driverAvatar,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        Icon(Icons.person_rounded, color: brandNavy, size: 24.sp),
                                  )
                                : Icon(Icons.person_rounded, color: brandNavy, size: 24.sp),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                driverName != null && driverName.isNotEmpty
                                    ? driverName
                                    : (isArabic ? 'سائق بيب جو' : 'BeepGo Driver'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5.sp,
                                  fontWeight: FontWeight.w800,
                                  color: brandDarkNavy,
                                ),
                              ),
                              SizedBox(height: 3.h),
                              Row(
                                children: [
                                  Icon(Icons.verified_rounded, color: brandGold, size: 14.sp),
                                  SizedBox(width: 3.w),
                                  Flexible(
                                    child: Text(
                                      isArabic ? 'سائق معتمد' : 'Verified driver',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w600, color: slate),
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
                  Container(
                    width: 1,
                    margin: EdgeInsets.symmetric(horizontal: 10.w),
                    color: border,
                  ),
                  // Vehicle
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (vehicleType != null)
                                Text(
                                  vehicleType,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: brandDarkNavy),
                                ),
                              SizedBox(height: 4.h),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(8.r),
                                  border: Border.all(color: border),
                                ),
                                child: Text(
                                  busLicense.isNotEmpty ? busLicense : '-',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w900, color: brandDarkNavy),
                                ),
                              ),
                              SizedBox(height: 3.h),
                              Text(
                                isArabic ? 'رقم المركبة' : 'Plate number',
                                style: TextStyle(fontSize: 10.sp, color: slate, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 6.w),
                        Icon(Icons.airport_shuttle_rounded, color: brandNavy, size: 30.sp),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Stops from the customer's pickup to their drop-off: passed ones are ticked, the next
  /// one is highlighted, the drop-off is marked as theirs.
  Widget _buildRemainingStops({
    required bool isArabic,
    required String lang,
    required List<TripDetails> details,
    required int pickupIdx,
    required int dropoffIdx,
    VoidCallback? onViewFullRoute,
  }) {
    final rows = details.sublist(pickupIdx, dropoffIdx + 1);
    int nextIdx = rows.indexWhere((d) => !d.hasArrived && !d.isSkipped && !d.hasDeparted);
    if (nextIdx == 0 && rows.length > 1) nextIdx = 1; // on board: the pickup is behind
    final left = nextIdx == -1 ? 0 : rows.length - nextIdx;

    String timeOf(TripDetails d) {
      final raw = d.arrivedAt ?? d.plannedTimeStamp;
      if (raw == null || raw.trim().isEmpty) return '';
      return Tools.formatTimeLocalized(raw, lang);
    }

    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.alt_route_rounded, color: brandNavy, size: 18.sp),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  isArabic ? 'المحطات حتى وجهتك' : 'Stops to your destination',
                  style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w800, color: brandDarkNavy),
                ),
              ),
              if (left > 0)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                  decoration: BoxDecoration(
                    color: brandNavy,
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    isArabic
                        ? (left == 1 ? 'محطة واحدة متبقية' : '$left محطات متبقية')
                        : (left == 1 ? '1 stop left' : '$left stops left'),
                    style: TextStyle(fontSize: 10.5.sp, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
            ],
          ),
          SizedBox(height: 12.h),
          for (int i = 0; i < rows.length; i++)
            _remainingStopRow(
              name: rows[i].stop?.name ?? (isArabic ? 'محطة' : 'Stop'),
              time: timeOf(rows[i]),
              passed: i < (nextIdx == -1 ? rows.length : nextIdx),
              isNext: i == nextIdx,
              isPickup: i == 0,
              isDropoff: i == rows.length - 1,
              skipped: rows[i].isSkipped,
              isLast: i == rows.length - 1,
              isArabic: isArabic,
            ),
          if (onViewFullRoute != null) ...[
            SizedBox(height: 4.h),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: onViewFullRoute,
                icon: Icon(Icons.map_outlined, size: 16.sp, color: brandNavy),
                label: Text(
                  isArabic ? 'عرض المسار كامل' : 'View full route',
                  style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w800, color: brandNavy),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _remainingStopRow({
    required String name,
    required String time,
    required bool passed,
    required bool isNext,
    required bool isPickup,
    required bool isDropoff,
    required bool skipped,
    required bool isLast,
    required bool isArabic,
  }) {
    final Color dotColor = isDropoff
        ? brandGold
        : (isNext ? brandNavy : (passed ? successGreen : const Color(0xFFCBD5E1)));
    final String? tag = isDropoff
        ? (isArabic ? 'محطة نزولك' : 'Your drop-off')
        : (isPickup ? (isArabic ? 'ركبت من هنا' : 'You boarded here') : (isNext ? (isArabic ? 'التالية' : 'Next') : null));
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22.w,
            child: Column(
              children: [
                Container(
                  width: 14.r,
                  height: 14.r,
                  decoration: BoxDecoration(
                    color: passed && !isDropoff ? successGreen : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: dotColor, width: isNext || isDropoff ? 4 : 2),
                  ),
                  child: passed && !isDropoff
                      ? Icon(Icons.check_rounded, size: 9.r, color: Colors.white)
                      : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: EdgeInsets.symmetric(vertical: 2.h),
                      color: passed ? successGreen.withOpacity(0.5) : const Color(0xFFE2E8F0),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12.h),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: isNext || isDropoff ? FontWeight.w800 : FontWeight.w600,
                            color: passed && !isDropoff ? slate : brandDarkNavy,
                            decoration: skipped ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        if (tag != null)
                          Text(
                            tag,
                            style: TextStyle(
                              fontSize: 10.5.sp,
                              fontWeight: FontWeight.w700,
                              color: isDropoff ? const Color(0xFFD97706) : (isNext ? brandNavy : slate),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (time.isNotEmpty)
                    Text(
                      time,
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                        color: passed && !isDropoff ? slate : brandDarkNavy,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressSection({
    required bool isArabic,
    required int stage,
  }) {
    final steps = [
      isArabic ? 'في الطريق إليك' : 'On the way',
      isArabic ? 'عند محطتك' : 'At your stop',
      isArabic ? 'إلى وجهتك' : 'To destination',
      isArabic ? 'وصلت' : 'Arrived',
    ];

    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.route_rounded, color: brandNavy, size: 18.sp),
              SizedBox(width: 6.w),
              Text(
                isArabic ? 'التقدم الحالي' : 'Current Progress',
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w800,
                  color: brandDarkNavy,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(steps.length, (index) {
              final stepStage = index + 1;
              final isDone = stage > stepStage || (stage == TrackingStage.arrived && stepStage == TrackingStage.arrived);
              final isCurrent = stage == stepStage && stage != TrackingStage.arrived;
              final isReached = isDone || isCurrent;

              return Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 3,
                            color: index == 0
                                ? Colors.transparent
                                : (isReached ? brandGold : border),
                          ),
                        ),
                        Container(
                          width: 22.r,
                          height: 22.r,
                          decoration: BoxDecoration(
                            color: isDone ? brandGold : Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isReached ? brandGold : const Color(0xFFCBD5E1),
                              width: isCurrent ? 5 : 2,
                            ),
                            boxShadow: isCurrent
                                ? [
                                    BoxShadow(
                                      color: brandGold.withOpacity(0.35),
                                      blurRadius: 8,
                                      spreadRadius: 1,
                                    ),
                                  ]
                                : null,
                          ),
                          child: isDone
                              ? Icon(Icons.check_rounded, size: 13.sp, color: Colors.white)
                              : null,
                        ),
                        Expanded(
                          child: Container(
                            height: 3,
                            color: index == steps.length - 1
                                ? Colors.transparent
                                : (stage > stepStage ? brandGold : border),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 7.h),
                    Text(
                      steps[index],
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 10.5.sp,
                        height: 1.2,
                        fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                        color: isCurrent
                            ? brandDarkNavy
                            : (isReached ? const Color(0xFF334155) : const Color(0xFF94A3B8)),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
