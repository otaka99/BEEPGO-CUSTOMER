import 'dart:async';
import 'dart:math';

import 'package:beepgo_customer/gui/widgets/direction_positioned.dart';
import 'package:beepgo_customer/model/route_direction.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../model/constant.dart';
import '../../model/loading_state.dart';
import '../../model/reservation.dart';
import '../../utils/app_theme.dart';
import '../../utils/size_config.dart';
import '../../utils/tools.dart';
import '../languages/language_constants.dart';
import '../widgets/live_tracking_card.dart';
import 'dart:ui' as ui;
import 'package:intl/intl.dart' show DateFormat;
import '../../connection/utils.dart';

class TrackBusScreen extends StatefulWidget {
  final int? reservationId;
  final String? startTime;
  final String? startDate;
  final String? channelId;
  const TrackBusScreen({Key? key, this.reservationId, this.startTime, this.startDate, this.channelId}) : super(key: key);

  @override
  TrackBusScreenState createState() => TrackBusScreenState();
}
class TrackBusScreenState extends State<TrackBusScreen> {
  Completer<GoogleMapController>? mapController = Completer();
  ThisApplicationViewModel thisApplicationViewModel = serviceLocator<ThisApplicationViewModel>();

  List<Marker> markers = [];
  Marker? busMarker, userMarker;
  String? _subscribedChannel;
  String? _requestedToken;
  Timer? _fallbackTimer;
  DateTime? _lastQuietRefreshAt;

  void _startFallbackTimer(int? resId) {
    if (_fallbackTimer != null && _fallbackTimer!.isActive) return;
    if (resId == null) return;
    _fallbackTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      final lastPos = thisApplicationViewModel.lastSocketPositionAt;
      final socketStale = lastPos == null || now.difference(lastPos).inSeconds >= 10;
      // The socket only carries positions; stop arrivals/departures come from
      // the reservation details, so refresh them periodically even when live.
      final progressStale = _lastQuietRefreshAt == null ||
          now.difference(_lastQuietRefreshAt!).inSeconds >= 30;
      if (socketStale || progressStale) {
        _lastQuietRefreshAt = now;
        thisApplicationViewModel.refreshReservationDetailsQuietly(resId);
      }
    });
  }

  void _stopFallbackTimer() {
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
  }

  void _leaveTrackingChannel() {
    final channel = _subscribedChannel;
    _subscribedChannel = null;
    if (channel != null) thisApplicationViewModel.leaveChannel(channel);
  }

  bool isMapAdjusted = false;
  bool _hasLocationPermission = false;

  // Track bounds adjustment
  int? _currentReservationId;
  bool _hasAdjustedInitialBounds = false;

  double? parseLatLng(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  bool isValidLatLng(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    if (lat == 0 && lng == 0) return false;
    if (lat < -90 || lat > 90) return false;
    if (lng < -180 || lng > 180) return false;
    return true;
  }

  DateTime? _parseDateTime(String? dateStr, String? timeStr) {
    if (dateStr == null || timeStr == null) return null;
    try {
      final dStr = dateStr.trim();
      final tStr = timeStr.trim();

      final directTimeParse = DateTime.tryParse(tStr);
      if (directTimeParse != null) return directTimeParse;

      String cleanDate = dStr;
      if (dStr.length >= 10) {
        cleanDate = dStr.substring(0, 10);
      }

      final combined = '$cleanDate $tStr';
      final directDt = DateTime.tryParse(combined);
      if (directDt != null) return directDt;

      if (tStr.toUpperCase().contains('AM') || tStr.toUpperCase().contains('PM')) {
        var normalizedTime = tStr.toUpperCase();
        if (!normalizedTime.contains(' ')) {
          normalizedTime = normalizedTime.replaceAll('AM', ' AM').replaceAll('PM', ' PM');
        }
        final datePart = DateTime.parse(cleanDate);
        DateTime? timePart;
        try {
          timePart = DateFormat("hh:mm a", "en_US").parse(normalizedTime);
        } catch (_) {
          try {
            timePart = DateFormat("h:mm a", "en_US").parse(normalizedTime);
          } catch (_) {}
        }
        if (timePart != null) {
          return DateTime(datePart.year, datePart.month, datePart.day, timePart.hour, timePart.minute);
        }
      }
    } catch (_) {}
    return null;
  }

  DateTime? getDepartureDateTime(Reservation? reservation) {
    if (reservation == null) return null;

    try {
      final jsonMap = reservation.toJson();
      if (jsonMap['planned_start_datetime'] != null) {
        final dt = DateTime.tryParse(jsonMap['planned_start_datetime'].toString());
        if (dt != null) return dt;
      }
      if (jsonMap['departure_datetime'] != null) {
        final dt = DateTime.tryParse(jsonMap['departure_datetime'].toString());
        if (dt != null) return dt;
      }
    } catch (_) {}

    if (reservation.reservationDate != null && reservation.plannedStartTime != null) {
      final dt = _parseDateTime(reservation.reservationDate, reservation.plannedStartTime);
      if (dt != null) return dt;
    }

    final trip = reservation.trip;
    if (trip != null) {
      if (trip.plannedDate != null) {
        if (reservation.plannedStartTime != null) {
          final dt = _parseDateTime(trip.plannedDate, reservation.plannedStartTime);
          if (dt != null) return dt;
        }
        if (trip.firstStopTime != null) {
          final dt = _parseDateTime(trip.plannedDate, trip.firstStopTime);
          if (dt != null) return dt;
        }
      }
    }

    if (trip != null && trip.plannedTripDetail != null && trip.plannedTripDetail!.isNotEmpty) {
      try {
        final firstDetail = trip.plannedTripDetail!.first;
        if (firstDetail != null && firstDetail.plannedTimeStamp != null) {
          final dt = DateTime.tryParse(firstDetail.plannedTimeStamp!);
          if (dt != null) return dt;
        }
      } catch (_) {}
    }

    if (widget.startDate != null && widget.startTime != null) {
      final dt = _parseDateTime(widget.startDate, widget.startTime);
      if (dt != null) return dt;
    }

    return null;
  }

  bool isTripEndedOrCancelled(Reservation reservation) {
    if (reservation.trip?.endedAt != null) return true;
    if (reservation.rideStatus != 0 && reservation.rideStatus != 1) return true;
    return false;
  }

  Widget _buildGatedScreen({
    required IconData icon,
    required String title,
    required String message,
    String? optionalLine,
    required String buttonText,
    required VoidCallback onButtonPressed,
  }) {
    return Container(
      color: AppTheme.backgroundColor,
      width: double.infinity,
      height: double.infinity,
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 32.h),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(24.r),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 64.sp,
                  color: AppTheme.primary,
                ),
              ),
              SizedBox(height: 32.h),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15.sp,
                  color: AppTheme.normalGrey,
                  height: 1.5,
                ),
              ),
              if (optionalLine != null) ...[
                SizedBox(height: 16.h),
                Text(
                  optionalLine,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppTheme.primary.withOpacity(0.8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              SizedBox(height: 40.h),
              SizedBox(
                width: double.infinity,
                height: 52.h,
                child: ElevatedButton(
                  onPressed: onButtonPressed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.gold,
          foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                  ),
                  child: Text(
                    buttonText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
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

  Widget _buildNoActiveBookingScreen() {
    return _buildGatedScreen(
      icon: Icons.confirmation_number_outlined,
      title: translation(context)?.noActiveBooking ?? "No Active Booking",
      message: translation(context)?.noActiveBookingTrackingMessage ?? "You need an active booking to track this bus.",
      buttonText: translation(context)?.viewTrips ?? "View Trips",
      onButtonPressed: () {
        Navigator.of(context).pop();
      },
    );
  }


  Widget _buildTripEndedScreen([Reservation? reservation]) {
    if (reservation?.rideStatus == 3) {
      final isArabic = Localizations.localeOf(context).languageCode == 'ar';
      return _buildGatedScreen(
        icon: Icons.check_circle_rounded,
        title: isArabic ? 'وصلت إلى وجهتك' : 'You have arrived',
        message: isArabic
            ? 'شكراً لاختيارك بيب جو، نتمنى لك يوماً سعيداً.'
            : 'Thanks for riding with BeepGo. Have a great day!',
        optionalLine: reservation?.lastStop?.name ?? reservation?.destinationAddress,
        buttonText: translation(context)?.back ?? "Back",
        onButtonPressed: () {
          Navigator.of(context).pop();
        },
      );
    }
    return _buildGatedScreen(
      icon: Icons.bus_alert_rounded,
      title: translation(context)?.tripEnded ?? "Trip Ended",
      message: translation(context)?.tripEndedTrackingMessage ?? "Live tracking is no longer available for this trip.",
      buttonText: translation(context)?.back ?? "Back",
      onButtonPressed: () {
        Navigator.of(context).pop();
      },
    );
  }

  @override
  void dispose() {
    _stopFallbackTimer();
    _leaveTrackingChannel();
    // another booking's tracking screen may already be using the shared details
    if (thisApplicationViewModel.trackedReservationId == widget.reservationId) {
      thisApplicationViewModel.trackedReservationId = null;
      thisApplicationViewModel.reservationDetailsLoadingState = LoadingState();
      thisApplicationViewModel.reservationDetails = null;
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final reservationId = widget.reservationId;
    if (reservationId == null || reservationId == 0) return;

    if (thisApplicationViewModel.trackedReservationId != null) {
      // opened over another booking's tracking: start clean
      thisApplicationViewModel.reservationDetails = null;
      thisApplicationViewModel.reservationDetailsLoadingState = LoadingState();
    }
    thisApplicationViewModel.trackedReservationId = reservationId;
    _checkLocationPermission();
    busMarker = const Marker(
      markerId: MarkerId('bus'),
      infoWindow: InfoWindow(
        title: 'Bus',
      ),
    );
    getIcons();
    if (kDebugMode) {
      print('[TrackBus] track bus screen opened');
      print('[TrackBus] reservationId: ${widget.reservationId}');
      print('[TrackBus] channelId: ${widget.channelId}');
    }
    _requestDetails(reservationId);
  }

  void _requestDetails(int reservationId) {
    final token = thisApplicationViewModel.apiToken;
    _requestedToken = token;
    if (token == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || thisApplicationViewModel.apiToken != token) return;
      thisApplicationViewModel.getReservationDetailsEndpoint(reservationId, context);
    });
  }

  Future<void> _checkLocationPermission() async {
    try {
      final status = await checkLocationService(context);
      if (status == LocationServicesStatus.enabled) {
        setState(() {
          _hasLocationPermission = true;
        });
      }
    } catch (_) {}
  }
  Widget displayRouteMap(ThisApplicationViewModel thisAppModel) {
    final reservationId = widget.reservationId;
    if (reservationId == null || reservationId == 0) {
      return _buildNoActiveBookingScreen();
    }

    // Another booking's tracking was opened over this one: take the tracking back once this screen is on top again.
    if (thisAppModel.trackedReservationId != reservationId) {
      _leaveTrackingChannel();
      _stopFallbackTimer();
      if (ModalRoute.of(context)?.isCurrent ?? true) {
        thisAppModel.trackedReservationId = reservationId;
        thisAppModel.reservationDetails = null;
        thisAppModel.reservationDetailsLoadingState = LoadingState();
        _requestDetails(reservationId);
      }
      return loadingScreen(context);
    }

    final token = thisAppModel.apiToken;
    if (token != _requestedToken) {
      _leaveTrackingChannel();
      _stopFallbackTimer();
      thisAppModel.reservationDetails = null;
      thisAppModel.reservationDetailsLoadingState = LoadingState();
      _requestDetails(reservationId);
      return token == null ? signInOut(context, widget) : loadingScreen(context);
    }

    final loadState = thisAppModel.reservationDetailsLoadingState;

    if (loadState.inLoading()) {
      // loading. display animation
      return loadingScreen(context);
    }
    else if (loadState.loadingFinished()) {
      if (kDebugMode) {
        print("network call finished");
      }
      // Handle loading error according to rules:
      if (loadState.loadError != null) {
        _leaveTrackingChannel();
        _stopFallbackTimer();
        final failState = loadState.failState;
        final errorMsg = loadState.error?.toLowerCase() ?? "";

        if (failState == FailState.UNAUTHENTICATED) {
          // 401 Unauthorized -> Show standard Login Required screen
          return signInOut(context, widget);
        } else if (errorMsg.contains("not found") || errorMsg.contains("404")) {
          // 404 Not Found -> Show No Active Booking screen
          return _buildNoActiveBookingScreen();
        } else {
          // 500 or Network Error -> Show current failed screen
          return failedScreen(context, failState, loadState: loadState);
        }
      }

      final reservation = thisAppModel.reservationDetails;
      if (reservation == null || reservation.id != reservationId ||
          (reservationId < 0 && !reservation.isSubscription)) {
        return _buildNoActiveBookingScreen();
      }

      final isTripEnded = isTripEndedOrCancelled(reservation);
      final tripId = reservation.trip?.id;
      final channel = reservation.trackingAllowed && !isTripEnded &&
          tripId != null && tripId > 0 && token != null
          ? 'trip-tracking.$tripId.$reservationId'
          : null;
      if (channel != _subscribedChannel) {
        _leaveTrackingChannel();
        _subscribedChannel = channel;
        if (channel != null) {
          thisAppModel.listenToEcho(channel, 'TripPositionUpdated');
        }
      }

      if (isTripEnded) {
        _stopFallbackTimer();
        return _buildTripEndedScreen(reservation);
      }

      final isTripStarted = reservation.trip?.startedAt != null ||
          reservation.trip?.movementStartedAt != null;

      if (isTripStarted && !isTripEnded) {
        _startFallbackTimer(reservation.id);
      } else {
        _stopFallbackTimer();
      }

      if (!reservation.trackingAllowed || token == null) {
        return _buildNoActiveBookingScreen();
      }

      // Rest of normal mapping UI rendering:
      Position? reservationGPSLocation = thisAppModel.reservationGPSLocation;

      if (kDebugMode) {
        final trip = reservation.trip;
        final driver = trip?.driver;
        final bus = trip?.bus;

        double? busLat = !thisAppModel.echoConnected
            ? trip?.lastPositionLat
            : thisAppModel.busLat;
        double? busLng = !thisAppModel.echoConnected
            ? trip?.lastPositionLng
            : thisAppModel.busLng;

        print('[TrackBus] endpoint called: api/reservations/reservation/${widget.reservationId}');
        print('[TrackBus] response status: Success (200)');
        print('[TrackBus] tripId: ${trip?.id}');
        print('[TrackBus] plannedTripId: ${trip?.id}');
        print('[TrackBus] driverId: ${driver?.id}');
        print('[TrackBus] busId: ${bus?.id}');
        print('[TrackBus] has driver location: ${busLat != null && busLng != null}');
        if (busLat != null && busLng != null) {
          print('[TrackBus] lat/lng values: $busLat, $busLng');
        }
      }

      if (_currentReservationId != reservation.id) {
        _currentReservationId = reservation.id;
        _hasAdjustedInitialBounds = false;
      }

      final now = DateTime.now();
      final hasRecentSocketPosition = thisAppModel.lastSocketPositionAt != null &&
          now.difference(thisAppModel.lastSocketPositionAt!).inSeconds <= 30 &&
          isValidLatLng(thisAppModel.busLat, thisAppModel.busLng);

      final echoLat = parseLatLng(thisAppModel.busLat);
      final echoLng = parseLatLng(thisAppModel.busLng);

      final fallbackLat = parseLatLng(reservation.trip?.lastPositionLat);
      final fallbackLng = parseLatLng(reservation.trip?.lastPositionLng);

      final hasValidFallbackLocation = isValidLatLng(fallbackLat, fallbackLng);

      final busLat = hasRecentSocketPosition ? echoLat : fallbackLat;
      final busLng = hasRecentSocketPosition ? echoLng : fallbackLng;

      final isLiveLocationAvailable =
          hasRecentSocketPosition || hasValidFallbackLocation;

      if (isLiveLocationAvailable) {
        updateBusMarkerPosition(busLat, busLng);
      }

      userMarker = createMarker(0, reservationGPSLocation?.latitude,
          reservationGPSLocation?.longitude,
          BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          "You", "Your current location");

      Set<Polyline> polyLines = {};
      List<RouteDirection>? routeDirections = reservation.routeDetails
          ?.routeDirections;
      List<dynamic>? stops = reservation.routeDetails?.stops;
      if (routeDirections == null || stops == null) {
        return failedScreen(context, FailState.GENERAL);
      }

      // Requirement 2: Show only the booked journey segment (pickup stop -> dropoff stop)
      final pickupStopId = reservation.firstStop?.id ?? reservation.startStopId;
      final dropoffStopId = reservation.lastStop?.id ?? reservation.endStopID;

      int pickupIndex = -1;
      int dropoffIndex = -1;

      for (var i = 0; i < stops.length; i++) {
        final stop = stops[i];
        if (pickupStopId != null && stop.id == pickupStopId) {
          pickupIndex = i;
        }
        if (dropoffStopId != null && stop.id == dropoffStopId) {
          dropoffIndex = i;
        }
      }

      if (pickupIndex == -1 && reservation.firstStop != null) {
        final pLat = parseLatLng(reservation.firstStop!.lat);
        final pLng = parseLatLng(reservation.firstStop!.lng);
        if (pLat != null && pLng != null) {
          for (var i = 0; i < stops.length; i++) {
            final sLat = parseLatLng(stops[i].lat);
            final sLng = parseLatLng(stops[i].lng);
            if (sLat != null && sLng != null && (sLat - pLat).abs() < 0.001 && (sLng - pLng).abs() < 0.001) {
              pickupIndex = i;
              break;
            }
          }
        }
      }

      if (dropoffIndex == -1 && (reservation.endPointLatitude != null || reservation.lastStop != null)) {
        final dLat = reservation.endPointLatitude ?? parseLatLng(reservation.lastStop?.lat);
        final dLng = reservation.endPointLongitude ?? parseLatLng(reservation.lastStop?.lng);
        if (dLat != null && dLng != null) {
          for (var i = 0; i < stops.length; i++) {
            final sLat = parseLatLng(stops[i].lat);
            final sLng = parseLatLng(stops[i].lng);
            if (sLat != null && sLng != null && (sLat - dLat).abs() < 0.001 && (sLng - dLng).abs() < 0.001) {
              dropoffIndex = i;
              break;
            }
          }
        }
      }

      final int startIdx = (pickupIndex != -1 && dropoffIndex != -1 && pickupIndex <= dropoffIndex) ? pickupIndex : 0;
      final int endIdx = (pickupIndex != -1 && dropoffIndex != -1 && pickupIndex <= dropoffIndex) ? dropoffIndex : stops.length - 1;

      final int dirStart = (pickupIndex != -1 && dropoffIndex != -1 && pickupIndex <= dropoffIndex) ? pickupIndex : 0;
      final int dirEnd = (pickupIndex != -1 && dropoffIndex != -1 && pickupIndex <= dropoffIndex) ? dropoffIndex - 1 : routeDirections.length - 1;

      for (var i = dirStart; i <= dirEnd && i < routeDirections.length; i++) {
        Color color = AppTheme.primary;
        Polyline polyline = Polyline(
          polylineId: PolylineId('route_seg_$i'),
          color: color,
          width: 5.w.toInt(),
          points: routeDirections[i].pathPoints,
        );
        polyLines.add(polyline);
      }

      // Rebuild markers list safely: include only stops within [startIdx, endIdx]
      markers.clear();
      if (isLiveLocationAvailable && busMarker != null) {
        markers.add(busMarker!);
      }
      if (userMarker != null) {
        markers.add(userMarker!);
      }
      for (var i = startIdx; i <= endIdx && i < stops.length; i++) {
        final stop = stops[i];
        final stopLat = parseLatLng(stop.lat);
        final stopLng = parseLatLng(stop.lng);

        if (!isValidLatLng(stopLat, stopLng)) {
          continue;
        }

        final isPickup = (i == startIdx);
        final isDropoff = (i == endIdx);

        final marker = createMarker(
          stop.id,
          stopLat,
          stopLng,
          BitmapDescriptor.defaultMarkerWithHue(
            isPickup
                ? BitmapDescriptor.hueGreen
                : isDropoff
                    ? BitmapDescriptor.hueRed
                    : BitmapDescriptor.hueOrange,
          ),
          stop.name,
          Tools.formatDisplayAddress(stop.address, context),
        );
        if (marker != null) {
          markers.add(marker);
        }
      }

      return LiveTrackingCard(
        reservation: reservation,
        isTripStarted: isTripStarted,
        busLat: busLat,
        busLng: busLng,
        isLiveLocationAvailable: isLiveLocationAvailable,
        onViewFullRoute: () async {
          await adjustBounds(force: true);
        },
        onCallDriver: () {
          callDriver();
        },
        onRefresh: () async {
          _lastQuietRefreshAt = DateTime.now();
          await thisAppModel.refreshReservationDetailsQuietly(reservation.id);
        },
        mapView: GoogleMap(
          initialCameraPosition: CameraPosition(
            target: calculateCenterPoint(markers),
            zoom: 13,
          ),
          markers: getMarkers(),
          polylines: polyLines,
          gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
            Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
          },
          zoomControlsEnabled: false,
          zoomGesturesEnabled: true,
          scrollGesturesEnabled: true,
          rotateGesturesEnabled: true,
          tiltGesturesEnabled: true,
          mapToolbarEnabled: false,
          myLocationEnabled: _hasLocationPermission,
          myLocationButtonEnabled: false,
          cameraTargetBounds: CameraTargetBounds(
            LatLngBounds(
              southwest: const LatLng(21.7, 24.7),
              northeast: const LatLng(31.7, 36.9),
            ),
          ),
          onMapCreated: (GoogleMapController controller) async {
            mapController?.complete(controller);
            await adjustBounds();
          },
          onCameraIdle: () async {
            if (!_hasAdjustedInitialBounds) {
              await adjustBounds();
            }
          },
        ),
      );
    }
    return Container();
  }

  Marker? createMarker(int? id, double? lat, double? lng, BitmapDescriptor? icon,
      String? title, String? snippet) {
    if (id == null || !isValidLatLng(lat, lng)) {
      return null;
    }
    return Marker(
      markerId: MarkerId(id.toString()),
      position: LatLng(lat!, lng!),
      icon: icon ??
          BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
      infoWindow: InfoWindow(
        title: title,
        snippet: snippet,
      ),
      // consumeTapEvents: true,
    );
  }

  Set<Marker> getMarkers() {
    //convert _markers to set
    Set<Marker> markers_ = {};
    for (var i = 0; i < markers.length; i++) {
      final pos = markers[i].position;
      if (!isValidLatLng(pos.latitude, pos.longitude)) {
        continue;
      }
      markers_.add(markers[i]);
    }
    return markers_;
  }

  Future<void> adjustBounds({bool force = false}) async {
    if (_hasAdjustedInitialBounds && !force) return;
    LatLngBounds? boundss = getBoundsMarker();
    if(boundss != null) {
      final controller = await mapController?.future;
      controller?.animateCamera(CameraUpdate.newLatLngBounds(boundss, 50));
      if (!force) {
        _hasAdjustedInitialBounds = true;
      }
    }
  }

  LatLngBounds? getBoundsMarker(){
    if(mapController==null) {
      return null;
    }
    if(markers.isEmpty || markers.length==1){
      return null;
    }

    List<LatLng> positions = [];
    for (var i = 0; i < markers.length; i++) {
      final pos = markers[i].position;
      if (!isValidLatLng(pos.latitude, pos.longitude)) {
        continue;
      }
      positions.add(pos);
    }

    if (positions.isEmpty) return null;
    return Tools.createBounds(positions);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: Consumer<ThisApplicationViewModel>(
                  builder: (context, thisAppModel, child) {
                    return displayRouteMap(thisAppModel);
                  }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    String subtitle = isArabic ? 'تابع الحافلة لحظة بلحظة' : 'Follow your bus in real time';
    if (widget.startDate != null && widget.startTime != null) {
      subtitle = "${widget.startDate!}  •  ${widget.startTime!}";
    }
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF082C69),
            Color(0xFF061B40),
          ],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28.r),
          bottomRight: Radius.circular(28.r),
        ),
      ),
      padding: EdgeInsets.fromLTRB(16.w, MediaQuery.of(context).padding.top + 10.h, 16.w, 18.h),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              padding: EdgeInsets.all(9.r),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20.sp),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isArabic ? 'تتبع الرحلة' : 'Track Trip',
                  style: TextStyle(color: Colors.white, fontSize: 20.sp, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 2.h),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: widget.startDate != null ? TextDirection.ltr : null,
                  style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12.sp),
                ),
              ],
            ),
          ),
          Image.asset(
            'assets/images/beepgo_logo.png',
            height: 40.h,
            fit: BoxFit.contain,
            color: Colors.white,
            colorBlendMode: BlendMode.srcIn,
          ),
        ],
      ),
    );
  }

  calculateCenterPoint(List<Marker> markers) {
    double x = 0;
    double y = 0;
    double z = 0;
    int validCount = 0;
    for (var i = 0; i < markers.length; i++) {
      final pos = markers.elementAt(i).position;
      if (!isValidLatLng(pos.latitude, pos.longitude)) {
        continue;
      }
      double latitude = pos.latitude * pi / 180;
      double longitude = pos.longitude * pi / 180;
      x += cos(latitude) * cos(longitude);
      y += cos(latitude) * sin(longitude);
      z += sin(latitude);
      validCount++;
    }
    if (validCount == 0) {
      return const LatLng(26.8206, 30.8025); // Fallback to Egypt center
    }
    double total = validCount.toDouble();
    x = x / total;
    y = y / total;
    z = z / total;
    double centralLongitude = atan2(y, x);
    double centralSquareRoot = sqrt(x * x + y * y);
    double centralLatitude = atan2(z, centralSquareRoot);
    return LatLng(centralLatitude * 180 / pi, centralLongitude * 180 / pi);
  }

  Future<Uint8List?> getBytesFromAsset(String path, int width) async {
    ByteData data = await rootBundle.load(path);
    ui.Codec codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(), targetWidth: width);
    ui.FrameInfo fi = await codec.getNextFrame();
    return (await fi.image.toByteData(format: ui.ImageByteFormat.png))?.buffer
        .asUint8List();
  }

  getIcons() async {
    int iconSize = (SizeConfig.screenWidth! * SizeConfig.devicePixelRatio! / 10)
        .round();
    final Uint8List? markerIcon = await getBytesFromAsset(
        'assets/images/bus.png', iconSize);
    // make sure to initialize before map loading
    BitmapDescriptor customIcon = BitmapDescriptor.fromBytes(markerIcon!);
    setState(() {
      updateBusMarkerIcon(customIcon);
    });
  }

  void updateBusMarkerPosition(double? lat, double? lng) {
    if (busMarker != null && lat != null && lng != null) {
      busMarker = busMarker!.copyWith(
        positionParam: LatLng(lat, lng),
      );
    }
  }

  void updateBusMarkerIcon(BitmapDescriptor customIcon) {
    if (busMarker != null) {
      //update icon
      busMarker = busMarker!.copyWith(
        iconParam: customIcon,
      );
    }
  }

  textBanner(String message, {Color? backgroundColor}) {
    return MaterialBanner(
      content: Text(message),
      leading: const Icon(Icons.info),
      backgroundColor: backgroundColor ?? Colors.yellow,
      actions: const [],
    );
  }

  void callDriver() {
    var driverNumber = thisApplicationViewModel.reservationDetails?.trip?.driver?.telNumber;
    driverNumber ??= thisApplicationViewModel.reservationDetails?.trip?.driver?.driverData?.phoneNumber;
    if (driverNumber != null) {
      //call number
      final Uri callNumber = Uri.parse('tel:$driverNumber');
      launchUrl(callNumber);
    }
    else
      {
      //show toast
        InAppBanner.show(title: "Driver's phone number not available", type: InAppBannerType.info);
      }
  }

  getBusLicenseHeader(String license) {
    return DirectionPositioned(
      top: 10.h,
      left: 10.h,
      right: 10.h,
      child:
      Center(
        child: Wrap(
          children: [
            Icon(
              Icons.directions_bus,
              color: AppTheme.colorSecondary,
              size: 20.sp,
            ),
            Text(
              license,
              style: AppTheme.coloredRedTitle,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
