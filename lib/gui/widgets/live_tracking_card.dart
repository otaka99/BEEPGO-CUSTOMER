import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fluttertoast/fluttertoast.dart';

class LiveTrackingCard extends StatelessWidget {
  final Reservation reservation;
  final bool isTripStarted;
  final double? busLat;
  final double? busLng;
  final VoidCallback? onViewFullRoute;
  final VoidCallback? onCallDriver;

  const LiveTrackingCard({
    super.key,
    required this.reservation,
    required this.isTripStarted,
    this.busLat,
    this.busLng,
    this.onViewFullRoute,
    this.onCallDriver,
  });

  static const Color brandNavy = Color(0xFF082C69);
  static const Color brandDarkNavy = Color(0xFF061B40);
  static const Color brandGold = Color(0xFFF5A114);

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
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
    final driverPhone = driver?.telNumber ?? driver?.driverData?.phoneNumber;
    final driverAvatar = driver?.avatar;

    // Bus real details
    final busLicense = bus?.license.trim() ?? '';
    final rawVehicleType = bus?.vehicleType?.trim();
    final vehicleType = (rawVehicleType != null && rawVehicleType.isNotEmpty) ? rawVehicleType : null;

    // Vehicle Color: display-only for this phase
    final vehicleColor = isArabic ? 'أبيض' : 'White';

    // Canonical planned pickup time with '~' (NO fake live minutes)
    final rawPickupTime = reservation.plannedStartTime ?? trip?.firstStopTime;
    final formattedPickupTime = (rawPickupTime != null && rawPickupTime.isNotEmpty)
        ? Tools.formatEstimatedTime(
            Tools.formatTimeLocalized(rawPickupTime, isArabic ? 'ar' : 'en'))
        : '--:--';

    // Next Stop: customer pickup stop if before boarding, or destination address
    final isBoarded = reservation.isBoarded;
    final nextStopName = isBoarded
        ? (reservation.destinationAddress ?? (isArabic ? 'محطة الوصول' : 'Drop-off Stop'))
        : (reservation.firstStop?.name ??
            reservation.startAddress ??
            (isArabic ? 'محطة الركوب' : 'Pickup Stop'));

    // Real remaining distance calculation if both bus GPS and stop GPS exist
    double? realDistanceKm;
    if (busLat != null && busLng != null && (busLat != 0 || busLng != 0)) {
      final targetStop = isBoarded ? null : reservation.firstStop;
      final targetLat = targetStop?.lat != null ? double.tryParse(targetStop!.lat.toString()) : reservation.endPointLatitude;
      final targetLng = targetStop?.lng != null ? double.tryParse(targetStop!.lng.toString()) : reservation.endPointLongitude;
      if (targetLat != null && targetLng != null && (targetLat != 0 || targetLng != 0)) {
        realDistanceKm = Tools.calculateDistance(busLat, busLng, targetLat, targetLng);
      }
    }

    final customerPickupStopId = reservation.firstStop?.id ?? (reservation.startStopId != null ? int.tryParse(reservation.startStopId.toString()) : null);

    // Precise check: Driver has arrived at the CUSTOMER'S specific pickup stop
    bool hasDriverArrivedAtPickup = false;
    if (customerPickupStopId != null && trip?.plannedTripDetail != null && trip!.plannedTripDetail!.isNotEmpty) {
      for (var d in trip.plannedTripDetail!) {
        if (d.stopId == customerPickupStopId) {
          if (d.actualTimestamp != null && d.actualTimestamp!.trim().isNotEmpty) {
            hasDriverArrivedAtPickup = true;
          }
          break;
        }
      }
    }
    // Geofence fallback: distance to customer pickup stop <= 100 meters (0.1 km)
    if (!hasDriverArrivedAtPickup && !isBoarded && realDistanceKm != null && realDistanceKm <= 0.1) {
      hasDriverArrivedAtPickup = true;
    }

    // Authoritative 3-stage customer tracking timeline:
    // 1: منتظر (Waiting - trip not started yet)
    // 2: في الطريق (On the way - trip started, driver en route to customer pickup)
    // 3: وصلت (Arrived - driver reached customer's specific pickup stop or customer boarded)
    int currentStage = 1;
    if (isTripStarted) {
      if (hasDriverArrivedAtPickup || isBoarded || reservation.rideStatus == 3) {
        currentStage = 3;
      } else {
        currentStage = 2;
      }
    }

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: brandNavy.withOpacity(0.08),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ─── 1) TRIP SUMMARY ROW ──────────────────────────────────────────
          _buildTripSummaryHeader(isArabic, isBoarded, hasDriverArrivedAtPickup),
          SizedBox(height: 12.h),
          _buildInfoCardsRow(
            isArabic: isArabic,
            formattedPickupTime: formattedPickupTime,
            nextStopName: nextStopName,
            realDistanceKm: realDistanceKm,
          ),
          SizedBox(height: 14.h),

          // ─── 2) DRIVER & VEHICLE SECTION ──────────────────────────────────
          _buildDriverVehicleSection(
            context: context,
            isArabic: isArabic,
            driverName: driverName,
            driverPhone: driverPhone,
            driverAvatar: driverAvatar,
            busLicense: busLicense,
            vehicleType: vehicleType,
            vehicleColor: vehicleColor,
          ),
          SizedBox(height: 14.h),

          // ─── 3) PROGRESS SECTION ──────────────────────────────────────────
          _buildProgressSection(isArabic: isArabic, currentStage: currentStage),
          SizedBox(height: 14.h),

          // ─── 4) ACTION BUTTONS ────────────────────────────────────────────
          _buildActionButtons(
            context: context,
            isArabic: isArabic,
            driverPhone: driverPhone,
          ),
        ],
      ),
    );
  }

  // ─── Sub-widgets ──────────────────────────────────────────────────────────

  Widget _buildTripSummaryHeader(bool isArabic, bool isBoarded, bool hasArrivedAtPickup) {
    Color badgeBg;
    Color badgeBorder;
    Color badgeText;
    IconData badgeIcon;
    String badgeLabel;

    if (!isTripStarted) {
      badgeBg = const Color(0xFFF1F5F9);
      badgeBorder = const Color(0xFFE2E8F0);
      badgeText = const Color(0xFF475569);
      badgeIcon = Icons.access_time_rounded;
      badgeLabel = isArabic ? 'الرحلة لم تبدأ بعد (منتظر)' : 'Trip not started yet (Waiting)';
    } else if (isBoarded) {
      badgeBg = const Color(0xFFE6F7F1);
      badgeBorder = const Color(0xFFC3EEDB);
      badgeText = AppTheme.success;
      badgeIcon = Icons.check_circle_rounded;
      badgeLabel = isArabic ? 'تم صعودك إلى الرحلة' : 'Boarded';
    } else if (hasArrivedAtPickup) {
      badgeBg = const Color(0xFFE6F7F1);
      badgeBorder = const Color(0xFFC3EEDB);
      badgeText = AppTheme.success;
      badgeIcon = Icons.place_rounded;
      badgeLabel = isArabic ? 'وصلت الحافلة إلى محطتك' : 'Bus arrived at your stop';
    } else {
      badgeBg = const Color(0xFFFEF3C7);
      badgeBorder = const Color(0xFFFDE68A);
      badgeText = const Color(0xFFB45309);
      badgeIcon = Icons.directions_bus_rounded;
      badgeLabel = isArabic ? 'في الطريق إليك' : 'On the way';
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(color: badgeBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isTripStarted && !isBoarded) ...[
                Container(
                  width: 8.r,
                  height: 8.r,
                  decoration: const BoxDecoration(
                    color: brandGold,
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: 6.w),
              ] else ...[
                Icon(badgeIcon, size: 14.sp, color: badgeText),
                SizedBox(width: 5.w),
              ],
              Text(
                badgeLabel,
                style: TextStyle(
                  color: badgeText,
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        Text(
          isArabic ? 'تتبع مباشر' : 'Live Tracking',
          style: TextStyle(
            color: const Color(0xFF94A3B8),
            fontSize: 11.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCardsRow({
    required bool isArabic,
    required String formattedPickupTime,
    required String nextStopName,
    required double? realDistanceKm,
  }) {
    return Row(
      children: [
        // Expected Arrival Box
        Expanded(
          flex: 4,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: const Color(0xFFDBEAFE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.schedule_rounded, size: 13.sp, color: brandNavy),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: Text(
                        isArabic ? 'موعد الوصول المتوقع' : 'Expected Arrival',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFF64748B),
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 3.h),
                Text(
                  formattedPickupTime,
                  style: TextStyle(
                    color: brandNavy,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(width: 8.w),

        // Next Stop Box
        Expanded(
          flex: 5,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.place_rounded, size: 13.sp, color: brandGold),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: Text(
                        isArabic ? 'المحطة القادمة' : 'Next Stop',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFF64748B),
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 3.h),
                Text(
                  nextStopName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: brandDarkNavy,
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Remaining Distance (ONLY if real GPS distance is available)
        if (realDistanceKm != null) ...[
          SizedBox(width: 8.w),
          Expanded(
            flex: 3,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.straighten_rounded, size: 12.sp, color: brandNavy),
                      SizedBox(width: 3.w),
                      Expanded(
                        child: Text(
                          isArabic ? 'المسافة' : 'Distance',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: const Color(0xFF64748B),
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    '${realDistanceKm.toStringAsFixed(1)} ${isArabic ? "كم" : "km"}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: brandDarkNavy,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDriverVehicleSection({
    required BuildContext context,
    required bool isArabic,
    required String? driverName,
    required String? driverPhone,
    required String? driverAvatar,
    required String busLicense,
    required String? vehicleType,
    required String vehicleColor,
  }) {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title
          Row(
            children: [
              Icon(Icons.badge_outlined, color: brandNavy, size: 16.sp),
              SizedBox(width: 6.w),
              Text(
                isArabic ? 'بيانات السائق والمركبة' : 'Driver & Vehicle Details',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w800,
                  color: brandNavy,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),

          // If trip has not started: show subtle placeholder note
          if (!isTripStarted) ...[
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: const Color(0xFF94A3B8),
                    size: 16.sp,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'ستظهر بيانات السائق والمركبة فور انطلاق الرحلة'
                          : 'Driver & vehicle details will appear once the trip starts',
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            // Trip Started: show real Driver + Vehicle Details
            Container(
              padding: EdgeInsets.all(10.r),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  // Row A: Driver Info
                  Row(
                    children: [
                      Container(
                        width: 36.r,
                        height: 36.r,
                        decoration: BoxDecoration(
                          color: brandNavy.withOpacity(0.08),
                          shape: BoxShape.circle,
                        ),
                        child: driverAvatar != null && driverAvatar.isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(18.r),
                                child: CachedNetworkImage(
                                  imageUrl: driverAvatar,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => Icon(
                                    Icons.person_rounded,
                                    color: brandNavy,
                                    size: 20.sp,
                                  ),
                                ),
                              )
                            : Icon(
                                Icons.person_rounded,
                                color: brandNavy,
                                size: 20.sp,
                              ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              driverName != null && driverName.isNotEmpty
                                  ? driverName
                                  : (isArabic ? 'سائق بيپ جو' : 'BeepGo Driver'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w700,
                                color: brandDarkNavy,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Row(
                              children: [
                                Icon(Icons.star_rounded,
                                    color: brandGold, size: 14.sp),
                                SizedBox(width: 3.w),
                                Text(
                                  isArabic ? 'سائق معتمد' : 'Verified Driver',
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Call button if phone exists
                      if (driverPhone != null && driverPhone.trim().isNotEmpty)
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _callPhone(driverPhone),
                            borderRadius: BorderRadius.circular(8.r),
                            child: Container(
                              padding: EdgeInsets.all(8.r),
                              decoration: BoxDecoration(
                                color: brandNavy.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Icon(
                                Icons.phone_rounded,
                                color: brandNavy,
                                size: 18.sp,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),

                  // Row B: Vehicle Grid (Plate, Type [if available], Color)
                  Row(
                    children: [
                      // Vehicle Plate
                      Expanded(
                        child: _buildVehicleField(
                          caption: isArabic ? 'رقم اللوحة' : 'Plate Number',
                          value: busLicense.isNotEmpty ? busLicense : '-',
                          icon: Icons.confirmation_number_outlined,
                        ),
                      ),
                      if (vehicleType != null) ...[
                        Container(
                          width: 1.w,
                          height: 24.h,
                          color: const Color(0xFFE2E8F0),
                        ),
                        // Vehicle Type
                        Expanded(
                          child: _buildVehicleField(
                            caption: isArabic ? 'نوع المركبة' : 'Vehicle Type',
                            value: vehicleType,
                            icon: Icons.directions_bus_outlined,
                          ),
                        ),
                      ],
                      Container(
                        width: 1.w,
                        height: 24.h,
                        color: const Color(0xFFE2E8F0),
                      ),
                      // Vehicle Color (Display-only fixed to أبيض / White)
                      Expanded(
                        child: _buildVehicleField(
                          caption: isArabic ? 'لون المركبة' : 'Vehicle Color',
                          value: vehicleColor,
                          icon: Icons.palette_outlined,
                          colorDot: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVehicleField({
    required String caption,
    required String value,
    required IconData icon,
    Color? colorDot,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            caption,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.sp,
              color: const Color(0xFF64748B),
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 3.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (colorDot != null) ...[
                Container(
                  width: 9.r,
                  height: 9.r,
                  decoration: BoxDecoration(
                    color: colorDot,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF94A3B8), width: 1),
                  ),
                ),
                SizedBox(width: 4.w),
              ],
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w800,
                    color: brandDarkNavy,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgressSection({
    required bool isArabic,
    required int currentStage,
  }) {
    final stages = [
      isArabic ? 'منتظر' : 'Waiting',
      isArabic ? 'في الطريق' : 'On the way',
      isArabic ? 'وصلت' : 'Arrived',
    ];

    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.timeline_rounded, color: brandNavy, size: 16.sp),
              SizedBox(width: 6.w),
              Text(
                isArabic ? 'التقدم الحالي' : 'Current Progress',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w800,
                  color: brandNavy,
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),

          // Stepper bar
          Row(
            children: List.generate(stages.length, (index) {
              final stepNumber = index + 1;
              final isReached = currentStage >= stepNumber;
              final isCurrent = currentStage == stepNumber;

              return Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        // Left line
                        Expanded(
                          child: Container(
                            height: 3.h,
                            color: index == 0
                                ? Colors.transparent
                                : (currentStage >= stepNumber
                                    ? brandGold
                                    : const Color(0xFFE2E8F0)),
                          ),
                        ),
                        // Dot
                        Container(
                          width: isCurrent ? 20.r : 16.r,
                          height: isCurrent ? 20.r : 16.r,
                          decoration: BoxDecoration(
                            color: isReached ? brandGold : const Color(0xFFE2E8F0),
                            shape: BoxShape.circle,
                            border: isCurrent
                                ? Border.all(color: Colors.white, width: 2)
                                : null,
                            boxShadow: isCurrent
                                ? [
                                    BoxShadow(
                                      color: brandGold.withOpacity(0.4),
                                      blurRadius: 6,
                                      spreadRadius: 1,
                                    ),
                                  ]
                                : null,
                          ),
                          child: isReached
                              ? Icon(
                                  Icons.check,
                                  size: 11.sp,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                        // Right line
                        Expanded(
                          child: Container(
                            height: 3.h,
                            color: index == stages.length - 1
                                ? Colors.transparent
                                : (currentStage > stepNumber
                                    ? brandGold
                                    : const Color(0xFFE2E8F0)),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      stages[index],
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5.sp,
                        fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                        color: isCurrent
                            ? brandNavy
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

  Widget _buildActionButtons({
    required BuildContext context,
    required bool isArabic,
    required String? driverPhone,
  }) {
    final hasValidPhone = driverPhone != null && driverPhone.trim().isNotEmpty && isTripStarted;

    return Row(
      children: [
        // View Full Route Button
        Expanded(
          child: SizedBox(
            height: 44.h,
            child: ElevatedButton.icon(
              onPressed: onViewFullRoute,
              style: ElevatedButton.styleFrom(
                backgroundColor: brandGold,
                foregroundColor: brandDarkNavy,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              icon: Icon(Icons.map_rounded, size: 18.sp, color: brandDarkNavy),
              label: Text(
                isArabic ? 'عرض المسار' : 'Full Route',
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w800,
                  color: brandDarkNavy,
                ),
              ),
            ),
          ),
        ),

        // Call Driver Button
        if (hasValidPhone) ...[
          SizedBox(width: 10.w),
          SizedBox(
            height: 44.h,
            width: 48.w,
            child: ElevatedButton(
              onPressed: () => _callPhone(driverPhone),
              style: ElevatedButton.styleFrom(
                backgroundColor: brandNavy,
                foregroundColor: Colors.white,
                padding: EdgeInsets.zero,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              child: Icon(Icons.phone_rounded, size: 20.sp, color: Colors.white),
            ),
          ),
        ],
      ],
    );
  }

  static void _callPhone(String? number) {
    if (number != null && number.trim().isNotEmpty) {
      final clean = number.trim().replaceAll(' ', '');
      final uri = Uri.parse('tel:$clean');
      launchUrl(uri);
    } else {
      Fluttertoast.showToast(
        msg: 'Phone number not available',
        backgroundColor: brandNavy,
        textColor: Colors.white,
      );
    }
  }
}
