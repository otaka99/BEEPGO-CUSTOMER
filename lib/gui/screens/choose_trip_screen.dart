
import 'package:beepgo_customer/gui/screens/pay_for_trip_screen.dart';
import 'package:beepgo_customer/gui/widgets/direction_positioned.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/model/place.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/app_bar.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/size_config.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter_dash/flutter_dash.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart' as intl;
import 'package:provider/provider.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:beepgo_customer/model/stop.dart';
import 'package:beepgo_customer/model/trip_match_result.dart';
import 'package:beepgo_customer/services/access_time_estimator.dart';
import 'package:beepgo_customer/services/trip_fare_service.dart';
import 'package:geolocator/geolocator.dart';

import '../../connection/response/trip_search_response.dart';
import '../../connection/response/trip_search_v2_response.dart';
import '../../connection/all_apis.dart';
import '../../model/trip.dart';
import '../../model/route_info.dart';
import '../../model/reservation.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';
import '../widgets/shimmers.dart';

class ChooseTripScreen extends StatefulWidget {

  final Place? startPlace, destinationPlace;
  final DateTime? time;
  final String? selectedPeriod;

  const ChooseTripScreen({Key? key, this.startPlace, this.destinationPlace, this.time, this.selectedPeriod}) : super(key: key);

  @override
  ChooseTripScreenState createState() => ChooseTripScreenState();
}

class ChooseTripScreenState extends State<ChooseTripScreen> {
  ThisApplicationViewModel thisAppModel =
      serviceLocator<ThisApplicationViewModel>();

  Locale _locale = const Locale('en', '');

  int _matchRequestVersion = 0;
  List<TripMatchResult> _matchResults = [];
  bool _isLoadingMatches = false;
  List<TripSearchResult>? _lastMappedResults;
  LatLng? _currentUserLocation;
  String _selectedPeriod = 'earlyDay';
  DateTime _selectedDate = DateTime.now();

  Future<void> _fetchUserLocationOnce() async {
    if (_currentUserLocation != null) return;
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (serviceEnabled) {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
          Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
            timeLimit: const Duration(seconds: 4),
          );
          _currentUserLocation = LatLng(position.latitude, position.longitude);
        }
      }
    } catch (_) {
      // catch silently to prevent repeated dialogs or popups
    }
  }

  Future<void> _loadMatchResults(List<TripSearchResult> results) async {
    _matchRequestVersion++;
    final int currentVersion = _matchRequestVersion;

    setState(() {
      _isLoadingMatches = true;
    });

    _lastMappedResults = results;

    // 1. Fetch location once if not already fetched
    await _fetchUserLocationOnce();

    if (!mounted || _matchRequestVersion != currentVersion) return;

    List<TripMatchResult> mapped = [];
    final fareService = serviceLocator<TripFareService>();
    final estimator = serviceLocator<AccessTimeEstimator>();

    for (var res in results) {
      if (!mounted || _matchRequestVersion != currentVersion) return;

      // calculate fare
      final fare = fareService.calculateFare(
        pickupStop: res.startStop,
        dropoffStop: res.endStop,
        route: res.route,
        distanceKm: res.distance,
        trip: res.trip,
        searchResultPrice: res.price,
      );

      // calculate access time to pickupStop
      double? distanceToPickupMeters;
      int? walkingMinutes;
      int? drivingMinutes;

      if (_currentUserLocation != null && res.startStop != null) {
        final pickupLat = Tools.parseDouble(res.startStop!.lat);
        final pickupLng = Tools.parseDouble(res.startStop!.lng);
        if (pickupLat != null && pickupLng != null) {
          final estimate = estimator.estimate(
            userLocation: _currentUserLocation,
            destination: LatLng(pickupLat, pickupLng),
          );
          if (estimate != null) {
            distanceToPickupMeters = estimate.distanceMeters;
            walkingMinutes = estimate.walkingMinutes;
            drivingMinutes = estimate.drivingMinutes;
          }
        }
      }

      // Find indices in route stops
      int pickupStopIndex = -1;
      int dropoffStopIndex = -1;
      final routeStops = res.route?.stops ?? res.trip?.route?.stops ?? [];
      
      if (res.startStop != null) {
        pickupStopIndex = routeStops.indexWhere((s) {
          final stopId = s is Map ? s['id'] : (s is Stop ? s.id : null);
          return stopId == res.startStop!.id;
        });
      }
      if (res.endStop != null) {
        dropoffStopIndex = routeStops.indexWhere((s) {
          final stopId = s is Map ? s['id'] : (s is Stop ? s.id : null);
          return stopId == res.endStop!.id;
        });
      }

      // calculate access time from dropoffStop to destination
      double? distanceFromDropoffToDestinationMeters;
      int? walkingMinutesFromDropoff;
      int? drivingMinutesFromDropoff;

      if (res.endStop != null && widget.destinationPlace?.latitude != null && widget.destinationPlace?.longitude != null) {
        final dropoffLat = Tools.parseDouble(res.endStop!.lat);
        final dropoffLng = Tools.parseDouble(res.endStop!.lng);
        if (dropoffLat != null && dropoffLng != null) {
          final estimate = estimator.estimate(
            userLocation: LatLng(dropoffLat, dropoffLng),
            destination: LatLng(widget.destinationPlace!.latitude!, widget.destinationPlace!.longitude!),
          );
          if (estimate != null) {
            distanceFromDropoffToDestinationMeters = estimate.distanceMeters;
            walkingMinutesFromDropoff = estimate.walkingMinutes;
            drivingMinutesFromDropoff = estimate.drivingMinutes;
          }
        }
      }

      mapped.add(TripMatchResult(
        tripSearchResult: res,
        trip: res.trip,
        route: res.route,
        pickupStop: res.startStop,
        dropoffStop: res.endStop,
        pickupStopIndex: pickupStopIndex,
        dropoffStopIndex: dropoffStopIndex,
        distanceToPickupMeters: distanceToPickupMeters,
        walkingMinutesToPickup: walkingMinutes,
        drivingMinutesToPickup: drivingMinutes,
        estimatedFare: fare,
        availableSeats: res.availableSeats ?? 0,
        distanceFromDropoffToDestinationMeters: distanceFromDropoffToDestinationMeters,
        walkingMinutesFromDropoffToDestination: walkingMinutesFromDropoff,
        drivingMinutesFromDropoffToDestination: drivingMinutesFromDropoff,
      ));
    }

    if (mounted && _matchRequestVersion == currentVersion) {
      setState(() {
        _matchResults = mapped;
        _isLoadingMatches = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.time ?? DateTime.now();
    _selectedPeriod = widget.selectedPeriod ?? 'earlyDay';
    getLocale().then((locale) {
      setState(() {
        _locale = locale;
      });
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchV2Trips();
    });
  }

  void _fetchV2Trips() {
    thisAppModel.getTripSearchV2Endpoint(
      widget.startPlace?.address,
      widget.destinationPlace?.address,
      widget.startPlace?.latitude,
      widget.startPlace?.longitude,
      widget.destinationPlace?.latitude,
      widget.destinationPlace?.longitude,
      _selectedDate,
    );
  }

  Widget displayAllTripSearchResults() {
    return Scaffold(
      appBar: buildAppBar(context, translation(context)?.chooseYourTrip ?? 'Choose your trip'),
      body: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Consumer<ThisApplicationViewModel>(
            builder: (context, thisApplicationViewModel, child) {
              return displayTripSearchResults(context)!;
            },
          )),
    );
  }

  void _onDateChanged(DateTime date) {
    setState(() {
      _selectedDate = date;
      _fetchV2Trips();
    });
  }

  Widget _buildDateFilterRow() {
    final now = DateTime.now();
    final List<Map<String, dynamic>> dateItems = [
      {"label": translation(context)?.today ?? "Today", "date": now},
      {"label": translation(context)?.tomorrow ?? "Tomorrow", "date": now.add(const Duration(days: 1))},
      {
        "label": intl.DateFormat('E d', Localizations.localeOf(context).languageCode).format(now.add(const Duration(days: 2))),
        "date": now.add(const Duration(days: 2))
      },
      {
        "label": intl.DateFormat('E d', Localizations.localeOf(context).languageCode).format(now.add(const Duration(days: 3))),
        "date": now.add(const Duration(days: 3))
      },
    ];

    int selectedDateIndex = -1;
    for (int i = 0; i < dateItems.length; i++) {
      final itemDate = dateItems[i]["date"] as DateTime;
      if (itemDate.year == _selectedDate.year &&
          itemDate.month == _selectedDate.month &&
          itemDate.day == _selectedDate.day) {
        selectedDateIndex = i;
        break;
      }
    }

    if (selectedDateIndex == -1) {
      dateItems.add({
        "label": intl.DateFormat('E d', Localizations.localeOf(context).languageCode).format(_selectedDate),
        "date": _selectedDate,
      });
      selectedDateIndex = dateItems.length - 1;
    }

    return Container(
      padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 8.w),
      height: 54.h,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: dateItems.length,
        itemBuilder: (context, index) {
          final item = dateItems[index];
          final isSelected = selectedDateIndex == index;
          return GestureDetector(
            onTap: () {
              if (!isSelected) {
                _onDateChanged(item["date"] as DateTime);
              }
            },
            child: Container(
              margin: EdgeInsets.only(right: 8.w),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFF5A114) : const Color(0xFFEFF4FF),
                borderRadius: BorderRadius.circular(12.r),
              ),
              alignment: Alignment.center,
              child: Text(
                item["label"] as String,
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFF082C69),
                  fontSize: 13.sp,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyStateForFilters() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(20.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              "assets/images/no_bus.png",
              height: MediaQuery.of(context).orientation == Orientation.landscape ? 50 : 150,
            ),
            SizedBox(height: 20.h),
            Text(
              "لا توجد رحلات مناسبة بين موقعك ووجهتك في الوقت المحدد",
              style: AppTheme.caption,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget displayTripSearchResults(BuildContext context) {
    final bool isNetworkLoading = thisAppModel.tripSearchLoadingState.inLoading();
    final bool hasNetworkError = thisAppModel.tripSearchLoadingState.loadError != null;

    Widget bodyWidget;

    if (isNetworkLoading) {
      bodyWidget = Shimmers(
        options: ShimmerOptions().vListOptions(3),
      );
    } else if (hasNetworkError) {
      bodyWidget = Center(
        child: Padding(
          padding: EdgeInsets.all(20.r),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                "assets/images/no_bus.png",
                height: MediaQuery.of(context).orientation == Orientation.landscape ? 50 : 150,
              ),
              SizedBox(height: 20.h),
              Text(
                "تعذر تحميل الرحلات، حاول مرة أخرى",
                style: AppTheme.caption,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 20.h),
              ElevatedButton(
                onPressed: () {
                  _fetchV2Trips();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
                child: Text(
                  "حاول مرة أخرى",
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      final filteredList = _filteredV2MatchResults;
      if (filteredList.isEmpty) {
        bodyWidget = _buildEmptyStateForFilters();
      } else {
        bodyWidget = ListView.builder(
          itemCount: filteredList.length,
          itemBuilder: (context, index) {
            final item = filteredList[index];
            return _buildV2TripCard(context, item);
          },
        );
      }
    }

    return Column(
      children: [
        _buildDateFilterRow(),
        _buildTimePeriodFilterRow(),
        Expanded(child: bodyWidget),
      ],
    );
  }

  Widget _buildV2TripCard(BuildContext context, TripSearchV2Item item) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final String formattedStartTime = Tools.formatEstimatedTime(Tools.formatTimeLocalized(
        item.pickupPlannedTime, Localizations.localeOf(context).languageCode));
    final String formattedEndTime = Tools.formatEstimatedTime(Tools.formatTimeLocalized(
        item.dropoffPlannedTime, Localizations.localeOf(context).languageCode));

    final priceText = Tools.formatPrice(
            thisAppModel, item.price, Localizations.localeOf(context).languageCode) ??
        "${item.price ?? 0} EGP";

    final String seatsText;
    if (item.availableSeats == null) {
      seatsText = isArabic ? "متاح للحجز" : "Available";
    } else {
      seatsText = isArabic
          ? "${item.availableSeats} مقعد متاح"
          : "${item.availableSeats} seats left";
    }

    String formatDist(double? distKm, bool isDestination) {
      if (distKm == null || distKm == 0) {
        return isArabic
            ? (isDestination ? "تبعد 0 متر عن وجهتك" : "تبعد 0 متر")
            : (isDestination ? "0 meters from destination" : "0 meters away");
      }
      String distStr;
      if (distKm < 1.0) {
        int meters = (distKm * 1000).round();
        distStr = isArabic ? "$meters متر" : "$meters meters";
      } else {
        distStr = isArabic ? "${distKm.toStringAsFixed(1)} كم" : "${distKm.toStringAsFixed(1)} km";
      }
      if (isArabic) {
        return isDestination ? "تبعد $distStr عن وجهتك" : "تبعد $distStr";
      } else {
        return isDestination ? "$distStr from destination" : "$distStr away";
      }
    }

    String pickupText = isArabic
        ? "اركب من محطة ${item.pickupStop?.name ?? ''}"
        : "Board at ${item.pickupStop?.name ?? ''}";
    String dropoffText = isArabic
        ? "انزل في محطة ${item.dropoffStop?.name ?? ''}"
        : "Get off at ${item.dropoffStop?.name ?? ''}";

    Widget ticketWidget = Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item.routeName ?? '',
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontSize: 15.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (item.isRoundTrip) ...[
                      SizedBox(width: 8.w),
                      const RoundTripBadge(compact: true),
                    ],
                  ],
                ),
                SizedBox(height: 8.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Text(
                          formattedStartTime,
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8.w),
                          child: Icon(Icons.arrow_forward_rounded,
                              color: AppTheme.colorSecondary, size: 16.sp),
                        ),
                        Text(
                          formattedEndTime,
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: const Divider(height: 1, color: AppTheme.lightGrey),
          ),

          Padding(
            padding: EdgeInsets.all(16.r),
            child: Row(
              children: [
                Column(
                  children: [
                    Container(
                      width: 10.w,
                      height: 10.h,
                      decoration: const BoxDecoration(
                        color: AppTheme.colorSecondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Container(
                      width: 2.w,
                      height: 48.h,
                      color: AppTheme.lightGrey,
                    ),
                    Container(
                      width: 10.w,
                      height: 10.h,
                      decoration: const BoxDecoration(
                        color: AppTheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pickupText,
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        formatDist(item.pickupDistanceKm, false),
                        style: TextStyle(
                          color: AppTheme.normalGrey,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 10.h),
                      Text(
                        dropoffText,
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        formatDist(item.dropoffDistanceKm, true),
                        style: TextStyle(
                          color: AppTheme.normalGrey,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded,
                    color: AppTheme.primary, size: 16),
              ],
            ),
          ),

          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: const Divider(height: 1, color: AppTheme.lightGrey),
          ),

          Padding(
            padding: EdgeInsets.all(16.r),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.airline_seat_recline_normal_rounded,
                        color: AppTheme.colorSecondary, size: 20.sp),
                    SizedBox(width: 4.w),
                    Text(
                      seatsText,
                      style: TextStyle(
                        color: AppTheme.colorSecondary,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(color: AppTheme.gold, width: 1.5.w),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      priceText,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: () async {
        if (item.price == null) {
          showErrorToast(
            context,
            translation(context)?.priceUnavailableBooking ??
                "Price unavailable, cannot complete booking.",
          );
          return;
        }

        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          },
        );

        Trip? fetchedTrip;
        try {
          if (item.plannedTripId != null && thisAppModel.apiToken != null) {
            final allApis = serviceLocator<AllApis>();
            fetchedTrip = await allApis.getPlannedTripDetails(
                thisAppModel.apiToken!, item.plannedTripId);
          }
        } catch (e) {
          if (kDebugMode) {
            print("Failed to fetch planned trip details: $e");
          }
        } finally {
          if (mounted) {
            Navigator.of(context, rootNavigator: true).pop();
          }
        }

        if (!mounted) return;

        int previousCount = 0;
        for (Reservation reservation in thisAppModel.activeReservations) {
          if (reservation.trip?.id == item.plannedTripId) {
            previousCount++;
          }
          if (thisAppModel.settings != null &&
              thisAppModel.settings?.maxReservationsPerTrip != null &&
              previousCount >= thisAppModel.settings!.maxReservationsPerTrip!) {
            showErrorToast(
                context,
                translation(context)?.youHaveExceedAllowedReservationsForThisTrip ??
                    "You have exceed allowed reservations for this trip.");
            return;
          }
        }

        final startStop = Stop(
          id: item.pickupStop?.id,
          name: item.pickupStop?.name,
          lat: item.pickupStop?.lat?.toString(),
          lng: item.pickupStop?.lng?.toString(),
        );

        final endStop = Stop(
          id: item.dropoffStop?.id,
          name: item.dropoffStop?.name,
          lat: item.dropoffStop?.lat?.toString(),
          lng: item.dropoffStop?.lng?.toString(),
        );

        final routeInfo = fetchedTrip?.route ??
            RouteInfo(
              id: item.routeId,
              name: item.routeName,
            );

        if (kDebugMode) {
          debugPrint('[Trip Selection] selected plannedTripId: ${item.plannedTripId}');
          debugPrint('[Trip Selection] selected tripSearchResultId: ${item.tripSearchResultId}');
        }

        final tripSearchResult = TripSearchResult(
          id: item.tripSearchResultId,
          distanceToStartStop: item.pickupDistanceKm,
          distanceToEndStop: item.dropoffDistanceKm,
          route: routeInfo,
          startStop: startStop,
          endStop: endStop,
          distanceToEndPoint: item.dropoffDistanceKm,
          endPoint: item.dropoffStop?.lat != null && item.dropoffStop?.lng != null
              ? LatLng(item.dropoffStop!.lat!, item.dropoffStop!.lng!)
              : null,
          trip: fetchedTrip ??
              Trip(
                id: item.plannedTripId,
                parentTripId: item.tripId,
                routeId: item.routeId,
                route: routeInfo,
              ),
          price: item.price,
          distance: 0.0,
          plannedStartTime: item.pickupPlannedTime,
          plannedStartDate: item.plannedDate,
          plannedEndTime: item.dropoffPlannedTime,
          availableSeats: item.availableSeats,
        );

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PayForTripScreen(
              tripSearchResult: tripSearchResult,
              startPlace: widget.startPlace,
              destinationPlace: widget.destinationPlace,
              seat: null,
            ),
          ),
        );
      },
      child: ticketWidget,
    );
  }
  void showErrorToast(BuildContext context, String s) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(s),
      duration: const Duration(seconds: 3),
    ));
  }
  Widget failedScreen(BuildContext context, FailState failState) {
    return Stack(children: [
      Positioned.fill(
        child: Align(
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              Container(),
            ],
          ),
        ),
      ),
      Container(
        constraints: BoxConstraints(
          minHeight: Tools.getScreenHeight(context) - 150,
        ),
        child: Center(
          child: onFailRequest(context, failState),
        ),
      )
    ]);
  }

  Widget emptyScreen() {
    return Stack(children: [
      Positioned.fill(
        child: Align(
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              Container(),
            ],
          ),
        ),
      ),
      DirectionPositioned(
        top: 20.h,
        left: 10.w,
        right: 10.w,
        bottom: 10.h,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              "assets/images/no_bus.png",
              height:
                  MediaQuery.of(context).orientation == Orientation.landscape
                      ? 50
                      : 150,
            ),
            Padding(
              padding: EdgeInsets.only(top: 30.h),
              child: Column(
                children: [
                  Text(
                    translation(context)?.noTripsMatchYourSearch ?? "Oops... There aren't any trip that match your search.",
                    style: AppTheme.caption,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 30.h),
                ],
              ),
            ),
          ],
        ),
      ),
    ]);
  }

  @override
  Widget build(context) {
    return displayAllTripSearchResults();
  }

  displaySegmentIcon(IconData? icon, {String? text, double? height}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        Icon(icon, color: AppTheme.colorSecondary),
        SizedBox(height: height?? 20.h,),
        Text(text ?? "", style: AppTheme.bold14Grey60,),
        SizedBox(height: height?? 10.h,),
      ],
    );
  }
  displaySegmentDash(width, {String? text, double? height}) {
    return
      Column(
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        Dash(
            direction: Axis.horizontal,
            length: SizeConfig.screenWidth! * width,
            dashColor: Colors.grey),
        SizedBox(height: height?? 10.h,),
        Text(text ?? "", style: AppTheme.bold14Grey60,),
        SizedBox(height: height?? 10.h,),
      ],
    );
  }
  displayTripLine(BuildContext context, TripSearchResult allTripSearchResult) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        displaySegmentIcon(Icons.directions_walk),
        displaySegmentDash(0.02, text: "${Tools.formatDouble(allTripSearchResult.distanceToStartStop)} km"),
        displaySegmentIcon(Icons.location_on_outlined, text: "1:15 pm"),
        displaySegmentDash(0.05),
        displaySegmentIcon(Icons.directions_bus, text: "${Tools.formatDouble(allTripSearchResult.distance)} km"),
        displaySegmentDash(0.05),
        displaySegmentIcon(Icons.location_on_outlined, text: "3:15 pm"),
        displaySegmentDash(0.02, text: "${Tools.formatDouble(allTripSearchResult.distanceToEndPoint)} km"),
        displaySegmentIcon(Icons.directions_walk),
      ],
    );
  }

  displayTripLineVertical(BuildContext context, TripSearchResult allTripSearchResult) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.directions_walk, color: AppTheme.colorSecondary,),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Dash(
                direction: Axis.vertical,
                length: SizeConfig.screenHeight! * 0.03,
                dashColor: Colors.grey),
            SizedBox(width: 10.w,),
            Text("${Tools.formatDouble(allTripSearchResult.distanceToStartStop!)} km"
              , style: AppTheme.bold14Grey60,),
          ],
        ),
        Row(
          children: [
            const Icon(Icons.location_on_outlined, color: AppTheme.colorSecondary,),
            SizedBox(width: 10.w,),
            Text("1:15 pm", style: AppTheme.bold14Grey60,),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Dash(
                direction: Axis.vertical,
                length: SizeConfig.screenHeight! * 0.03,
                dashColor: Colors.grey),
            SizedBox(width: 10.w,),
          ],
        ),
        Row(
          children: [
            const Icon(Icons.directions_bus, color: AppTheme.colorSecondary,),
            SizedBox(width: 10.w,),
            Text("${Tools.formatDouble(allTripSearchResult.distance!)} km"
              , style: AppTheme.bold14Grey60,),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Dash(
                direction: Axis.vertical,
                length: SizeConfig.screenHeight! * 0.03,
                dashColor: Colors.grey),
            SizedBox(width: 10.w,),
          ],
        ),
        Row(
          children: [
            const Icon(Icons.location_on_outlined, color: AppTheme.colorSecondary,),
            SizedBox(width: 10.w,),
            Text("3:15 pm", style: AppTheme.bold14Grey60,),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Dash(
                direction: Axis.vertical,
                length: SizeConfig.screenHeight! * 0.03,
                dashColor: Colors.grey),
            SizedBox(width: 10.w,),
            Text("${Tools.formatDouble(allTripSearchResult.distanceToEndPoint!)} km"
              , style: AppTheme.bold14Grey60,),
          ],
        ),
        const Icon(Icons.directions_walk, color: AppTheme.colorSecondary,),
      ],
    );
  }

  Widget _buildTimePeriodFilterRow() {
    final l10n = translation(context);
    final List<Map<String, String>> periods = [
      {"key": "earlyDay", "label": l10n?.earlyDay ?? "Early Day"},
      {"key": "midday", "label": l10n?.midday ?? "Midday"},
      {"key": "lateDay", "label": l10n?.lateDay ?? "Late Day"},
    ];

    return Container(
      padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 4.w),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: periods.map((period) {
          final isSelected = _selectedPeriod == period["key"];
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedPeriod = period["key"]!;
                });
              },
              child: Container(
                margin: EdgeInsets.symmetric(horizontal: 4.w),
                padding: EdgeInsets.symmetric(vertical: 10.h),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFF5A114) : const Color(0xFFEFF4FF),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                alignment: Alignment.center,
                child: Text(
                  period["label"]!,
                  style: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF082C69),
                    fontSize: 12.sp,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget emptyScreenForPeriod() {
    return Stack(children: [
      Positioned.fill(
        child: Align(
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              Container(),
            ],
          ),
        ),
      ),
      DirectionPositioned(
        top: 20.h,
        left: 10.w,
        right: 10.w,
        bottom: 10.h,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              "assets/images/no_bus.png",
              height:
                  MediaQuery.of(context).orientation == Orientation.landscape
                      ? 50
                      : 150,
            ),
            Padding(
              padding: EdgeInsets.only(top: 30.h),
              child: Column(
                children: [
                  Text(
                    translation(context)?.noTripsInSelectedPeriod ?? "No trips found in this time period",
                    style: AppTheme.caption,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 30.h),
                ],
              ),
            ),
          ],
        ),
      ),
    ]);
  }

  bool isTripInPeriod(String? startTimeStr, String period) {
    if (startTimeStr == null || startTimeStr.isEmpty) return false;
    try {
      final parts = startTimeStr.split(":");
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final totalMinutes = hour * 60 + minute;
      
      if (period == 'earlyDay') {
        return totalMinutes >= 360 && totalMinutes <= 690;
      } else if (period == 'midday') {
        return totalMinutes > 690 && totalMinutes <= 1080;
      } else if (period == 'lateDay') {
        return totalMinutes > 1080 && totalMinutes < 1440;
      }
    } catch (_) {}
    return false;
  }

  List<TripSearchV2Item> get _filteredV2MatchResults {
    return thisAppModel.tripSearchV2Results.where((item) {
      return isTripInPeriod(item.pickupPlannedTime, _selectedPeriod);
    }).toList();
  }

  List<TripMatchResult> get _filteredMatchResults {
    return _matchResults.where((match) {
      final startTimeStr = match.tripSearchResult.plannedStartTime;
      return isTripInPeriod(startTimeStr, _selectedPeriod);
    }).toList();
  }

  Widget buildAccessTimeChip(int? walkingMinutes, int? drivingMinutes) {
    if (walkingMinutes == null && drivingMinutes == null) {
      return const SizedBox.shrink();
    }
    final l10n = translation(context);
    String text = "";
    IconData icon = Icons.directions_walk_rounded;
    if (walkingMinutes != null) {
      text = "$walkingMinutes ${l10n?.mins ?? 'mins'}";
      icon = Icons.directions_walk_rounded;
    } else if (drivingMinutes != null) {
      text = "$drivingMinutes ${l10n?.mins ?? 'mins'}";
      icon = Icons.directions_car_rounded;
    }
    return Container(
      margin: EdgeInsets.only(top: 4.h),
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: AppTheme.lightGrey.withOpacity(0.4),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.sp, color: AppTheme.normalGrey),
          SizedBox(width: 4.w),
          Text(
            text,
            style: TextStyle(
              fontSize: 10.sp,
              color: AppTheme.normalGrey,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  verticalTimeLine(TripSearchResult allTripSearchResult) {
    return SizedBox(
      width: SizeConfig.screenWidth! * 0.31,
      child: Row(
        children: [
          Column(
            children: [
              const Icon(Icons.directions_walk, color: Colors.grey,),
              SizedBox(height: SizeConfig.screenHeight! * 0.09,),
              const Icon(Icons.directions_walk, color: Colors.grey,),
            ],
          ),
          Column(
            children: [
              Dash(
                  direction: Axis.vertical,
                  length: SizeConfig.screenHeight! * 0.025,
                  dashColor: Colors.grey),
              const Icon(Icons.location_on_outlined, color: Colors.green,),
              Dash(
                  direction: Axis.vertical,
                  length: SizeConfig.screenHeight! * 0.04,
                  dashColor: Colors.grey),
              const Icon(Icons.location_on_outlined, color: Colors.grey,),
              Dash(
                  direction: Axis.vertical,
                  length: SizeConfig.screenHeight! * 0.025,
                  dashColor: Colors.grey),
            ],
          ),
          SizedBox(width: SizeConfig.screenWidth! * 0.01,),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Text("${Tools.formatDouble(allTripSearchResult.distanceToStartStop!)} km"
                , style: AppTheme.normal14Grey40,),
              SizedBox(height: SizeConfig.screenHeight! * 0.005,),
              Text("1:15 pm", style: AppTheme.bold14Black,),
              SizedBox(height: SizeConfig.screenHeight! * 0.045,),
              Text("3:15 pm", style: AppTheme.bold14Black,),
              SizedBox(height: SizeConfig.screenHeight! * 0.005,),
              Text("${Tools.formatDouble(allTripSearchResult.distanceToEndPoint!)} km"
                , style: AppTheme.normal14Grey40,),
            ],
          )
        ],
      ),
    );
  }
}

