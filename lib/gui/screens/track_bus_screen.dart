import 'dart:async';
import 'dart:math';

import 'package:beepgo_customer/gui/widgets/direction_positioned.dart';
import 'package:beepgo_customer/model/route_direction.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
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
import '../widgets/app_bar.dart';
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

  void _startFallbackTimer(int? resId) {
    if (_fallbackTimer != null && _fallbackTimer!.isActive) return;
    if (resId == null) return;
    _fallbackTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted) return;
      final lastPos = thisApplicationViewModel.lastSocketPositionAt;
      if (lastPos == null || DateTime.now().difference(lastPos).inSeconds >= 10) {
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
                    backgroundColor: AppTheme.primary,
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


  Widget _buildTripEndedScreen() {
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
    thisApplicationViewModel.trackedReservationId = null;
    _stopFallbackTimer();
    _leaveTrackingChannel();
    thisApplicationViewModel.reservationDetailsLoadingState = LoadingState();
    thisApplicationViewModel.reservationDetails = null;
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final reservationId = widget.reservationId;
    if (reservationId == null || reservationId == 0) return;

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
        return _buildTripEndedScreen();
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

      // Get the bounds from markers
      return Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: calculateCenterPoint(markers),
            ),
            markers: getMarkers(),
            polylines: polyLines,
            zoomControlsEnabled: false,
            zoomGesturesEnabled: true,
            scrollGesturesEnabled: true,
            rotateGesturesEnabled: true,
            tiltGesturesEnabled: true,
            myLocationEnabled: _hasLocationPermission,
            myLocationButtonEnabled: _hasLocationPermission,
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
          // Floating License Plate Header (visible only after trip start when plate is available)
          if (isTripStarted && (reservation.trip?.bus?.license.isNotEmpty ?? false))
            DirectionPositioned(
              top: 16.h + MediaQuery.of(context).padding.top,
              left: 16.w,
              right: 16.w,
              child: Center(
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(20.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.directions_bus_rounded,
                        color: AppTheme.colorSecondary,
                        size: 18,
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        reservation.trip?.bus?.license ?? "",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          // Live Tracking Card
          DirectionPositioned(
            bottom: 16.h + MediaQuery.of(context).padding.bottom,
            left: 16.w,
            right: 16.w,
            child: LiveTrackingCard(
              reservation: reservation,
              isTripStarted: isTripStarted,
              busLat: busLat,
              busLng: busLng,
              onViewFullRoute: () async {
                await adjustBounds(force: true);
              },
              onCallDriver: () {
                callDriver();
              },
            ),
          ),
          (isTripStarted && !isLiveLocationAvailable) ? Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: EdgeInsets.only(bottom: 340.h),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: Colors.orange.shade800,
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Text(
                translation(context)?.liveTrackingNotAvailable ?? "Live tracking is not available yet",
                style: AppTheme.textWhiteMedium,
              ),
            ),
          ) : Container(),
        ],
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
    String title = "";
    if (widget.startDate != null && widget.startTime != null) {
      title = "${widget.startDate!}  ${widget.startTime!}";
    } else {
      title = translation(context)?.trackBus ?? "Track Bus";
    }
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: buildAppBar(context, title, textDirection: TextDirection.ltr),
      body: Consumer<ThisApplicationViewModel>(
          builder: (context, thisAppModel, child) {
            return displayRouteMap(thisAppModel);
          }),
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
        Fluttertoast.showToast(
          msg: "Driver's phone number not available",
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          timeInSecForIosWeb: 1,
          backgroundColor: AppTheme.primary,
          textColor: Colors.white,
          fontSize: 16.0,
        );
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
