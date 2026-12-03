import 'dart:async';
import 'dart:math';

import '../../main.dart';
import '../../utils/tools.dart';
import 'package:beepgo_customer/gui/screens/set_start_end_time_for_trip_screen.dart';
import 'package:beepgo_customer/gui/widgets/my_interstitial_ad.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:unicons/unicons.dart';

import '../../connection/utils.dart';
import '../../model/place.dart';
import '../../model/stop.dart';
import '../../model/reservation.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';
import '../widgets/no_animation_page_route.dart';
import 'set_location_on_map_screen.dart';
import 'package:beepgo_customer/gui/widgets/driver_rating_bottom_sheet.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'track_bus_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'subscription_discovery_screen.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:flutter/foundation.dart';
import 'package:beepgo_customer/gui/screens/shuttle_discovery_screen.dart';

class ClampedBoxShadow extends BoxShadow {
  const ClampedBoxShadow({
    Color color = const Color(0xFF000000),
    Offset offset = Offset.zero,
    double blurRadius = 0.0,
    double spreadRadius = 0.0,
    BlurStyle blurStyle = BlurStyle.normal,
  }) : super(
          color: color,
          offset: offset,
          blurRadius: blurRadius,
          spreadRadius: spreadRadius,
          blurStyle: blurStyle,
        );

  @override
  BoxShadow scale(double factor) {
    return ClampedBoxShadow(
      color: color,
      offset: offset * factor,
      blurRadius: (blurRadius * factor).clamp(0.0, double.infinity).toDouble(),
      spreadRadius: spreadRadius * factor,
      blurStyle: blurStyle,
    );
  }
}

// BeepGo brand constants — convenience aliases
const _navy = AppTheme.primary;          // #082C69
const _gold = AppTheme.colorSecondary;   // #F5A114
const _bg = AppTheme.backgroundColor;   // #F7F8FC
const _neutral = AppTheme.normalGrey;    // #64748B
const _txtPrimary = AppTheme.darkGrey;  // #081A38

class HomeTab extends StatefulWidget {
  const HomeTab({Key? key}) : super(key: key);
  @override
  HomeTabState createState() => HomeTabState();
}

class HomeTabState extends State<HomeTab> with WidgetsBindingObserver {
  final _refreshKey = GlobalKey<RefreshIndicatorState>();
  ThisApplicationViewModel thisApplicationModel =
      serviceLocator<ThisApplicationViewModel>();

  Position? currentGPSLocation;
  bool? locationServiceStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MyInterstitialAd.createInterstitialAd();
    checkLocationService(context).then((LocationServicesStatus value) {
      locationServiceStatus = value == LocationServicesStatus.enabled;
      if (locationServiceStatus != null && locationServiceStatus!) {
        getLocation().then((value) {
          currentGPSLocation = value;
        });
      }
    });
    if (thisApplicationModel.isLoggedIn != true) {
      thisApplicationModel.clearAllUserData();
    } else {
      thisApplicationModel.getReservationsEndpoint();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (thisApplicationModel.routes.isEmpty) {
        thisApplicationModel.getRoutesEndpoint();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      if (thisApplicationModel.isLoggedIn == true) {
        thisApplicationModel.getReservationsEndpoint();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
    MyInterstitialAd.dispose();
  }

  void _setData(ThisApplicationViewModel m) {
    m.getFavoritesEndpoint();
    m.getReservationsEndpoint();
    m.getPaymentsEndpoint();
    m.getNotificationsEndpoint();
    m.getRoutesEndpoint();
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        _checkAutoRatingPrompt(m);
      }
    });
  }

  void _checkAutoRatingPrompt(ThisApplicationViewModel m) async {
    if (!mounted || m.isAutoPromptActive || m.pastReservations.isEmpty) return;

    Reservation candidate = Reservation(id: -1);
    for (var r in m.pastReservations) {
      if (!m.dismissedRatingPrompts.contains(r.id)) {
        candidate = r;
        break;
      }
    }

    if (candidate.id == -1) return;

    final status = await m.fetchDriverRatingStatus(candidate.id);
    if (!mounted) return;

    if (status != null && status.canRate && !status.alreadyRated && !m.isAutoPromptActive) {
      DriverRatingBottomSheet.show(context, candidate);
    }
  }

  Future<void> _refreshData(ThisApplicationViewModel m) =>
      Future(() => _setData(m));

  // ─── helpers ────────────────────────────────────────────────────────────────

  Future<void> startSearch() async {
    Place? startPlace;
    Place? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            const SetLocationOnMapScreen(action: "SetAddress"),
      ),
    );
    if (result != null) {
      if (currentGPSLocation != null) {
        startPlace = Place(
          address:
              translation(context)?.currentLocation ?? "Current location",
          latitude: currentGPSLocation?.latitude,
          longitude: currentGPSLocation?.longitude,
        );
      }
      if (context.mounted) {
        _pushNoAnim(
          SetStartEndTimeForTripScreen(
            startPlace: startPlace,
            destinationPlace: result,
          ),
        );
      }
    }
  }

  void _pushNoAnim(Widget page) {
    Navigator.push(
      context,
      NoAnimationPageRoute(builder: (_) => page),
    );
  }

  bool _isLoadingDialogShowing = false;

  void _showLoadingDialog(BuildContext context) {
    _isLoadingDialogShowing = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: AppTheme.primary),
      ),
    ).then((_) {
      _isLoadingDialogShowing = false;
    });
  }

  void _hideLoadingDialog(BuildContext context) {
    if (_isLoadingDialogShowing) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  // _bookRouteTrip is replaced by the shared helper bookRouteFromRouteInfo

  // ─── Sections ──────────────────────────────────────────────────────────────

  Widget _buildUpcomingSection(ThisApplicationViewModel m) {
    if (m.isLoggedIn != true) return const SizedBox.shrink();
    final nextReservation = m.getNearestUpcomingReservation();
    if (nextReservation == null) return const SizedBox.shrink();

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 6.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isArabic ? "رحلتك القادمة" : "Upcoming Trip",
                style: TextStyle(
                  fontSize: 17.sp,
                  fontWeight: FontWeight.w800,
                  color: _txtPrimary,
                ),
              ),
              TextButton(
                onPressed: () => MyHomePage.homeKey.currentState?.setIndex(2),
                child: Text(
                  translation(context)?.viewAll ?? (isArabic ? 'عرض الكل' : 'View All'),
                  style: TextStyle(
                    color: _navy,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          _UpcomingTripCard(
            reservation: nextReservation,
            onReturnedFromTracking: () => _refreshData(m),
          ),
        ],
      ),
    );
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, m, _) {
        return RefreshIndicator(
          key: _refreshKey,
          color: _navy,
          onRefresh: () => _refreshData(m),
          child: Container(
            color: _bg,
            child: SafeArea(
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const BeepGoAppHeader(showGreeting: true),
                  ShuttleServiceCard(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ShuttleDiscoveryScreen()),
                      );
                    },
                  ),
                  _buildUpcomingSection(m),
                  const DestinationSlider(),
                  const SecondaryPromoSlider(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─── ShuttleServiceCard Widget ─────────────────────────────────────────────

class ShuttleServiceCard extends StatelessWidget {
  final VoidCallback onTap;

  const ShuttleServiceCard({
    super.key,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final badgeText = isRtl ? 'مريح • آمن • في مواعيده' : 'Comfortable • Safe • On Time';
    final titleText = isRtl ? 'احجز رحلتك بالشاتل' : 'Book Your Shuttle Ride';
    final subtitleText = isRtl
        ? 'تنقل بسهولة داخل القاهرة والمناطق المجاورة'
        : 'Travel easily across Cairo and nearby areas';
    final ctaText = isRtl ? 'احجز الآن' : 'Book Now';

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 6.h),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24.r),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF082C69).withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24.r),
          child: Stack(
            children: [
              // 1. Large Shuttle/Bus Visual (Positioned opposite to text)
              Positioned(
                top: 4.h,
                bottom: 4.h,
                right: isRtl ? null : 0,
                left: isRtl ? 0 : null,
                width: 185.w,
                child: Image.asset(
                  isRtl
                      ? 'assets/images/shuttle_hero_bus_left.png'
                      : 'assets/images/shuttle_hero_bus.png',
                  fit: BoxFit.contain,
                  alignment: isRtl ? Alignment.centerLeft : Alignment.centerRight,
                ),
              ),

              // 2. Text Content & CTA Layout
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                child: Row(
                  children: [
                    Expanded(
                      flex: 58,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Top Badge (Pill shape with soft light blue and shield icon)
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEBF2FA),
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  color: const Color(0xFFF5A114),
                                  size: 13.sp,
                                ),
                                SizedBox(width: 5.w),
                                Flexible(
                                  child: Text(
                                    badgeText,
                                    style: TextStyle(
                                      color: const Color(0xFF082C69),
                                      fontSize: 10.5.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 10.h),

                          // Main Title
                          Text(
                            titleText,
                            style: TextStyle(
                              color: const Color(0xFF082C69),
                              fontSize: 18.5.sp,
                              fontWeight: FontWeight.w900,
                              height: 1.2,
                            ),
                          ),
                          SizedBox(height: 6.h),

                          // Subtitle
                          Text(
                            subtitleText,
                            style: TextStyle(
                              color: const Color(0xFF64748B),
                              fontSize: 11.5.sp,
                              fontWeight: FontWeight.w500,
                              height: 1.35,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 14.h),

                          // Large Clean CTA Button
                          GestureDetector(
                            onTap: onTap,
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                              decoration: BoxDecoration(
                                color: const Color(0xFF082C69),
                                borderRadius: BorderRadius.circular(30.r),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF082C69).withValues(alpha: 0.25),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 26.r,
                                    height: 26.r,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      isRtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                                      color: const Color(0xFF082C69),
                                      size: 16.sp,
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  Text(
                                    ctaText,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Expanded(
                      flex: 42,
                      child: SizedBox.shrink(),
                    ),
                  ],
                ),
              ),

              // Full-card tap target
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24.r),
                    onTap: onTap,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── UpcomingTripCard Widget ────────────────────────────────────────────────

class _UpcomingTripCard extends StatefulWidget {
  final Reservation reservation;
  final VoidCallback? onReturnedFromTracking;

  const _UpcomingTripCard({
    Key? key,
    required this.reservation,
    this.onReturnedFromTracking,
  }) : super(key: key);

  @override
  State<_UpcomingTripCard> createState() => _UpcomingTripCardState();
}

class _UpcomingTripCardState extends State<_UpcomingTripCard> {
  Timer? _timer;
  Duration? _timeLeft;
  bool _isTripStarted = false;
  Reservation? _authoritativeReservation;
  bool _isFetchingAuthoritative = false;

  @override
  void initState() {
    super.initState();
    _updateState();
    if (_isTripStarted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fetchAuthoritativeDetails();
      });
    }
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant _UpcomingTripCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final idChanged = oldWidget.reservation.id != widget.reservation.id;
    final resRefChanged = oldWidget.reservation != widget.reservation;
    if (idChanged) {
      _authoritativeReservation = null;
    }

    final wasStarted = _isTripStarted;
    _updateState();

    // Fetch authoritative reservation details if:
    // 1) Reservation ID changed and trip is started
    // 2) Trip just transitioned from not-started to started
    // 3) Trip is started but authoritative details have not been fetched yet
    // 4) Reservation object updated (e.g. from pull-to-refresh) while trip is started
    if ((idChanged && _isTripStarted) ||
        (!wasStarted && _isTripStarted) ||
        (_isTripStarted && _authoritativeReservation == null) ||
        (resRefChanged && _isTripStarted)) {
      _fetchAuthoritativeDetails();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (!mounted) return;

      setState(() {
        _updateState();
      });

      // Safe low-frequency polling while trip has NOT started.
      // Once trip start is detected, this ceases completely.
      if (!_isTripStarted) {
        _checkIfTripStarted();
      }
    });
  }

  Future<void> _checkIfTripStarted() async {
    if (_isFetchingAuthoritative || _isTripStarted) return;
    final resId = widget.reservation.id;

    try {
      final appModel = Provider.of<ThisApplicationViewModel>(context, listen: false);
      final token = appModel.apiToken;
      if (token == null || token.isEmpty) return;

      _isFetchingAuthoritative = true;
      final authoritative = await AllApis().getReservationDetails(token, resId);
      if (!mounted || widget.reservation.id != resId) return;

      final trip = authoritative.trip;
      final bool nowStarted = trip?.startedAt != null || trip?.movementStartedAt != null;

      if (nowStarted) {
        // Driver pressed Start!
        // Hydrate authoritative reservation details (plannedTrip.driver, plannedTrip.bus)
        // and reveal Driver + Bus. Polling immediately stops because _isTripStarted is now true.
        setState(() {
          _authoritativeReservation = authoritative;
          _isTripStarted = true;
          _isFetchingAuthoritative = false;
        });
      } else {
        // Not started yet: keep driver/bus hidden
        _isFetchingAuthoritative = false;
      }
    } catch (e) {
      if (kDebugMode) {
        print('[UpcomingTripCard] Check trip start error: $e');
      }
      if (mounted) {
        setState(() {
          _isFetchingAuthoritative = false;
        });
      }
    }
  }

  Future<void> _fetchAuthoritativeDetails() async {
    if (_isFetchingAuthoritative) return;
    final resId = widget.reservation.id;

    try {
      final appModel = Provider.of<ThisApplicationViewModel>(context, listen: false);
      final token = appModel.apiToken;
      if (token == null || token.isEmpty) return;

      _isFetchingAuthoritative = true;
      final authoritative = await AllApis().getReservationDetails(token, resId);
      if (mounted && widget.reservation.id == resId) {
        setState(() {
          _authoritativeReservation = authoritative;
          _isFetchingAuthoritative = false;
        });
      }
    } catch (e) {
      if (kDebugMode) {
        print('[UpcomingTripCard] Error fetching authoritative reservation: $e');
      }
      if (mounted) {
        setState(() {
          _isFetchingAuthoritative = false;
        });
      }
    }
  }

  DateTime? _getOriginStartDateTime() {
    final trip = _authoritativeReservation?.trip ?? widget.reservation.trip;
    final dateStr = trip?.plannedDate ?? widget.reservation.reservationDate;
    final timeStr = widget.reservation.plannedStartTime ?? _authoritativeReservation?.plannedStartTime ?? trip?.firstStopTime;

    if (dateStr == null || timeStr == null) return null;
    try {
      final cleanDate = dateStr.trim().length >= 10 ? dateStr.trim().substring(0, 10) : dateStr.trim();
      return DateTime.tryParse('$cleanDate ${timeStr.trim()}');
    } catch (_) {
      return null;
    }
  }

  void _updateState() {
    final trip = _authoritativeReservation?.trip ?? widget.reservation.trip;
    final rideStatus = _authoritativeReservation?.rideStatus ?? widget.reservation.rideStatus ?? 0;
    final bool isEnded = trip?.endedAt != null || rideStatus >= 2;
    // Canonical PlannedTrip start fields ONLY when trip has not ended/cancelled
    _isTripStarted = !isEnded && (trip?.startedAt != null || trip?.movementStartedAt != null);

    final startDateTime = _getOriginStartDateTime();
    if (startDateTime != null) {
      final now = DateTime.now();
      _timeLeft = startDateTime.difference(now);
    } else {
      _timeLeft = null;
    }
  }

  String _getCountdownText(bool isArabic) {
    if (_isTripStarted) {
      if (widget.reservation.isBoarded) {
        return isArabic ? "تم صعودك إلى الرحلة" : "Boarded";
      }
      return isArabic ? "الرحلة بدأت" : "Trip is in progress";
    }

    if (_timeLeft == null) {
      return isArabic ? "موعد الرحلة محدد" : "Trip scheduled";
    }

    if (_timeLeft!.isNegative) {
      return isArabic ? "في انتظار بدء الرحلة من السائق" : "Waiting for driver to start trip";
    }

    final totalMinutes = _timeLeft!.inMinutes;
    if (totalMinutes <= 0) {
      return isArabic ? "تبدأ الرحلة خلال أقل من دقيقة" : "Trip starts in less than a minute";
    } else if (totalMinutes == 1) {
      return isArabic ? "باقي دقيقة واحدة على موعد ركوبك" : "1 minute until your pickup";
    } else if (totalMinutes < 60) {
      return isArabic
          ? "باقي $totalMinutes دقيقة على موعد ركوبك"
          : "$totalMinutes minutes until your pickup";
    } else {
      final hours = _timeLeft!.inHours;
      final remainingMins = totalMinutes % 60;
      if (remainingMins == 0) {
        return isArabic
            ? "باقي $hours ساعة على موعد ركوبك"
            : "$hours hours until your pickup";
      }
      return isArabic
          ? "باقي $hours س و $remainingMins د على موعد ركوبك"
          : "$hours h $remainingMins m until your pickup";
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final res = widget.reservation;
    final trip = res.trip;

    // 1. Origin start time
    final originTime = trip?.firstStopTime ?? res.plannedStartTime ?? '';
    final formattedOriginTime = originTime.isNotEmpty
        ? Tools.formatTimeLocalized(originTime, Localizations.localeOf(context).languageCode)
        : '--:--';

    // 2. Customer pickup estimated time (preserve '~')
    final pickupTime = res.plannedStartTime ?? '';
    final formattedPickupTime = pickupTime.isNotEmpty
        ? Tools.formatEstimatedTime(Tools.formatTimeLocalized(pickupTime, Localizations.localeOf(context).languageCode))
        : '--:--';

    // 3. Pickup and drop-off names
    final pickupStop = res.firstStop?.name ?? res.startAddress ?? (isArabic ? 'نقطة الانطلاق' : 'Pickup Stop');
    final dropoffStop = res.destinationAddress ?? (trip?.route?.name ?? '');

    // 4. Date formatting
    final dateStr = trip?.plannedDate ?? res.reservationDate ?? '';
    String formattedDate = '';
    if (dateStr.isNotEmpty) {
      try {
        final parsedDate = DateTime.parse(dateStr.length >= 10 ? dateStr.substring(0, 10) : dateStr);
        formattedDate = Tools.getFormattedDateOnly(parsedDate.millisecondsSinceEpoch, Localizations.localeOf(context));
      } catch (_) {
        formattedDate = dateStr;
      }
    }

    const brandNavy = Color(0xFF082C69);
    const brandDarkNavy = Color(0xFF061B40);
    const brandGold = Color(0xFFF5A114);

    final countdownText = _getCountdownText(isArabic);

    // Driver & Vehicle info for active trip:
    // AUTHORITATIVE ONLY: strictly from _authoritativeReservation (loaded from api/reservations/reservation/{id}
    // which contains plannedTrip.driver and plannedTrip.bus for the exact occurrence).
    // NEVER fallback to parent trip or non-authoritative trip.
    final authoritativeTrip = _authoritativeReservation?.trip;
    final driver = authoritativeTrip?.driver;
    final bus = authoritativeTrip?.bus;
    String? driverName = driver?.name;
    if (driverName == null || driverName.trim().isEmpty) {
      final fName = driver?.driverData?.firstName?.trim() ?? '';
      final lName = driver?.driverData?.lastName?.trim() ?? '';
      final full = '$fName $lName'.trim();
      if (full.isNotEmpty) driverName = full;
    }
    final busLicense = bus?.license.trim() ?? '';
    final rawVehicleType = bus?.vehicleType?.trim();
    final vehicleType = (rawVehicleType != null && rawVehicleType.isNotEmpty) ? rawVehicleType : null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF082C69).withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: EdgeInsets.all(16.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: Status Badge & Trip Date
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: _isTripStarted ? const Color(0xFFFEF3C7) : const Color(0xFFE6F7F1),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isTripStarted ? Icons.play_circle_fill_rounded : Icons.check_circle_rounded,
                      color: _isTripStarted ? brandGold : AppTheme.success,
                      size: 13.sp,
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      _isTripStarted
                          ? (isArabic ? 'جارية الآن' : 'Live Now')
                          : (translation(context)?.confirmed ?? (isArabic ? 'مؤكدة' : 'Confirmed')),
                      style: TextStyle(
                        color: _isTripStarted ? const Color(0xFFB45309) : AppTheme.success,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (formattedDate.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.calendar_today_rounded, color: const Color(0xFF64748B), size: 13.sp),
                    SizedBox(width: 4.w),
                    Text(
                      formattedDate,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          SizedBox(height: 12.h),

          // Row 2: Route Display (From -> To)
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(6.r),
                decoration: BoxDecoration(
                  color: brandNavy.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.directions_bus_rounded, color: brandNavy, size: 16.sp),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  dropoffStop.isNotEmpty
                      ? '$pickupStop  ${Directionality.of(context) == TextDirection.rtl ? "←" : "→"}  $dropoffStop'
                      : (trip?.route?.name ?? pickupStop),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5.sp,
                    fontWeight: FontWeight.w800,
                    color: brandDarkNavy,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),

          // Row 3: Pickup Stop Detail
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: const Color(0xFFF1F5F9)),
            ),
            child: Row(
              children: [
                Icon(Icons.pin_drop_rounded, color: brandGold, size: 15.sp),
                SizedBox(width: 6.w),
                Text(
                  isArabic ? 'محطة الركوب: ' : 'Pickup Stop: ',
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    color: brandNavy,
                  ),
                ),
                Expanded(
                  child: Text(
                    pickupStop,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF334155),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 10.h),

          // Row 4: Single Authoritative Applicable Trip Time Box
          Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 11.h),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: const Color(0xFFDBEAFE)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(6.r),
                      decoration: BoxDecoration(
                        color: brandNavy.withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.access_time_filled_rounded, color: brandNavy, size: 18.sp),
                    ),
                    SizedBox(width: 10.w),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isArabic ? 'موعد الرحلة المحدد:' : 'Scheduled Trip Time:',
                          style: TextStyle(
                            fontSize: 11.sp,
                            color: const Color(0xFF475569),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          formattedPickupTime != '--:--' ? formattedPickupTime : formattedOriginTime,
                          style: TextStyle(
                            fontSize: 15.5.sp,
                            fontWeight: FontWeight.w800,
                            color: brandDarkNavy,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (trip?.route?.name != null)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      trip!.route!.name!,
                      style: TextStyle(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                        color: brandNavy,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: 10.h),

          // Row 5: Countdown Indicator
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: _isTripStarted ? brandGold.withOpacity(0.12) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _isTripStarted ? Icons.notifications_active_rounded : Icons.access_time_rounded,
                  color: _isTripStarted ? brandGold : brandNavy,
                  size: 15.sp,
                ),
                SizedBox(width: 6.w),
                Flexible(
                  child: Text(
                    countdownText,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _isTripStarted ? const Color(0xFFB45309) : brandNavy,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Row 5.5: Compact Driver & Vehicle Info (Shown ONLY after trip starts)
          if (_isTripStarted) ...[
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: (_isFetchingAuthoritative && _authoritativeReservation == null)
                  ? Padding(
                      padding: EdgeInsets.symmetric(vertical: 4.h),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 13.r,
                            height: 13.r,
                            child: const CircularProgressIndicator(strokeWidth: 2, color: brandNavy),
                          ),
                          SizedBox(width: 8.w),
                          Text(
                            isArabic ? 'جاري تحميل بيانات السائق والمركبة...' : 'Loading driver & vehicle details...',
                            style: TextStyle(
                              fontSize: 11.sp,
                              color: const Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Driver info
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.person_rounded, color: brandNavy, size: 15.sp),
                                SizedBox(width: 5.w),
                                Text(
                                  (driverName != null && driverName.isNotEmpty)
                                      ? driverName
                                      : (isArabic ? 'سائق بيپ جو' : 'BeepGo Driver'),
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w700,
                                    color: brandDarkNavy,
                                  ),
                                ),
                              ],
                            ),
                            // Vehicle plate / number
                            if (busLicense.isNotEmpty)
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6.r),
                                  border: Border.all(color: const Color(0xFFCBD5E1)),
                                ),
                                child: Text(
                                  busLicense,
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    fontWeight: FontWeight.w700,
                                    color: brandNavy,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: 6.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Vehicle Type if available (cleanly omitted if not present)
                            if (vehicleType != null)
                              Text(
                                '${isArabic ? "نوع المركبة: " : "Type: "}$vehicleType',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: const Color(0xFF64748B),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            // Vehicle Color (Fixed display-only: أبيض / White)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8.r,
                                  height: 8.r,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: const Color(0xFF94A3B8)),
                                  ),
                                ),
                                SizedBox(width: 4.w),
                                Text(
                                  isArabic ? 'لون المركبة: أبيض' : 'Vehicle Color: White',
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
            SizedBox(height: 12.h),
          ],

          // Row 6: Live Tracking CTA Button
          SizedBox(
            height: 44.h,
            child: ElevatedButton(
              onPressed: _isTripStarted
                  ? () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TrackBusScreen(
                            reservationId: res.id,
                            channelId: trip?.channel,
                            startDate: res.reservationDate ?? trip?.plannedDate,
                            startTime: res.plannedStartTime,
                          ),
                        ),
                      ).then((_) {
                        widget.onReturnedFromTracking?.call();
                      });
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _isTripStarted ? brandGold : const Color(0xFFE2E8F0),
                foregroundColor: _isTripStarted ? brandDarkNavy : const Color(0xFF94A3B8),
                disabledBackgroundColor: const Color(0xFFE2E8F0),
                disabledForegroundColor: const Color(0xFF94A3B8),
                elevation: _isTripStarted ? 1 : 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.navigation_rounded,
                    size: 18.sp,
                    color: _isTripStarted ? brandDarkNavy : const Color(0xFF94A3B8),
                  ),
                  SizedBox(width: 6.w),
                  Text(
                    isArabic ? 'تتبع الرحلة' : 'Track Ride',
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w800,
                      color: _isTripStarted ? brandDarkNavy : const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Subtitle when tracking is disabled
          if (!_isTripStarted) ...[
            SizedBox(height: 6.h),
            Text(
              isArabic ? 'التتبع متاح بعد بدء الرحلة' : 'Tracking becomes available after trip departs',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5.sp,
                color: const Color(0xFF94A3B8),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── SecondaryPromoSlider Widget ────────────────────────────────────────────

class SecondaryPromoSlider extends StatefulWidget {
  const SecondaryPromoSlider({Key? key}) : super(key: key);

  @override
  State<SecondaryPromoSlider> createState() => _SecondaryPromoSliderState();
}

class _SecondaryPromoSliderState extends State<SecondaryPromoSlider> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 6), (timer) {
      if (_pageController.hasClients) {
        int nextPage = (_currentPage + 1) % 2;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = Provider.of<ThisApplicationViewModel>(context, listen: false);

    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 24.h), // safe bottom margin
      child: Column(
        children: [
          Container(
            height: 140.h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF082C69).withOpacity(0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: PageView(
              controller: _pageController,
              onPageChanged: (page) {
                setState(() {
                  _currentPage = page;
                });
              },
              children: [
                _buildSubscriptionsSlide(),
                _buildTrackBusSlide(viewModel),
              ],
            ),
          ),
          SizedBox(height: 8.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              2,
              (index) => AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: EdgeInsets.symmetric(horizontal: 3.w),
                width: _currentPage == index ? 14.w : 6.w,
                height: 6.h,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3.r),
                  color: _currentPage == index ? const Color(0xFFF5A114) : Colors.grey[300],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionsSlide() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF082C69), Color(0xFF0D3E8D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16.r),
      ),
      padding: EdgeInsets.all(16.r),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  translation(context)?.dailySubscriptions ?? "Daily Subscriptions",
                  style: TextStyle(
                    color: const Color(0xFFF5A114),
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  translation(context)?.dailySubscriptionsDesc ?? "Save up to 40% on daily commutes with fixed schedules and guaranteed seats.",
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 10.5.sp,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const Spacer(),
                SizedBox(
                  height: 28.h,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SubscriptionDiscoveryScreen(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF5A114),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(horizontal: 14.w),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      translation(context)?.explorePlans ?? "Explore Plans",
                      style: TextStyle(
                        fontSize: 10.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          Container(
            padding: EdgeInsets.all(10.r),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.stars_rounded,
              color: const Color(0xFFF5A114),
              size: 28.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackBusSlide(ThisApplicationViewModel viewModel) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF082C69), Color(0xFF061B40)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16.r),
      ),
      padding: EdgeInsets.all(16.r),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  translation(context)?.trackYourBus ?? "Track Your Bus",
                  style: TextStyle(
                    color: const Color(0xFFF5A114),
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  translation(context)?.trackYourBusDesc ?? "Follow your ride in real-time and plan your departure perfectly.",
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 10.5.sp,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const Spacer(),
                SizedBox(
                  height: 28.h,
                  child: ElevatedButton(
                    onPressed: () {
                      if (viewModel.isLoggedIn != true) {
                        showLoginDialog(context, const TrackBusScreen());
                      } else {
                        final activeRes = viewModel.activeReservations.isNotEmpty ? viewModel.activeReservations.first : null;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TrackBusScreen(
                              reservationId: activeRes?.id,
                              channelId: activeRes?.trip?.channel,
                              startDate: activeRes?.reservationDate,
                              startTime: activeRes?.plannedStartTime,
                            ),
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF5A114),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(horizontal: 14.w),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      translation(context)?.trackNow ?? "Track Now",
                      style: TextStyle(
                        fontSize: 10.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          Container(
            padding: EdgeInsets.all(10.r),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.location_on_rounded,
              color: const Color(0xFFF5A114),
              size: 28.sp,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── DestinationSlider Widget ───────────────────────────────────────────────

class DestinationSlider extends StatefulWidget {
  const DestinationSlider({Key? key}) : super(key: key);

  @override
  State<DestinationSlider> createState() => _DestinationSliderState();
}

class _DestinationSliderState extends State<DestinationSlider> {
  final ScrollController _scrollController = ScrollController();
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      double cardWidth = 112.w;
      double offset = _scrollController.offset;
      int page = (offset / cardWidth).round().clamp(0, 3);
      if (page != _currentPage) {
        setState(() {
          _currentPage = page;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final title = isArabic ? "استكشف الوجهات" : "Explore Destinations";
    final subtitle = isArabic ? "اكتشف أماكن جديدة مع BeepGo" : "Discover new places with BeepGo";

    final destinations = [
      {
        'name': isArabic ? "القاهرة" : "Cairo",
        'image': 'assets/images/destinations/cairo.jpg',
        'active': true,
        'filter': 'cairo',
        'title': isArabic ? "القاهرة" : "Cairo",
      },
      {
        'name': isArabic ? "الجيزة" : "Giza",
        'image': 'assets/images/destinations/giza.jpg',
        'active': true,
        'filter': 'giza',
        'title': isArabic ? "الجيزة" : "Giza",
      },
      {
        'name': isArabic ? "الساحل" : "North Coast",
        'image': 'assets/images/destinations/north_coast.jpg',
        'active': true,
        'filter': 'north_coast',
        'title': isArabic ? "الساحل" : "North Coast",
      },
      {
        'name': isArabic ? "شرم الشيخ" : "Sharm El Sheikh",
        'image': 'assets/images/destinations/sharm_el_sheikh.jpg',
        'active': false,
        'filter': 'sharm',
        'title': isArabic ? "شرم الشيخ" : "Sharm El Sheikh",
      },
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 0),
      child: Container(
        padding: EdgeInsets.all(20.r),
        decoration: BoxDecoration(
          color: const Color(0xFF061B40), // Dark Navy
          borderRadius: BorderRadius.circular(24.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      // Gold Compass/Location Icon
                      Container(
                        width: 38.w,
                        height: 38.w,
                        decoration: const BoxDecoration(
                          color: Color(0x20F5A114), // Transparent Gold
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.explore_outlined,
                          color: const Color(0xFFF5A114), // Gold
                          size: 20.sp,
                        ),
                      ),
                      SizedBox(width: 12.w),
                      // Title & Subtitle
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              subtitle,
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: Colors.white.withOpacity(0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 16.h),
            // Cards Horizontal List
            SizedBox(
              height: 165.h,
              child: ListView.builder(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: destinations.length,
                itemBuilder: (context, index) {
                  final dest = destinations[index];
                  final bool active = dest['active'] as bool;
                  final String name = dest['name'] as String;
                  final String image = dest['image'] as String;

                  Widget imageWidget = Image.asset(
                    image,
                    fit: BoxFit.cover,
                    width: 100.w,
                    height: 165.h,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        width: 100.w,
                        height: 165.h,
                        color: Colors.grey[800],
                        child: const Icon(Icons.image, color: Colors.white54),
                      );
                    },
                  );

                  if (!active) {
                    imageWidget = ColorFiltered(
                      colorFilter: const ColorFilter.mode(
                        Colors.grey,
                        BlendMode.saturation,
                      ),
                      child: imageWidget,
                    );
                  }

                  return GestureDetector(
                    onTap: active
                        ? () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ShuttleDiscoveryScreen(
                                  areaFilter: dest['filter'] as String?,
                                  areaTitle: dest['title'] as String?,
                                ),
                              ),
                            );
                          }
                        : null,
                    child: Container(
                      width: 100.w,
                      margin: EdgeInsets.only(
                        left: index == 0 ? 0 : 6.w,
                        right: index == destinations.length - 1 ? 0 : 6.w,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16.r),
                        child: Stack(
                          children: [
                            Positioned.fill(child: imageWidget),
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withOpacity(0.1),
                                      Colors.black.withOpacity(0.8),
                                    ],
                                    stops: const [0.0, 0.5, 1.0],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 12.w,
                              right: 12.w,
                              bottom: 12.h,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SizedBox(height: 4.h),
                                  Container(
                                    width: 16.w,
                                    height: 2.h,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF5A114),
                                      borderRadius: BorderRadius.circular(1.r),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!active)
                              Positioned.fill(
                                child: Center(
                                  child: Container(
                                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                                    decoration: BoxDecoration(
                                      color: const Color(0xCC061B40),
                                      border: Border.all(color: const Color(0xFFF5A114), width: 1.w),
                                      borderRadius: BorderRadius.circular(8.r),
                                    ),
                                    child: Text(
                                      isArabic ? "قريبًا" : "SOON",
                                      style: TextStyle(
                                        color: const Color(0xFFF5A114),
                                        fontSize: 9.sp,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(height: 12.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                destinations.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: EdgeInsets.symmetric(horizontal: 4.w),
                  width: _currentPage == index ? 14.w : 6.w,
                  height: 6.h,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3.r),
                    color: _currentPage == index
                        ? const Color(0xFFF5A114)
                        : Colors.white.withOpacity(0.2),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
