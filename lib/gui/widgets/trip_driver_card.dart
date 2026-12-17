import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../model/reservation.dart';
import '../../utils/app_theme.dart';
import '../../utils/config.dart';

/// Driver & vehicle details of a trip, shown only once the driver has started it.
/// The call button is offered only while the trip is running.
class TripDriverInfo {
  final String name;
  final String? avatarUrl;
  final String? phone;
  final String? vehicleType;
  final String plate;
  final bool isLive;

  const TripDriverInfo({
    required this.name,
    required this.avatarUrl,
    required this.phone,
    required this.vehicleType,
    required this.plate,
    required this.isLive,
  });

  /// null until the trip has started (or when there is nothing to show).
  static TripDriverInfo? of(Reservation res, {required bool isArabic}) {
    final trip = res.trip;
    if (trip == null) return null;
    final started = (trip.startedAt?.isNotEmpty ?? false) || (trip.movementStartedAt?.isNotEmpty ?? false);
    if (!started) return null;
    final isLive = trip.endedAt == null || trip.endedAt!.isEmpty;

    final driver = trip.driver;
    var name = driver?.name?.trim() ?? '';
    if (name.isEmpty) {
      final first = driver?.driverData?.firstName?.trim() ?? '';
      final last = driver?.driverData?.lastName?.trim() ?? '';
      name = '$first $last'.trim();
    }
    final plate = trip.bus?.license.trim() ?? '';
    if (name.isEmpty && plate.isEmpty) return null;

    var phone = driver?.telNumber?.trim();
    if (phone == null || phone.isEmpty) phone = driver?.driverData?.phoneNumber?.trim();
    if (phone != null && phone.isEmpty) phone = null;

    final typeAr = trip.bus?.vehicleType?.trim();
    final typeEn = trip.bus?.vehicleTypeEn?.trim();
    String? vehicleType = isArabic ? typeAr : (typeEn?.isNotEmpty == true ? typeEn : typeAr);
    if (vehicleType != null && vehicleType.isEmpty) vehicleType = null;

    final avatar = Config.buildAvatarUrl(driver?.avatar);

    return TripDriverInfo(
      name: name.isNotEmpty ? name : (isArabic ? 'سائق بيب جو' : 'BeepGo driver'),
      avatarUrl: avatar.isNotEmpty ? avatar : null,
      phone: isLive ? phone : null,
      vehicleType: vehicleType,
      plate: plate,
      isLive: isLive,
    );
  }

  Future<void> call() async {
    if (phone == null) return;
    await launchUrl(Uri(scheme: 'tel', path: phone));
  }
}

class TripDriverCard extends StatelessWidget {
  final Reservation reservation;

  /// One-line version for the home trip card.
  final bool compact;

  const TripDriverCard({super.key, required this.reservation, this.compact = false});

  static const Color _navy = AppTheme.primary;
  static const Color _gold = AppTheme.colorSecondary;
  static const Color _text = AppTheme.darkGrey;
  static const Color _slate = AppTheme.normalGrey;
  static const Color _border = AppTheme.lightGrey;

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final info = TripDriverInfo.of(reservation, isArabic: isArabic);
    if (info == null) return const SizedBox.shrink();
    return compact ? _buildCompact(info, isArabic) : _buildFull(info, isArabic);
  }

  Widget _avatar(TripDriverInfo info, double size) {
    final fallback = Icon(Icons.person_rounded, color: _navy, size: size * 0.55);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: _navy.withOpacity(0.08),
        shape: BoxShape.circle,
        border: Border.all(color: _gold.withOpacity(0.6), width: 1.5),
      ),
      child: ClipOval(
        child: info.avatarUrl != null
            ? Image.network(info.avatarUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback)
            : fallback,
      ),
    );
  }

  Widget _plate(String plate, {double fontSize = 13}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: _navy, width: 1.4),
      ),
      child: Text(
        plate,
        maxLines: 1,
        style: TextStyle(fontSize: fontSize.sp, fontWeight: FontWeight.w900, color: _navy, letterSpacing: 0.5),
      ),
    );
  }

  Widget _callButton(TripDriverInfo info, double size) {
    return Material(
      color: _gold,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: info.call,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(Icons.call_rounded, color: Colors.white, size: size * 0.5),
        ),
      ),
    );
  }

  Widget _buildFull(TripDriverInfo info, bool isArabic) {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(6.r),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [AppTheme.lightPrimary, _navy]),
                  borderRadius: BorderRadius.circular(9.r),
                ),
                child: Icon(Icons.badge_rounded, color: _gold, size: 15.sp),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  isArabic ? 'السائق والمركبة' : 'Driver & vehicle',
                  style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: _text),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              _avatar(info, 46.r),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: _text),
                    ),
                    SizedBox(height: 2.h),
                    Row(
                      children: [
                        Icon(Icons.verified_rounded, color: _gold, size: 13.sp),
                        SizedBox(width: 3.w),
                        Flexible(
                          child: Text(
                            isArabic ? 'سائق معتمد' : 'Verified driver',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w600, color: _slate),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (info.phone != null) ...[
                SizedBox(width: 8.w),
                Column(
                  children: [
                    _callButton(info, 40.r),
                    SizedBox(height: 3.h),
                    Text(
                      isArabic ? 'اتصال' : 'Call',
                      style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.w700, color: _navy),
                    ),
                  ],
                ),
              ],
            ],
          ),
          if (info.plate.isNotEmpty || info.vehicleType != null) ...[
            Padding(
              padding: EdgeInsets.symmetric(vertical: 12.h),
              child: const Divider(height: 1, color: AppTheme.veryLightGrey),
            ),
            Row(
              children: [
                Container(
                  width: 34.r,
                  height: 34.r,
                  decoration: BoxDecoration(
                    color: _navy.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(9.r),
                  ),
                  child: Icon(Icons.airport_shuttle_rounded, color: _navy, size: 18.sp),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isArabic ? 'المركبة' : 'Vehicle',
                        style: TextStyle(fontSize: 10.5.sp, fontWeight: FontWeight.w600, color: _slate),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        info.vehicleType ?? (isArabic ? 'حافلة بيب جو' : 'BeepGo shuttle'),
                        maxLines: 2,
                        style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w700, color: _text),
                      ),
                    ],
                  ),
                ),
                if (info.plate.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        isArabic ? 'رقم اللوحة' : 'Plate',
                        style: TextStyle(fontSize: 10.5.sp, fontWeight: FontWeight.w600, color: _slate),
                      ),
                      SizedBox(height: 3.h),
                      _plate(info.plate),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompact(TripDriverInfo info, bool isArabic) {
    final subtitle = info.vehicleType;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          _avatar(info, 34.r),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  info.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w800, color: _text),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5.sp, fontWeight: FontWeight.w600, color: _slate),
                  ),
              ],
            ),
          ),
          if (info.plate.isNotEmpty) ...[
            SizedBox(width: 6.w),
            _plate(info.plate, fontSize: 11.5),
          ],
          if (info.phone != null) ...[
            SizedBox(width: 8.w),
            _callButton(info, 34.r),
          ],
        ],
      ),
    );
  }
}
