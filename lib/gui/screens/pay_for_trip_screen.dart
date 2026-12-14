
import 'dart:async';
import 'dart:math';

import 'package:beepgo_customer/connection/response/trip_search_response.dart';
import 'package:beepgo_customer/connection/response/prepare_booking_response.dart';
import 'package:beepgo_customer/model/place.dart';
import 'package:beepgo_customer/model/stop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:beepgo_customer/gui/widgets/app_bar.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/services/trip_fare_service.dart';
import 'package:beepgo_customer/services/route_segment_matcher.dart';
import 'package:beepgo_customer/gui/screens/set_location_on_map_screen.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/utils/time_utils.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:intl/intl.dart' as intl;
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../model/constant.dart';
import '../../model/seat.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/gui/widgets/subscription_payment_summary_card.dart';
import 'reservations_screen.dart';
import 'regular_subscription_success_screen.dart';
import 'package:beepgo_customer/connection/all_apis.dart';

enum PaymentFlowType { trip, subscriptionPass }

class PayForTripScreen extends StatefulWidget {
  final TripSearchResult? tripSearchResult;
  final Place? startPlace, destinationPlace;
  final Seat? seat;
  final bool isDirectBooking;
  final PrepareBookingResponse? prepareBookingResponse;
  final int seatsCount;

  // Subscription pass fields
  final SubscriptionSelectionState? subscriptionState;
  final SubscriptionQuote? subscriptionQuote;

  const PayForTripScreen({
    Key? key,
    this.tripSearchResult,
    this.startPlace,
    this.destinationPlace,
    this.seat,
    this.isDirectBooking = false,
    this.prepareBookingResponse,
    this.seatsCount = 1,
    this.subscriptionState,
    this.subscriptionQuote,
  }) : super(key: key);

  @override
  PayForTripScreenState createState() => PayForTripScreenState();
}

class PayForTripScreenState extends State<PayForTripScreen> {
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  PaymentFlowType get paymentFlowType => widget.subscriptionState != null ? PaymentFlowType.subscriptionPass : PaymentFlowType.trip;
  bool _useSubscriptionPass = false;
  SubscriptionPass? _matchingPass;
  bool _checkingPass = false;
  bool _isSubmittingSubscriptionPayment = false;
  SubscriptionPass? _pendingSubscriptionPass;

  GoogleMapController? _mapController;
  LatLng? _currentUserLocation;
  String _activeMapLayer = 'bus';

  Future<void> _fetchUserLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (serviceEnabled) {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
          Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
            timeLimit: const Duration(seconds: 4),
          );
          if (mounted) {
            setState(() {
              _currentUserLocation = LatLng(position.latitude, position.longitude);
            });
          }
        }
      }
    } catch (_) {}
  }

  BuildContext? myBuildContext;
  TextEditingController promoCodeTextEditingController = TextEditingController();
  PayMethod payMethod = PayMethod.CASH;
  String selectedPaymentOption = "Cash"; // Cash, Wallet, Credit Card, Apple Pay, Fawry
  late String _idempotencyKey;
  String _lastBookingSignature = '';

  static String _generateUuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20, 32)}';
  }

  void _regenerateIdempotencyKey() {
    _idempotencyKey = _generateUuidV4();
  }

  String _currentBookingSignature({
    required int? plannedTripId,
    required int? tripSearchResultId,
    required int? startStopId,
    required int? endStopId,
    required int seatsCount,
  }) {
    return '$plannedTripId|$tripSearchResultId|$startStopId|$endStopId|$seatsCount';
  }

  MapEntry<String, double>? _resolvedPriceEntry;

  Place? selectedStartPlace;
  Place? selectedDestinationPlace;
  Stop? matchedPickupStop;
  Stop? matchedDropoffStop;
  double? matchedDistanceKm;
  String? segmentError;
  int _selectedSeatsCount = 1;

  bool get _isFromToSelectorNeeded {
    return widget.startPlace == null || widget.destinationPlace == null;
  }

  double? get _resolvedPrice {
    if (paymentFlowType == PaymentFlowType.subscriptionPass) {
      return widget.subscriptionQuote?.price;
    }
    if (_useSubscriptionPass) {
      return 0.0;
    }
    if (_resolvedPriceEntry != null) {
      return _resolvedPriceEntry!.value;
    }
    final result = _findPrice();
    if (result != null) {
      _resolvedPriceEntry = result;
      return result.value;
    }
    return null;
  }

  MapEntry<String, double>? _findPrice() {
    if (_isFromToSelectorNeeded) {
      if (selectedStartPlace == null || selectedDestinationPlace == null || segmentError != null) {
        return null;
      }
    }

    final fareService = serviceLocator<TripFareService>();
    double? price;

    if (_isFromToSelectorNeeded && matchedPickupStop != null && matchedDropoffStop != null) {
      price = fareService.calculateFare(
        pickupStop: matchedPickupStop,
        dropoffStop: matchedDropoffStop,
        route: widget.tripSearchResult?.route ?? widget.tripSearchResult?.trip?.route,
        distanceKm: matchedDistanceKm,
        trip: widget.tripSearchResult?.trip,
        searchResultPrice: null,
      );
    } else {
      if (widget.prepareBookingResponse?.price != null) {
        price = double.tryParse(widget.prepareBookingResponse!.price.toString());
        if (price != null && price <= 0.0) {
          price = null;
        }
      }

      if (price == null && widget.tripSearchResult != null) {
        price = fareService.calculateFare(
          pickupStop: widget.tripSearchResult!.startStop,
          dropoffStop: widget.tripSearchResult!.endStop,
          route: widget.tripSearchResult!.route,
          distanceKm: widget.tripSearchResult!.distance,
          trip: widget.tripSearchResult!.trip,
          searchResultPrice: double.tryParse(widget.tripSearchResult!.price?.toString() ?? ''),
        );
      }
    }

    if (price != null) {
      return MapEntry("TripFareService.calculateFare", price);
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _selectedSeatsCount = widget.seatsCount > 0 ? widget.seatsCount : 1;
    _regenerateIdempotencyKey();
    _fetchUserLocation();
    thisAppModel.payForTripLoadingState.error = null;
    thisAppModel.payForTripLoadingState.loadError = null;
    thisAppModel.applyPromoCodeLoadingState.error = null;
    thisAppModel.promoCodeDiscount = null;

    selectedStartPlace = widget.startPlace;
    selectedDestinationPlace = widget.destinationPlace;

    if (selectedStartPlace != null || widget.tripSearchResult?.startStop != null || widget.prepareBookingResponse?.startStop != null) {
      matchedPickupStop = widget.tripSearchResult?.startStop ??
          widget.prepareBookingResponse?.startStop ??
          (selectedStartPlace != null
              ? Stop(
                  id: selectedStartPlace!.id,
                  name: selectedStartPlace!.name,
                  lat: selectedStartPlace!.latitude?.toString(),
                  lng: selectedStartPlace!.longitude?.toString(),
                  address: selectedStartPlace!.address,
                )
              : null);
    }
    if (selectedDestinationPlace != null || widget.tripSearchResult?.endStop != null || widget.prepareBookingResponse?.endStop != null) {
      matchedDropoffStop = widget.tripSearchResult?.endStop ??
          widget.prepareBookingResponse?.endStop ??
          (selectedDestinationPlace != null
              ? Stop(
                  id: selectedDestinationPlace!.id,
                  name: selectedDestinationPlace!.name,
                  lat: selectedDestinationPlace!.latitude?.toString(),
                  lng: selectedDestinationPlace!.longitude?.toString(),
                  address: selectedDestinationPlace!.address,
                )
              : null);
    }
    matchedDistanceKm = widget.tripSearchResult?.distance?.toDouble();

    final checkoutPtId = widget.prepareBookingResponse?.plannedTripId ?? widget.tripSearchResult?.trip?.id;
    final checkoutStartId = widget.prepareBookingResponse?.startStop?.id ?? widget.tripSearchResult?.startStop?.id ?? selectedStartPlace?.id ?? matchedPickupStop?.id;
    final checkoutStartName = widget.prepareBookingResponse?.startStop?.name ?? widget.tripSearchResult?.startStop?.name ?? selectedStartPlace?.name ?? matchedPickupStop?.name;
    final checkoutEndId = widget.prepareBookingResponse?.endStop?.id ?? widget.tripSearchResult?.endStop?.id ?? selectedDestinationPlace?.id ?? matchedDropoffStop?.id;
    final checkoutEndName = widget.prepareBookingResponse?.endStop?.name ?? widget.tripSearchResult?.endStop?.name ?? selectedDestinationPlace?.name ?? matchedDropoffStop?.name;
    if (kDebugMode) {
      debugPrint("[SHUTTLE_CHECKOUT] planned_trip_id=$checkoutPtId, start_stop_id=$checkoutStartId, start_stop_name=$checkoutStartName, end_stop_id=$checkoutEndId, end_stop_name=$checkoutEndName, seats_count=${widget.seatsCount}");
    }

    if (paymentFlowType == PaymentFlowType.subscriptionPass) {
      if (thisAppModel.onlinePaymentsEnabled) {
        payMethod = PayMethod.WALLET;
        selectedPaymentOption = "Wallet";
      } else {
        payMethod = PayMethod.CASH;
        selectedPaymentOption = "Cash";
      }
    } else if (!thisAppModel.onlinePaymentsEnabled) {
      payMethod = PayMethod.CASH;
      selectedPaymentOption = "Cash";
    }

    thisAppModel.addListener(_onViewModelChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tripSearchResultId = widget.prepareBookingResponse?.tripSearchResultId ?? widget.tripSearchResult?.id;
      if (paymentFlowType == PaymentFlowType.trip) {
        if (tripSearchResultId == null) {
          showErrorToast(context, translation(context)?.tripDetailsNotAvailable ?? "Trip details are incomplete, cannot book.");
          Navigator.of(context).pop();
        } else {
          final routeId = widget.prepareBookingResponse?.routeId ?? 
                          widget.tripSearchResult?.route?.id ?? 
                          widget.tripSearchResult?.trip?.routeId ?? 
                          widget.tripSearchResult?.trip?.route?.id;
          if (routeId != null) {
            thisAppModel.getRouteDetailsEndpoint(routeId);
          }
        }
      }

      if (paymentFlowType == PaymentFlowType.trip) {
        final hasSub = widget.tripSearchResult?.route?.availableForSubscription == true ||
                       widget.tripSearchResult?.trip?.route?.availableForSubscription == true;
        if (hasSub) {
          _loadActiveSubscriptionPasses();
        }
      }
    });
  }

  @override
  void dispose() {
    thisAppModel.removeListener(_onViewModelChanged);
    super.dispose();
  }

  void _onViewModelChanged() {
    if (mounted && thisAppModel.routeDetails != null && matchedPickupStop == null && _isFromToSelectorNeeded) {
      _recalculateSegment();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, thisApplicationViewModel, child) {
        myBuildContext = context;
        if (thisAppModel.applyPromoCodeLoadingState.loadingFinished() &&
            thisAppModel.applyPromoCodeLoadingState.error != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            showErrorToast(context, thisAppModel.applyPromoCodeLoadingState.error!);
            thisAppModel.applyPromoCodeLoadingState.error = null;
          });
        }
        if (thisAppModel.payForTripLoadingState.loadingFinished()) {
              final error = thisAppModel.payForTripLoadingState.error ?? 
                  (thisAppModel.payForTripLoadingState.loadError is String 
                      ? thisAppModel.payForTripLoadingState.loadError as String 
                      : null);
          if (error != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              showErrorToast(context, "${translation(context)?.paymentFailed ?? 'Payment failed'}: $error");
              thisAppModel.payForTripLoadingState.error = null;
              thisAppModel.payForTripLoadingState.loadError = null;
            });
          } else {
            _regenerateIdempotencyKey();
          }
        }
        return Scaffold(
          backgroundColor: AppTheme.backgroundColor,
          appBar: buildAppBar(context, paymentFlowType == PaymentFlowType.subscriptionPass ? (translation(context)?.confirmSubscription ?? 'Subscription') : (translation(context)?.bookTrip ?? 'Payment')),
          body: SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (paymentFlowType == PaymentFlowType.subscriptionPass) ...[
                    _buildSubscriptionPassSummaryCard(),
                  ] else ...[
                    _buildTripSummaryCard(),
                    SizedBox(height: 16.h),
                    _buildSeatSelectorCard(),
                    if (_isFromToSelectorNeeded) ...[
                      SizedBox(height: 16.h),
                      _buildFromToSelectorCard(),
                    ],
                    _buildMapSection(),
                  ],
                  SizedBox(height: 16.h),
                  if (!_useSubscriptionPass) ...[
                    _buildWalletBalanceCard(thisApplicationViewModel),
                    SizedBox(height: 24.h),
                    _buildPaymentMethodsSection(),
                    SizedBox(height: 24.h),
                    if (paymentFlowType != PaymentFlowType.subscriptionPass) ...[
                      _buildPromoCodeSection(thisApplicationViewModel),
                      SizedBox(height: 24.h),
                    ],
                  ] else ...[
                    _buildSubscriptionPassOption(),
                    SizedBox(height: 16.h),
                  ],
                  _buildPriceSummaryCard(thisApplicationViewModel),
                  SizedBox(height: 20.h),
                  _buildSecurityText(),
                  SizedBox(height: 24.h),
                  _buildConfirmButton(thisApplicationViewModel),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTripSummaryCard() {
    final bool isRtl = Localizations.localeOf(context).languageCode == 'ar';
    final String localeCode = Localizations.localeOf(context).languageCode;

    // 1. Route endpoints
    final startName = widget.prepareBookingResponse?.startStop?.name ??
        widget.tripSearchResult?.startStop?.name ??
        widget.startPlace?.name ??
        selectedStartPlace?.name ??
        matchedPickupStop?.name ??
        (isRtl ? 'نقطة الانطلاق' : 'Start Point');

    final endName = widget.prepareBookingResponse?.endStop?.name ??
        widget.tripSearchResult?.endStop?.name ??
        widget.destinationPlace?.name ??
        selectedDestinationPlace?.name ??
        matchedDropoffStop?.name ??
        (isRtl ? 'نقطة الوصول' : 'Dropoff Point');

    // 2. Formatted Date: "الثلاثاء 10 سبتمبر 2026" / "Tuesday 10 September 2026"
    String formattedDateText = "";
    final rawDateStr = widget.prepareBookingResponse?.plannedStartDate ??
        widget.tripSearchResult?.plannedStartDate ??
        widget.tripSearchResult?.trip?.plannedDate;

    if (rawDateStr != null && rawDateStr.isNotEmpty) {
      final parsedDt = TimeUtils.parseBackendEgyptTime(rawDateStr) ?? DateTime.tryParse(rawDateStr);
      if (parsedDt != null) {
        try {
          formattedDateText = Tools.toLatinDigits(intl.DateFormat('EEEE d MMMM yyyy', localeCode).format(parsedDt));
        } catch (_) {
          formattedDateText = rawDateStr;
        }
      } else {
        formattedDateText = rawDateStr;
      }
    }
    if (formattedDateText.isEmpty) {
      formattedDateText = isRtl ? "تاريخ محدد" : "Scheduled Date";
    }

    // 3. Pickup canonical time (وقت المغادرة)
    final rawPickupTime = widget.prepareBookingResponse?.plannedStartTime ??
        widget.tripSearchResult?.plannedStartTime ??
        widget.prepareBookingResponse?.startStop?.plannedTime ??
        matchedPickupStop?.plannedTime;

    String formattedPickupTime = "";
    if (rawPickupTime != null && rawPickupTime.toString().trim().isNotEmpty) {
      formattedPickupTime = Tools.formatEstimatedTime(Tools.formatTimeLocalized(rawPickupTime, localeCode));
    } else {
      formattedPickupTime = isRtl ? "8:00 ص ~" : "08:00 AM ~";
    }

    // 4. Dropoff canonical expected time (وقت الوصول المتوقع)
    String? rawDropoffTime = widget.prepareBookingResponse?.dropoffPlannedTime ??
        widget.prepareBookingResponse?.endStop?.plannedTime ??
        widget.tripSearchResult?.plannedEndTime ??
        widget.tripSearchResult?.endStop?.plannedTime ??
        matchedDropoffStop?.plannedTime;

    if (rawDropoffTime == null || rawDropoffTime.toString().trim().isEmpty) {
      // Fallback: check stops list if available
      final stopsList = widget.prepareBookingResponse?.stops;
      if (stopsList != null && stopsList.isNotEmpty) {
        final lastStop = stopsList.last;
        rawDropoffTime = lastStop.plannedTime;
      }
    }

    String formattedDropoffTime = "";
    if (rawDropoffTime != null && rawDropoffTime.toString().trim().isNotEmpty) {
      formattedDropoffTime = Tools.formatEstimatedTime(Tools.formatTimeLocalized(rawDropoffTime, localeCode));
    } else {
      formattedDropoffTime = isRtl ? "غير محدد" : "Not specified";
    }

    // 5. Trip type: display-only dummy text "ذهاب فقط"
    final tripTypeText = isRtl ? "ذهاب فقط" : "One Way";

    // 6. Seats count: _selectedSeatsCount
    final seatsText = isRtl
        ? "${Tools.formatNumber(_selectedSeatsCount, context)} ${_selectedSeatsCount == 1 ? 'مقعد' : _selectedSeatsCount == 2 ? 'مقعدين' : 'مقاعد'}"
        : "$_selectedSeatsCount ${_selectedSeatsCount == 1 ? 'Seat' : 'Seats'}";

    return Container(
      padding: EdgeInsets.all(18.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF082C69).withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          )
        ],
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Route Title & Pre-Payment Badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  "$startName ${isRtl ? '←' : '→'} $endName",
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: 10.w),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.12)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 13.sp,
                      color: AppTheme.primary,
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      "${isRtl ? 'تأكيد الحجز' : 'Booking Info'} • $tripTypeText",
                      style: TextStyle(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          const Divider(color: Color(0xFFEFF2F6), height: 1, thickness: 1),
          SizedBox(height: 16.h),

          // 6-Field Information Grid (2 columns x 3 rows)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Field 1: محطة الركوب
              Expanded(
                child: _buildSummaryGridItem(
                  icon: Icons.my_location_rounded,
                  iconColor: AppTheme.primary,
                  label: isRtl ? "محطة الركوب" : "Pickup Station",
                  value: startName,
                ),
              ),
              SizedBox(width: 12.w),
              // Field 2: محطة النزول
              Expanded(
                child: _buildSummaryGridItem(
                  icon: Icons.location_on_outlined,
                  iconColor: AppTheme.gold,
                  label: isRtl ? "محطة النزول" : "Drop-off Station",
                  value: endName,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Field 3: التاريخ
              Expanded(
                child: _buildSummaryGridItem(
                  icon: Icons.calendar_today_rounded,
                  iconColor: AppTheme.primary,
                  label: isRtl ? "التاريخ" : "Date",
                  value: formattedDateText,
                ),
              ),
              SizedBox(width: 12.w),
              // Field 4: وقت المغادرة
              Expanded(
                child: _buildSummaryGridItem(
                  icon: Icons.access_time_rounded,
                  iconColor: AppTheme.gold,
                  label: isRtl ? "وقت المغادرة" : "Pickup Time",
                  value: formattedPickupTime,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Field 5: وقت الوصول المتوقع
              Expanded(
                child: _buildSummaryGridItem(
                  icon: Icons.schedule_rounded,
                  iconColor: AppTheme.primary,
                  label: isRtl ? "وقت الوصول المتوقع" : "Expected Arrival",
                  value: formattedDropoffTime,
                ),
              ),
              SizedBox(width: 12.w),
              // Field 6: عدد المقاعد
              Expanded(
                child: _buildSummaryGridItem(
                  icon: Icons.airline_seat_recline_normal_rounded,
                  iconColor: AppTheme.gold,
                  label: isRtl ? "عدد المقاعد" : "Seat Count",
                  value: seatsText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryGridItem({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(6.r),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.08),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Icon(icon, size: 16.sp, color: iconColor),
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.sp,
                  color: AppTheme.normalGrey,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: 2.h),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.darkPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSeatSelectorCard() {
    final bool isRtl = Localizations.localeOf(context).languageCode == 'ar';
    final int? availSeats = widget.prepareBookingResponse?.availableSeats ?? widget.tripSearchResult?.availableSeats;
    final bool isUnassigned = (availSeats == null);

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.airline_seat_recline_normal_rounded, color: AppTheme.primary, size: 20.sp),
              SizedBox(width: 8.w),
              Text(
                isRtl ? "تحديد عدد المقاعد" : "Select Seats",
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          if (isUnassigned)
            Padding(
              padding: EdgeInsets.only(bottom: 10.h),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16.sp, color: AppTheme.primary),
                    SizedBox(width: 6.w),
                    Expanded(
                      child: Text(
                        isRtl
                            ? "متاح للحجز"
                            : "Available for booking",
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Padding(
              padding: EdgeInsets.only(bottom: 10.h),
              child: Text(
                isRtl
                    ? "المقاعد المتبقية في الحافلة: $availSeats"
                    : "Remaining vehicle capacity: $availSeats",
                style: TextStyle(
                  fontSize: 12.sp,
                  color: (availSeats <= 2) ? Colors.orange.shade800 : AppTheme.normalGrey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Wrap(
            spacing: 10.w,
            children: [1, 2, 3, 4].where((cnt) => isUnassigned || cnt <= availSeats).map((cnt) {
              final isSelected = _selectedSeatsCount == cnt;
              return ChoiceChip(
                label: Text(
                  "$cnt ${isRtl ? (cnt == 1 ? 'مقعد' : cnt == 2 ? 'مقعدين' : 'مقاعد') : (cnt == 1 ? 'Seat' : 'Seats')}",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isSelected ? Colors.white : AppTheme.primary,
                  ),
                ),
                selected: isSelected,
                selectedColor: AppTheme.primary,
                backgroundColor: const Color(0xFFF1F5F9),
                onSelected: (selected) {
                  if (selected) {
                    setState(() {
                      if (_selectedSeatsCount != cnt) {
                        _selectedSeatsCount = cnt;
                        _regenerateIdempotencyKey();
                      }
                    });
                  }
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildFromToSelectorCard() {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
        border: Border.all(color: const Color(0xFFEFF2F6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            translation(context)?.selectOriginAndDestinationToCalculateFare ?? "Select Stations",
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
              color: AppTheme.primary,
            ),
          ),
          SizedBox(height: 16.h),
          // Start Place Selector
          InkWell(
            onTap: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SetLocationOnMapScreen(
                    action: "SetAddress",
                    currentPlace: selectedStartPlace,
                  ),
                ),
              );
              if (result != null && result is Place) {
                selectedStartPlace = result;
                _recalculateSegment();
              }
            },
            child: Row(
              children: [
                Icon(Icons.radio_button_checked, color: AppTheme.gold, size: 20.sp),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        translation(context)?.from ?? "From",
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: AppTheme.normalGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        selectedStartPlace?.name ?? selectedStartPlace?.address ?? (translation(context)?.origin ?? "Select pickup point"),
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                          color: selectedStartPlace != null ? AppTheme.primary : AppTheme.normalGrey.withOpacity(0.6),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppTheme.normalGrey, size: 20.sp),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.only(left: 9.w, top: 4.h, bottom: 4.h),
            child: Container(
              width: 2.w,
              height: 20.h,
              color: AppTheme.lightGrey,
            ),
          ),
          // Destination Place Selector
          InkWell(
            onTap: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SetLocationOnMapScreen(
                    action: "SetAddress",
                    currentPlace: selectedDestinationPlace,
                  ),
                ),
              );
              if (result != null && result is Place) {
                selectedDestinationPlace = result;
                _recalculateSegment();
              }
            },
            child: Row(
              children: [
                Icon(Icons.location_on, color: AppTheme.colorSecondary, size: 20.sp),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        translation(context)?.to ?? "To",
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: AppTheme.normalGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        selectedDestinationPlace?.name ?? selectedDestinationPlace?.address ?? (translation(context)?.destination ?? "Select drop-off point"),
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                          color: selectedDestinationPlace != null ? AppTheme.primary : AppTheme.normalGrey.withOpacity(0.6),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppTheme.normalGrey, size: 20.sp),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _recalculateSegment() {
    _resolvedPriceEntry = null; // Invalidate cache
    if (selectedStartPlace == null || selectedDestinationPlace == null) {
      setState(() {
        matchedPickupStop = null;
        matchedDropoffStop = null;
        matchedDistanceKm = null;
        segmentError = null;
      });
      return;
    }

    final rawStops = thisAppModel.routeDetails?.stops;
    if (rawStops == null || rawStops.isEmpty) {
      setState(() {
        matchedPickupStop = null;
        matchedDropoffStop = null;
        matchedDistanceKm = null;
        segmentError = "Route details not loaded yet.";
      });
      return;
    }

    List<Stop> stopsList = [];
    for (var item in rawStops) {
      if (item == null) continue;
      if (item is Stop) {
        stopsList.add(item);
      } else {
        try {
          stopsList.add(Stop.fromJson(item));
        } catch (_) {}
      }
    }

    final matchResult = RouteSegmentMatcher.match(
      stops: stopsList,
      startPlace: selectedStartPlace!,
      destinationPlace: selectedDestinationPlace!,
    );

    setState(() {
      matchedPickupStop = matchResult.pickupStop;
      matchedDropoffStop = matchResult.dropoffStop;
      _regenerateIdempotencyKey();
      matchedDistanceKm = matchResult.distanceKm;
      segmentError = matchResult.errorMessage;
    });

    if (paymentFlowType == PaymentFlowType.trip) {
      final hasSub = widget.tripSearchResult?.route?.availableForSubscription == true ||
                     widget.tripSearchResult?.trip?.route?.availableForSubscription == true;
      if (hasSub) {
        _loadActiveSubscriptionPasses();
      }
    }
  }

  Future<void> _loadActiveSubscriptionPasses() async {
    if (thisAppModel.apiToken == null) return;
    setState(() {
      _checkingPass = true;
    });
    try {
      final passes = await serviceLocator<AllApis>().getMySubscriptionPasses(thisAppModel.apiToken!);
      final routeId = widget.prepareBookingResponse?.routeId ?? 
                      widget.tripSearchResult?.route?.id ?? 
                      widget.tripSearchResult?.trip?.routeId ?? 
                      widget.tripSearchResult?.trip?.route?.id;
      final startStopId = _isFromToSelectorNeeded 
          ? matchedPickupStop?.id 
          : (widget.prepareBookingResponse?.startStop?.id ?? widget.tripSearchResult?.startStop?.id);
      final endStopId = _isFromToSelectorNeeded 
          ? matchedDropoffStop?.id 
          : (widget.prepareBookingResponse?.endStop?.id ?? widget.tripSearchResult?.endStop?.id);

      final routeIdStr = routeId?.toString();
      final startStopIdStr = startStopId?.toString();
      final endStopIdStr = endStopId?.toString();

      SubscriptionPass? matched;
      for (var pass in passes) {
        if (pass.isPaidAndActive && 
            (pass.remainingRides ?? 0) > 0 && 
            pass.routeId == routeIdStr && 
            pass.fromStopId == startStopIdStr && 
            pass.toStopId == endStopIdStr) {
          matched = pass;
          break;
        }
      }

      if (mounted) {
        setState(() {
          _matchingPass = matched;
          _checkingPass = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _checkingPass = false;
        });
      }
    }
  }

  Widget _buildSubscriptionPassOption() {
    if (_matchingPass == null) return const SizedBox.shrink();

    final isRtl = Localizations.localeOf(context).languageCode == 'ar';
    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: AppTheme.gold.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: _useSubscriptionPass ? AppTheme.gold : const Color(0xFFEFF2F6),
          width: _useSubscriptionPass ? 2.w : 1.w,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.r),
            decoration: BoxDecoration(
              color: AppTheme.gold.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.card_membership_rounded, color: AppTheme.gold, size: 22.sp),
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isRtl ? "حجز باستخدام اشتراك نشط" : "Book with Active Pass",
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  isRtl 
                      ? "المتبقي: ${_matchingPass!.remainingRides} رحلات (رمز: ${_matchingPass!.passCode})"
                      : "Remaining: ${_matchingPass!.remainingRides} rides (Code: ${_matchingPass!.passCode})",
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: AppTheme.normalGrey,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _useSubscriptionPass,
            activeColor: AppTheme.gold,
            activeTrackColor: AppTheme.gold.withOpacity(0.4),
            onChanged: (val) {
              setState(() {
                _useSubscriptionPass = val;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionPassSummaryCard() {
    return SubscriptionPaymentSummaryCard(
      subscriptionState: widget.subscriptionState!,
      quote: widget.subscriptionQuote,
    );
  }

  Set<Marker> _getMapMarkers(List<LatLng> points) {
    final Set<Marker> markers = {};
    if (points.isEmpty) return markers;

    Stop? getStopAt(int index) {
      if (thisAppModel.routeDetails?.stops == null || thisAppModel.routeDetails!.stops!.length <= index) {
        return null;
      }
      final item = thisAppModel.routeDetails!.stops![index];
      if (item == null) return null;
      if (item is Stop) return item;
      try {
        return Stop.fromJson(item);
      } catch (_) {
        return null;
      }
    }

    final startStop = widget.prepareBookingResponse?.startStop ?? widget.tripSearchResult?.startStop ?? getStopAt(0);

    LatLng? startPos;
    if (startStop?.lat != null && startStop?.lng != null) {
      final lat = double.tryParse(startStop!.lat!);
      final lng = double.tryParse(startStop.lng!);
      if (lat != null && lng != null) {
        startPos = LatLng(lat, lng);
      }
    }
    startPos ??= points.first;

    markers.add(
      Marker(
        markerId: const MarkerId('start_stop'),
        position: startPos,
        infoWindow: InfoWindow(
          title: startStop?.name ?? 'Start Stop',
          snippet: Tools.formatDisplayAddress(startStop?.address, context),
        ),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
      ),
    );

    final endStop = widget.prepareBookingResponse?.endStop ?? widget.tripSearchResult?.endStop ?? 
        getStopAt(thisAppModel.routeDetails!.stops!.length - 1);

    LatLng? endPos;
    if (endStop?.lat != null && endStop?.lng != null) {
      final lat = double.tryParse(endStop!.lat!);
      final lng = double.tryParse(endStop.lng!);
      if (lat != null && lng != null) {
        endPos = LatLng(lat, lng);
      }
    }
    endPos ??= points.last;

    markers.add(
      Marker(
        markerId: const MarkerId('end_stop'),
        position: endPos,
        infoWindow: InfoWindow(
          title: endStop?.name ?? 'End Stop',
          snippet: Tools.formatDisplayAddress(endStop?.address, context),
        ),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
      ),
    );

    // Intermediate stops
    final List<Stop> intermediateStops = [];
    if (widget.prepareBookingResponse?.stops != null) {
      final stops = widget.prepareBookingResponse!.stops!;
      if (stops.length > 2) {
        intermediateStops.addAll(stops.sublist(1, stops.length - 1));
      }
    } else {
      final details = widget.tripSearchResult?.trip?.plannedTripDetail;
      if (details != null && details.length > 2) {
        for (int i = 1; i < details.length - 1; i++) {
          final stop = details[i].stop;
          if (stop != null) {
            intermediateStops.add(stop);
          }
        }
      }
    }

    if (intermediateStops.isEmpty && thisAppModel.routeDetails?.stops != null && thisAppModel.routeDetails!.stops!.length > 2) {
      for (int i = 1; i < thisAppModel.routeDetails!.stops!.length - 1; i++) {
        final stop = getStopAt(i);
        if (stop != null) {
          intermediateStops.add(stop);
        }
      }
    }

    for (int i = 0; i < intermediateStops.length; i++) {
      final stop = intermediateStops[i];
      if (stop.lat != null && stop.lng != null) {
        final lat = double.tryParse(stop.lat!);
        final lng = double.tryParse(stop.lng!);
        if (lat != null && lng != null) {
          markers.add(
            Marker(
              markerId: MarkerId('stop_${stop.id ?? i}'),
              position: LatLng(lat, lng),
              infoWindow: InfoWindow(
                title: stop.name ?? 'Stop',
                snippet: Tools.formatDisplayAddress(stop.address, context),
              ),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueYellow),
            ),
          );
        }
      }
    }

    return markers;
  }

  List<LatLng> _getBusPoints() {
    final List<LatLng> points = [];
    if (widget.prepareBookingResponse?.path != null) {
      for (var p in widget.prepareBookingResponse!.path!) {
        if (p is LatLng && _isValidLatLng(p)) {
          points.add(p);
        }
      }
    } else if (widget.tripSearchResult?.path != null) {
      for (var p in widget.tripSearchResult!.path!) {
        if (p is LatLng && _isValidLatLng(p)) {
          points.add(p);
        }
      }
    }

    if (points.length < 2 && thisAppModel.routeDetails?.routeDirections != null) {
      points.clear();
      for (var dir in thisAppModel.routeDetails!.routeDirections!) {
        if (dir.overviewPath != null) {
          for (var p in dir.pathPoints) {
            if (_isValidLatLng(p)) {
              points.add(p);
            }
          }
        }
      }
    }
    return points;
  }

  void _fitMapBounds() {
    if (_mapController == null) return;
    List<LatLng> pointsToFit = [];

    if (_activeMapLayer == 'bus') {
      pointsToFit = _getBusPoints();
    } else if (_activeMapLayer == 'pickup') {
      if (_currentUserLocation != null) {
        pointsToFit.add(_currentUserLocation!);
      }
      final pickupLat = Tools.parseDouble(matchedPickupStop?.lat);
      final pickupLng = Tools.parseDouble(matchedPickupStop?.lng);
      if (pickupLat != null && pickupLng != null) {
        pointsToFit.add(LatLng(pickupLat, pickupLng));
      }
    } else if (_activeMapLayer == 'dropoff') {
      final dropoffLat = Tools.parseDouble(matchedDropoffStop?.lat);
      final dropoffLng = Tools.parseDouble(matchedDropoffStop?.lng);
      if (dropoffLat != null && dropoffLng != null) {
        pointsToFit.add(LatLng(dropoffLat, dropoffLng));
      }
      if (selectedDestinationPlace?.latitude != null && selectedDestinationPlace?.longitude != null) {
        pointsToFit.add(LatLng(selectedDestinationPlace!.latitude!, selectedDestinationPlace!.longitude!));
      }
    }

    if (pointsToFit.isNotEmpty) {
      if (pointsToFit.length == 1) {
        _mapController!.animateCamera(CameraUpdate.newCameraPosition(
          CameraPosition(target: pointsToFit.first, zoom: 15),
        ));
      } else {
        _mapController!.animateCamera(
          CameraUpdate.newLatLngBounds(_getBounds(pointsToFit), 40),
        );
      }
    }
  }

  Widget _buildMapLayerButton(String layerKey, String label) {
    final isSelected = _activeMapLayer == layerKey;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (layerKey == 'pickup' && _currentUserLocation == null) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                Localizations.localeOf(context).languageCode == 'ar'
                    ? "عذرًا، موقعك الحالي غير متاح. يرجى تفعيل صلاحية الموقع."
                    : "Sorry, your current location is unavailable. Please enable location permissions.",
              ),
            ));
            return;
          }
          setState(() {
            _activeMapLayer = layerKey;
          });
          _fitMapBounds();
        },
        child: Container(
          margin: EdgeInsets.symmetric(horizontal: 4.w),
          padding: EdgeInsets.symmetric(vertical: 8.h),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFF5A114) : Colors.white.withOpacity(0.9),
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(color: const Color(0xFFEFF2F6), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isSelected ? Colors.white : const Color(0xFF082C69),
              fontSize: 10.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Set<Polyline> _getMapPolylines(List<LatLng> busPoints) {
    if (_activeMapLayer == 'bus') {
      return {
        Polyline(
          polylineId: const PolylineId('route_path'),
          points: busPoints,
          color: AppTheme.colorSecondary,
          width: 5,
        ),
      };
    } else if (_activeMapLayer == 'pickup') {
      final List<LatLng> legPoints = [];
      if (_currentUserLocation != null) {
        legPoints.add(_currentUserLocation!);
      }
      final pickupLat = Tools.parseDouble(matchedPickupStop?.lat);
      final pickupLng = Tools.parseDouble(matchedPickupStop?.lng);
      if (pickupLat != null && pickupLng != null) {
        legPoints.add(LatLng(pickupLat, pickupLng));
      }
      return {
        if (legPoints.length == 2)
          Polyline(
            polylineId: const PolylineId('pickup_access_path'),
            points: legPoints,
            color: Colors.blueAccent,
            width: 4,
            patterns: [PatternItem.dash(12), PatternItem.gap(8)],
          ),
      };
    } else if (_activeMapLayer == 'dropoff') {
      final List<LatLng> legPoints = [];
      final dropoffLat = Tools.parseDouble(matchedDropoffStop?.lat);
      final dropoffLng = Tools.parseDouble(matchedDropoffStop?.lng);
      if (dropoffLat != null && dropoffLng != null) {
        legPoints.add(LatLng(dropoffLat, dropoffLng));
      }
      if (selectedDestinationPlace?.latitude != null && selectedDestinationPlace?.longitude != null) {
        legPoints.add(LatLng(selectedDestinationPlace!.latitude!, selectedDestinationPlace!.longitude!));
      }
      return {
        if (legPoints.length == 2)
          Polyline(
            polylineId: const PolylineId('dropoff_egress_path'),
            points: legPoints,
            color: Colors.purpleAccent,
            width: 4,
            patterns: [PatternItem.dash(12), PatternItem.gap(8)],
          ),
      };
    }
    return {};
  }

  LatLngBounds _getBounds(List<LatLng> points) {
    double? minLat, maxLat, minLng, maxLng;
    for (final p in points) {
      if (minLat == null || p.latitude < minLat) minLat = p.latitude;
      if (maxLat == null || p.latitude > maxLat) maxLat = p.latitude;
      if (minLng == null || p.longitude < minLng) minLng = p.longitude;
      if (maxLng == null || p.longitude > maxLng) maxLng = p.longitude;
    }
    return LatLngBounds(
      southwest: LatLng(minLat ?? 0.0, minLng ?? 0.0),
      northeast: LatLng(maxLat ?? 0.0, maxLng ?? 0.0),
    );
  }

  bool _isValidLatLng(LatLng p) {
    return p.latitude != 0.0 && p.longitude != 0.0 && 
           p.latitude >= -90.0 && p.latitude <= 90.0 && 
           p.longitude >= -180.0 && p.longitude <= 180.0;
  }

  Widget _buildMapSection() {
    final List<LatLng> points = _getBusPoints();

    if (points.length < 2) {
      return Container(
        height: 180.h,
        margin: EdgeInsets.only(top: 16.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
          border: Border.all(color: const Color(0xFFEFF2F6)),
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(16.r),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.map_outlined, color: AppTheme.normalGrey, size: 40.sp),
                SizedBox(height: 12.h),
                Text(
                  translation(context)?.routeMapNotAvailable ?? "Route map is not available for this trip.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppTheme.normalGrey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: 240.h,
      margin: EdgeInsets.only(top: 16.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
        border: Border.all(color: const Color(0xFFEFF2F6)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20.r),
        child: Stack(
          alignment: Alignment.center,
          children: [
            GoogleMap(
              initialCameraPosition: CameraPosition(
                target: points.first,
                zoom: 12,
              ),
              markers: _getMapMarkers(points),
              polylines: _getMapPolylines(points),
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              scrollGesturesEnabled: true,
              zoomGesturesEnabled: true,
              tiltGesturesEnabled: true,
              rotateGesturesEnabled: true,
              padding: EdgeInsets.only(bottom: 40.h),
              onMapCreated: (GoogleMapController controller) {
                _mapController = controller;
                Future.delayed(const Duration(milliseconds: 200), () {
                  _fitMapBounds();
                });
              },
            ),
            if (_activeMapLayer != 'bus')
              Positioned(
                top: 12.h,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Text(
                    translation(context)?.estimatedRoute ?? "Estimated route",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            Positioned(
              bottom: 8.h,
              left: 8.w,
              right: 8.w,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildMapLayerButton('bus', Localizations.localeOf(context).languageCode == 'ar' ? 'مسار الأتوبيس' : 'Bus Route'),
                  if (matchedPickupStop != null)
                    _buildMapLayerButton('pickup', translation(context)?.routeToPickup ?? 'Route to pickup'),
                  if (matchedDropoffStop != null && selectedDestinationPlace != null)
                    _buildMapLayerButton('dropoff', translation(context)?.routeAfterDropoff ?? 'Route after dropoff'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWalletBalanceCard(ThisApplicationViewModel vm) {
    final balance = vm.currentUser?.wallet ?? 0.0;
    final isWalletSelected = payMethod == PayMethod.WALLET;

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: AppTheme.primary,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(10.r),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.account_balance_wallet_rounded, color: AppTheme.gold, size: 24.sp),
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  translation(context)?.walletBalance ?? "Wallet Balance",
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.white.withOpacity(0.7),
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  Tools.formatPrice(vm, balance, Localizations.localeOf(context).languageCode) ?? (translation(context)?.priceUnavailable ?? 'Price unavailable'),
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                translation(context)?.useWallet ?? "Use Wallet",
                style: TextStyle(
                  fontSize: 11.sp,
                  color: Colors.white.withOpacity(0.7),
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (paymentFlowType == PaymentFlowType.subscriptionPass)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.h),
                  child: Icon(Icons.check_circle, color: AppTheme.gold, size: 24.sp),
                )
              else
                Switch(
                  value: isWalletSelected,
                  activeColor: AppTheme.gold,
                  activeTrackColor: AppTheme.gold.withOpacity(0.4),
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor: Colors.white24,
                  onChanged: (val) {
                    setState(() {
                      payMethod = val ? PayMethod.WALLET : PayMethod.CASH;
                      if (val) {
                        selectedPaymentOption = "Wallet";
                      } else {
                        selectedPaymentOption = "Cash";
                      }
                    });
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodsSection() {
    final bool onlineEnabled = thisAppModel.onlinePaymentsEnabled;
    final bool isSubscription = paymentFlowType == PaymentFlowType.subscriptionPass;
    final isWalletActive = onlineEnabled && payMethod == PayMethod.WALLET;
    final double opacityValue = isSubscription ? 1.0 : (isWalletActive ? 0.5 : 1.0);
    final bool shouldAbsorb = isSubscription ? false : isWalletActive;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSubscriptionPassOption(),
        if (!_useSubscriptionPass) ...[
          Text(
            translation(context)?.paymentMethod ?? "Payment Method",
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
              color: AppTheme.primary,
            ),
          ),
          SizedBox(height: 12.h),
          Opacity(
            opacity: opacityValue,
            child: AbsorbPointer(
              absorbing: shouldAbsorb,
              child: Column(
                children: [
                  _buildPaymentMethodOption("Cash", Icons.money_rounded, translation(context)?.cashPayment ?? "Cash Payment"),
                  SizedBox(height: 12.h),
                  _buildPaymentMethodOption("Wallet", Icons.account_balance_wallet_rounded, translation(context)?.wallet ?? "Wallet"),
                  SizedBox(height: 12.h),
                  _buildPaymentMethodOption("Credit Card", Icons.credit_card_rounded, translation(context)?.creditCard ?? "Credit Card"),
                  SizedBox(height: 12.h),
                  _buildPaymentMethodOption("Apple Pay", Icons.phone_android_rounded, translation(context)?.applePay ?? "Apple Pay"),
                  SizedBox(height: 12.h),
                  _buildPaymentMethodOption("Fawry", Icons.qr_code_scanner_rounded, translation(context)?.fawry ?? "Fawry"),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPaymentMethodOption(String option, IconData icon, String title) {
    final bool onlineEnabled = thisAppModel.onlinePaymentsEnabled;
    final bool isSubscription = paymentFlowType == PaymentFlowType.subscriptionPass;
    final bool hasImplementedFlow = option == "Cash" || option == "Wallet";
    final bool isOnlineOption = option != "Cash";
    final bool isOptionDisabled = (!onlineEnabled && isOnlineOption) ||
        (onlineEnabled && !hasImplementedFlow) ||
        (isSubscription && onlineEnabled && option != "Wallet");
    final isSelected = (!onlineEnabled)
        ? (option == "Cash")
        : (isSubscription ? (option == "Wallet") : (selectedPaymentOption == option));

    return GestureDetector(
      onTap: isOptionDisabled
          ? null
          : () {
              setState(() {
                selectedPaymentOption = option;
                if (option == "Cash") {
                  payMethod = PayMethod.CASH;
                } else if (option == "Wallet") {
                  payMethod = PayMethod.WALLET;
                }
              });
            },
      child: Opacity(
        opacity: isOptionDisabled ? 0.6 : 1.0,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: isSelected ? AppTheme.gold : const Color(0xFFEFF2F6),
              width: isSelected ? 2.w : 1.w,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.01),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.r),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.05),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppTheme.primary, size: 20.sp),
              ),
              SizedBox(width: 14.w),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              if (isOptionDisabled)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(6.r),
                    border: Border.all(color: Colors.grey.shade300, width: 0.5.w),
                  ),
                  child: Text(
                    translation(context)?.comingSoon ?? "Coming soon",
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                Container(
                  width: 20.r,
                  height: 20.r,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? AppTheme.gold : const Color(0xFFD0D7DE),
                      width: 2.w,
                    ),
                    color: isSelected ? AppTheme.gold : Colors.transparent,
                  ),
                  child: isSelected
                      ? Icon(Icons.check_rounded, color: Colors.white, size: 12.sp)
                      : null,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPromoCodeSection(ThisApplicationViewModel vm) {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFEFF2F6)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: promoCodeTextEditingController,
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600, color: AppTheme.primary),
              decoration: InputDecoration(
                hintText: translation(context)?.enterPromoCode ?? "Enter Promo Code",
                hintStyle: TextStyle(color: AppTheme.normalGrey.withOpacity(0.5), fontSize: 13.sp),
                border: InputBorder.none,
                prefixIcon: Icon(Icons.card_giftcard_rounded, color: AppTheme.primary, size: 20.sp),
              ),
            ),
          ),
          SizedBox(width: 10.w),
          SizedBox(
            height: 40.h,
            child: ElevatedButton(
              onPressed: () {
                final tripSearchResultId = widget.tripSearchResult?.id;
                final plannedTripId = widget.tripSearchResult?.trip?.id;
                final double? rawPrice = _resolvedPrice;

                if (tripSearchResultId == null) {
                  showErrorToast(context, translation(context)?.tripDetailsNotAvailable ?? "Trip details are incomplete, cannot book.");
                  return;
                }
                if (rawPrice == null) {
                  showErrorToast(context, translation(context)?.tripPriceNotAvailable ?? "Trip price is not available.");
                  return;
                }

                if (promoCodeTextEditingController.text.isNotEmpty) {
                  vm.applyPromoCodeEndpoint(
                    promoCodeTextEditingController.text,
                    tripSearchResultID: tripSearchResultId,
                    plannedTripID: plannedTripId,
                    price: rawPrice,
                    context: context,
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
                elevation: 0,
              ),
              child: vm.applyPromoCodeLoadingState.inLoading()
                  ? SizedBox(
                      width: 16.r,
                      height: 16.r,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Text(
                      translation(context)?.apply ?? "Apply",
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceSummaryCard(ThisApplicationViewModel vm) {
    final double? fare = _resolvedPrice;
    if (fare == null) {
      String warningText = translation(context)?.tripPriceNotAvailable ?? "Trip price is not available.";
      if (_isFromToSelectorNeeded) {
        if (selectedStartPlace == null || selectedDestinationPlace == null) {
          warningText = translation(context)?.selectOriginAndDestinationToCalculateFare ?? "Select origin and destination to calculate the fare";
        } else if (segmentError != null) {
          warningText = segmentError!;
        }
      }
      return Container(
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: AppTheme.error.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: AppTheme.error.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppTheme.error, size: 24.sp),
            SizedBox(width: 12.w),
            Expanded(
              child: Text(
                warningText,
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.error,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (paymentFlowType == PaymentFlowType.subscriptionPass && widget.subscriptionQuote != null) {
      final isRtl = Localizations.localeOf(context).languageCode == 'ar';
      final quote = widget.subscriptionQuote!;
      final double subPrice = quote.subtotalPrice ?? quote.subtotal;
      final double discPct = quote.discountPercent ?? widget.subscriptionState?.selectedPlan.discountPercent ?? 0.0;
      final double discAmt = quote.discountAmount ?? 0.0;
      final double totPrice = quote.totalPrice ?? quote.price;
      final String discPctStr = (discPct - discPct.roundToDouble()).abs() < 0.005
          ? discPct.round().toString()
          : discPct.toStringAsFixed(2);

      return Container(
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F7FA),
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: const Color(0xFFEFF2F6)),
        ),
        child: Column(
          children: [
            _buildPriceRow(vm, isRtl ? "السعر قبل الخصم" : "Price Before Discount", subPrice),
            SizedBox(height: 10.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isRtl ? "نسبة الخصم" : "Discount Percentage",
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppTheme.normalGrey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  "$discPctStr%",
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ),
            if (discAmt > 0) ...[
              SizedBox(height: 10.h),
              _buildPriceRow(vm, isRtl ? "قيمة الخصم" : "Discount Amount", -discAmt, isDiscount: true),
            ],
            const Divider(color: Color(0xFFDCDFE6), height: 24, thickness: 1),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isRtl ? "السعر النهائي" : "Final Price",
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
                Text(
                  Tools.formatPrice(vm, totPrice, Localizations.localeOf(context).languageCode) ??
                      (translation(context)?.priceUnavailable ?? 'Price unavailable'),
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final double unitFare = fare;
    final double subtotalFare = unitFare * _selectedSeatsCount;
    final double discount = vm.promoCodeDiscount ?? 0.0;
    final double total = (subtotalFare - discount).clamp(0.0, double.infinity);

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: const Color(0xFFEFF2F6)),
      ),
      child: Column(
        children: [
          _buildPriceRow(vm, "${translation(context)?.price ?? 'Price'}${_selectedSeatsCount > 1 ? ' ($_selectedSeatsCount x)' : ''}", subtotalFare),
          if (discount > 0) ...[
            SizedBox(height: 10.h),
            _buildPriceRow(vm, translation(context)?.discount ?? "Discount", -discount, isDiscount: true),
          ],
          const Divider(color: Color(0xFFDCDFE6), height: 24, thickness: 1),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                translation(context)?.total ?? "Total",
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              Text(
                Tools.formatPrice(vm, total, Localizations.localeOf(context).languageCode) ?? (translation(context)?.priceUnavailable ?? 'Price unavailable'),
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPriceRow(ThisApplicationViewModel vm, String label, double amount, {bool isDiscount = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13.sp,
            color: AppTheme.normalGrey,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          (isDiscount ? "- " : "") + (Tools.formatPrice(vm, amount.abs(), Localizations.localeOf(context).languageCode) ?? (translation(context)?.priceUnavailable ?? 'Price unavailable')),
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
            color: isDiscount ? Colors.red : AppTheme.primary,
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityText() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.lock_outline_rounded, color: AppTheme.normalGrey, size: 14.sp),
        SizedBox(width: 6.w),
        Text(
          translation(context)?.securePaymentNote ?? "Your payment methods are secure",
          style: TextStyle(
            fontSize: 12.sp,
            color: AppTheme.normalGrey,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildConfirmButton(ThisApplicationViewModel vm) {
    final double? rawUnitPrice = _resolvedPrice;
    final double? fare = rawUnitPrice != null ? (rawUnitPrice * _selectedSeatsCount) : null;
    final bool isPriceAvailable = fare != null;
    final int? availSeats = widget.prepareBookingResponse?.availableSeats ?? widget.tripSearchResult?.availableSeats;
    final bool isSoldOut = availSeats != null && availSeats <= 0;
    final bool hasSufficientSeats = (availSeats == null || availSeats >= _selectedSeatsCount);

    final bool isBusy = vm.payForTripLoadingState.inLoading() || _isSubmittingSubscriptionPayment;
    final bool isEnabled = isPriceAvailable && !isSoldOut && hasSufficientSeats && !isBusy;
    final double discount = vm.promoCodeDiscount ?? 0.0;
    final double total = isPriceAvailable ? ((fare - discount).clamp(0.0, double.infinity)) : 0.0;

    return SizedBox(
      height: 52.h,
      child: ElevatedButton.icon(
        onPressed: isEnabled ? () => payForTrip(vm) : null,
        icon: isBusy || !isPriceAvailable
            ? const SizedBox()
            : Icon(
                isSoldOut ? Icons.block : Icons.check_circle_outline_rounded,
                color: Colors.white,
                size: 20.sp,
              ),
        label: isBusy
            ? SizedBox(
                width: 20.r,
                height: 20.r,
                child: const CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(
                isSoldOut
                    ? (translation(context)?.soldOut ?? "Sold Out")
                    : !isPriceAvailable
                        ? (translation(context)?.tripPriceNotAvailable ?? "Trip price is not available.")
                        : "${translation(context)?.proceedToPayment ?? 'Proceed to Payment'}  •  ${Tools.formatPrice(vm, total, Localizations.localeOf(context).languageCode) ?? (translation(context)?.priceUnavailable ?? 'Price unavailable')}",
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
        style: ElevatedButton.styleFrom(
          backgroundColor: isSoldOut ? AppTheme.error : AppTheme.gold,
          disabledBackgroundColor: (isSoldOut ? AppTheme.error : AppTheme.gold).withOpacity(0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          elevation: 0,
        ),
      ),
    );
  }

  void showErrorDialog(BuildContext context, String s) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
          title: Text(translation(context)?.error ?? "Error"),
          content: Text(s),
          actions: [
            TextButton(
              child: Text(translation(context)?.ok ?? "OK"),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }

  void showErrorToast(BuildContext context, String s) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(s),
      duration: const Duration(seconds: 3),
    ));
  }

  showConfirmDialog(BuildContext context, String title, String content, String buttonText) {
    return showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
          title: Text(title),
          content: Text(content),
          actions: [
            TextButton(
              child: Text(translation(context)?.cancel ?? "Cancel"),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            TextButton(
              child: Text(buttonText),
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        );
      },
    );
  }

  Future<void> payForTrip(ThisApplicationViewModel thisApplicationViewModel) async {
    final user = thisApplicationViewModel.currentUser;
    if (thisApplicationViewModel.isLoggedIn == false || user == null) {
      showLoginDialog(context, widget, popCount: 2);
      return;
    }

    if (thisApplicationViewModel.payForTripLoadingState.inLoading() || _isSubmittingSubscriptionPayment) {
      return;
    }

    if (paymentFlowType == PaymentFlowType.subscriptionPass) {
      final startStopId = widget.subscriptionState?.startStopId;
      final endStopId = widget.subscriptionState?.endStopId;
      final planId = widget.subscriptionState?.selectedPlan.id;
      final plannedTripId = widget.subscriptionState?.selectedOccurrence?.plannedTripId.toString() ??
          widget.subscriptionState?.selectedRoute.plannedTripId;
      final formattedDate = widget.subscriptionState != null
          ? "${widget.subscriptionState!.startDate.year}-${widget.subscriptionState!.startDate.month.toString().padLeft(2, '0')}-${widget.subscriptionState!.startDate.day.toString().padLeft(2, '0')}"
          : null;

      // Local Validation
      if (planId == null || planId.isEmpty) {
        showErrorToast(context, "Error: missing plan_id");
        return;
      }
      final parsedPtId = int.tryParse(plannedTripId ?? '');
      if (plannedTripId == null || plannedTripId.isEmpty || parsedPtId == null || parsedPtId <= 0) {
        final isAr = Directionality.of(context) == TextDirection.rtl;
        showErrorToast(
          context,
          isAr
              ? "تعذر تحديد الرحلة الفعلية للاشتراك، يرجى اختيار موعد الرحلة مرة أخرى."
              : "Unable to resolve the selected trip occurrence. Please select the trip time again.",
        );
        return;
      }
      if (startStopId == null || startStopId.isEmpty) {
        showErrorToast(context, "Error: missing pickup_stop_id");
        return;
      }
      if (endStopId == null || endStopId.isEmpty) {
        showErrorToast(context, "Error: missing dropoff_stop_id");
        return;
      }
      if (formattedDate == null || formattedDate.isEmpty) {
        showErrorToast(context, "Error: missing starts_at");
        return;
      }

      if (!thisApplicationViewModel.onlinePaymentsEnabled) {
        showConfirmDialog(
          context,
          translation(context)?.confirmSubscription ?? "Confirm Subscription",
          translation(context)?.confirmBooking ?? "Confirm Booking",
          translation(context)?.confirmBooking ?? "Confirm Booking",
        ).then((value) async {
          if (value == true) {
            if (_isSubmittingSubscriptionPayment) return;
            setState(() {
              _isSubmittingSubscriptionPayment = true;
              thisApplicationViewModel.payForTripLoadingState
                  .setLoadingStatus(ScreenState.LOADING, thisApplicationViewModel);
              thisApplicationViewModel.payForTripLoadingState.setError(null);
            });
            try {
              final pass = await thisApplicationViewModel
                  .purchaseSubscriptionPassDirect(
                planId: planId,
                plannedTripId: plannedTripId,
                startStopId: startStopId,
                endStopId: endStopId,
                startDate: formattedDate,
                paymentMethod: "cash",
              );
              _pendingSubscriptionPass = pass;
              if (mounted) {
                setState(() {
                  _isSubmittingSubscriptionPayment = false;
                  thisApplicationViewModel.payForTripLoadingState
                      .setLoadingStatus(ScreenState.FINISH, thisApplicationViewModel);
                  thisApplicationViewModel.payForTripLoadingState.setError(null);
                });
              }
              thisApplicationViewModel.getMySubscriptionPassesEndpoint();
              if (mounted) {
                final passRef = pass.passCode.trim().isNotEmpty
                    ? pass.passCode.trim()
                    : pass.id;
                final pendingMsg =
                    "${translation(context)?.subscriptionCashPendingTitle ?? 'Subscription request created — pay cash to activate'} ($passRef)";
                await showDialog(
                  context: context,
                  builder: (dialogCtx) => AlertDialog(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16.r)),
                    title: Text(
                      translation(context)?.confirmSubscription ??
                          "Subscription",
                    ),
                    content: Text(pendingMsg),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                        child: Text(translation(context)?.ok ?? "OK"),
                      ),
                    ],
                  ),
                );
              }
              if (mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RegularSubscriptionSuccessScreen(pass: pass),
                  ),
                  (route) => route.isFirst,
                );
              }
            } catch (e) {
              if (mounted) {
                setState(() {
                  _isSubmittingSubscriptionPayment = false;
                  thisApplicationViewModel.payForTripLoadingState
                      .setLoadingStatus(ScreenState.FINISH, thisApplicationViewModel);
                });
                final msg = e is OnlinePaymentsDisabledException
                    ? (translation(context)?.comingSoon ?? "Coming soon")
                    : e.toString().replaceAll("Exception: ", "");
                showErrorToast(context, msg);
              }
            }
          }
        });
        return;
      }

      if (payMethod == PayMethod.WALLET) {
        final userWallet = user.wallet ?? 0.0;
        final price = widget.subscriptionQuote?.totalPrice ?? widget.subscriptionQuote?.price ?? 0.0;
        if (price <= 0) {
          showErrorToast(context, translation(context)?.tripPriceNotAvailable ?? "Subscription price is not available.");
          return;
        }
        if (userWallet < price) {
          showErrorDialog(
            context,
            translation(context)?.notEnoughMoney ?? "You don't have enough money in your wallet.",
          );
          return;
        }

        showConfirmDialog(
          context,
          translation(context)?.confirmSubscription ?? "Confirm Subscription",
          translation(context)?.confirmBooking ?? "Confirm Booking",
          translation(context)?.confirmBooking ?? "Confirm Booking",
        ).then((value) async {
          if (value == true) {
            if (_isSubmittingSubscriptionPayment) return;
            setState(() {
              _isSubmittingSubscriptionPayment = true;
              thisApplicationViewModel.payForTripLoadingState.setLoadingStatus(ScreenState.LOADING, thisApplicationViewModel);
              thisApplicationViewModel.payForTripLoadingState.setError(null);
            });
            try {
              SubscriptionPass pass;
              if (_pendingSubscriptionPass != null && _pendingSubscriptionPass!.id.isNotEmpty) {
                pass = _pendingSubscriptionPass!;
              } else {
                pass = await thisApplicationViewModel.purchaseSubscriptionPassDirect(
                  planId: planId,
                  plannedTripId: plannedTripId,
                  startStopId: startStopId,
                  endStopId: endStopId,
                  startDate: formattedDate,
                  paymentMethod: "Wallet",
                );
                _pendingSubscriptionPass = pass;
              }
              
              if (pass.id.isEmpty) {
                throw Exception("فشل إنشاء الاشتراك، لم يتم استلام رقم الاشتراك");
              }
              
              final paidPass = await thisApplicationViewModel.paySubscriptionPassWithWalletDirect(pass.id);
              
              if (thisApplicationViewModel.currentUser != null) {
                thisApplicationViewModel.currentUser!.wallet = userWallet - price;
              }

              setState(() {
                _isSubmittingSubscriptionPayment = false;
                thisApplicationViewModel.payForTripLoadingState.setLoadingStatus(ScreenState.FINISH, thisApplicationViewModel);
                thisApplicationViewModel.payForTripLoadingState.setError(null);
              });

              final String rawPaidPassId = paidPass.id.toString().trim();
              final String rawPassId = pass.id.toString().trim();
              final String normalizedPassId = (rawPaidPassId.isNotEmpty && rawPaidPassId != '0' && rawPaidPassId != 'null')
                  ? rawPaidPassId
                  : ((rawPassId.isNotEmpty && rawPassId != '0' && rawPassId != 'null') ? rawPassId : '');

              // If a trip occurrence was selected during subscription setup, auto-book it
              if (normalizedPassId.isNotEmpty && widget.subscriptionState?.selectedOccurrence != null) {
                final startStopId = widget.subscriptionState?.startStopId ?? '';
                final endStopId = widget.subscriptionState?.endStopId ?? '';
                if (startStopId.isNotEmpty && endStopId.isNotEmpty) {
                  try {
                    await thisApplicationViewModel.bookTripWithPassDirect(
                      passId: normalizedPassId,
                      plannedTripId: widget.subscriptionState!.selectedOccurrence!.plannedTripId.toString(),
                      startStopId: startStopId,
                      endStopId: endStopId,
                    );
                  } catch (e) {
                    debugPrint("Auto booking subscription first trip notice: $e");
                  }
                }
              }

              // Refresh My Subscriptions and Customer Reservations so trips appear in Upcoming Trips
              thisApplicationViewModel.getMySubscriptionPassesEndpoint();
              thisApplicationViewModel.getReservationsEndpoint();

              if (mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => RegularSubscriptionSuccessScreen(
                      pass: paidPass.id.isNotEmpty ? paidPass : pass,
                      passId: normalizedPassId,
                      selectionState: widget.subscriptionState,
                      quote: widget.subscriptionQuote,
                      paymentMethod: "Wallet",
                    ),
                  ),
                );
              }
            } catch (e) {
              setState(() {
                _isSubmittingSubscriptionPayment = false;
                thisApplicationViewModel.payForTripLoadingState.setLoadingStatus(ScreenState.FINISH, thisApplicationViewModel);
              });
              showErrorToast(context, e.toString().replaceFirst("Exception: ", ""));
            }
          }
        });
      } else {
        showErrorToast(context, "This payment method is not supported for subscriptions yet. Please use Wallet.");
      }
      return;
    }

    final tripSearchResultId = widget.prepareBookingResponse?.tripSearchResultId ?? widget.tripSearchResult?.id;
    final plannedTripId = widget.prepareBookingResponse?.plannedTripId ?? widget.tripSearchResult?.trip?.id;

    if (_useSubscriptionPass) {
      if (_matchingPass == null) return;
      
      final isDirectOrSegment = widget.isDirectBooking || _isFromToSelectorNeeded;
      final startStopId = isDirectOrSegment
          ? (_isFromToSelectorNeeded
              ? (matchedPickupStop?.id ?? selectedStartPlace?.id)
              : (widget.prepareBookingResponse?.startStop?.id ?? widget.tripSearchResult?.startStop?.id ?? selectedStartPlace?.id ?? matchedPickupStop?.id))
          : (widget.prepareBookingResponse?.startStop?.id ?? widget.tripSearchResult?.startStop?.id ?? selectedStartPlace?.id ?? matchedPickupStop?.id);
      final endStopId = isDirectOrSegment
          ? (_isFromToSelectorNeeded
              ? (matchedDropoffStop?.id ?? selectedDestinationPlace?.id)
              : (widget.prepareBookingResponse?.endStop?.id ?? widget.tripSearchResult?.endStop?.id ?? selectedDestinationPlace?.id ?? matchedDropoffStop?.id))
          : (widget.prepareBookingResponse?.endStop?.id ?? widget.tripSearchResult?.endStop?.id ?? selectedDestinationPlace?.id ?? matchedDropoffStop?.id);

      if (plannedTripId == null || startStopId == null || endStopId == null) {
        showErrorToast(context, translation(context)?.tripDetailsNotAvailable ?? "Trip details are incomplete, cannot book.");
        return;
      }

      showConfirmDialog(
        context,
        translation(context)?.bookTripConfirmTitle ?? "Book Trip",
        translation(context)?.bookTripConfirmMessage ?? "Are you sure you want to book this trip?",
        translation(context)?.confirmBooking ?? "Confirm Booking",
      ).then((value) async {
        if (value == true) {
          setState(() {
            thisApplicationViewModel.payForTripLoadingState.setLoadingStatus(ScreenState.LOADING, thisApplicationViewModel);
          });
          try {
            await thisApplicationViewModel.bookTripWithPassDirect(
              passId: _matchingPass!.id,
              plannedTripId: plannedTripId.toString(),
              startStopId: startStopId.toString(),
              endStopId: endStopId.toString(),
            );
            
            setState(() {
              thisApplicationViewModel.payForTripLoadingState.setLoadingStatus(ScreenState.FINISH, thisApplicationViewModel);
              thisApplicationViewModel.payForTripLoadingState.setError(null);
            });

            if (mounted) {
              Future.delayed(const Duration(milliseconds: 50), () {
                Navigator.of(context).popUntil((route) => route.isFirst);
              });
              Future.delayed(const Duration(milliseconds: 50), () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) =>
                          const ReservationsScreen(showBar: true,)
                  ),
                );
              });
            }
          } catch (e) {
            setState(() {
              thisApplicationViewModel.payForTripLoadingState.setLoadingStatus(ScreenState.FINISH, thisApplicationViewModel);
              _useSubscriptionPass = false;
            });
            showErrorToast(context, e.toString().replaceFirst("Exception: ", ""));
          }
        }
      });
      return;
    }

    if (tripSearchResultId == null) {
      showErrorToast(context, translation(context)?.tripDetailsNotAvailable ?? "Trip details are incomplete, cannot book.");
      return;
    }

    final double? rawUnitPrice = _resolvedPrice;

    if (rawUnitPrice == null) {
      showErrorToast(context, translation(context)?.tripPriceNotAvailable ?? "Trip price is not available.");
      return;
    }

    final int? availSeats = widget.prepareBookingResponse?.availableSeats ?? widget.tripSearchResult?.availableSeats;
    if (availSeats != null && _selectedSeatsCount > availSeats) {
      final isRtl = Localizations.localeOf(context).languageCode == 'ar';
      showErrorToast(context, isRtl ? "عدد المقاعد المطلوب ($_selectedSeatsCount) يتجاوز المقاعد المتاحة ($availSeats)" : "Requested seats exceed available capacity.");
      return;
    }

    final double rawPrice = rawUnitPrice * _selectedSeatsCount;

    setState(() {
      thisApplicationViewModel.payForTripLoadingState.error = null;
    });

    double price = rawPrice - (thisApplicationViewModel.promoCodeDiscount ?? 0.0);
    String? promoCode = promoCodeTextEditingController.text;

    // Direct booking parameters
    final isDirectOrSegment = widget.isDirectBooking || _isFromToSelectorNeeded;
    final startStopId = isDirectOrSegment
        ? (_isFromToSelectorNeeded
            ? (matchedPickupStop?.id ?? selectedStartPlace?.id)
            : (widget.prepareBookingResponse?.startStop?.id ?? widget.tripSearchResult?.startStop?.id ?? selectedStartPlace?.id ?? matchedPickupStop?.id))
        : null;
    final endStopId = isDirectOrSegment
        ? (_isFromToSelectorNeeded
            ? (matchedDropoffStop?.id ?? selectedDestinationPlace?.id)
            : (widget.prepareBookingResponse?.endStop?.id ?? widget.tripSearchResult?.endStop?.id ?? selectedDestinationPlace?.id ?? matchedDropoffStop?.id))
        : null;
    final startAddress = isDirectOrSegment
        ? (_isFromToSelectorNeeded
            ? (matchedPickupStop?.address ?? matchedPickupStop?.name ?? selectedStartPlace?.address ?? selectedStartPlace?.name)
            : (widget.prepareBookingResponse?.startStop?.address ?? widget.prepareBookingResponse?.startStop?.name ?? widget.tripSearchResult?.startStop?.address ?? widget.tripSearchResult?.startStop?.name ?? selectedStartPlace?.address ?? selectedStartPlace?.name ?? matchedPickupStop?.address ?? matchedPickupStop?.name))
        : null;
    final destinationAddress = isDirectOrSegment
        ? (_isFromToSelectorNeeded
            ? (matchedDropoffStop?.address ?? matchedDropoffStop?.name ?? selectedDestinationPlace?.address ?? selectedDestinationPlace?.name)
            : (widget.prepareBookingResponse?.endStop?.address ?? widget.prepareBookingResponse?.endStop?.name ?? widget.tripSearchResult?.endStop?.address ?? widget.tripSearchResult?.endStop?.name ?? selectedDestinationPlace?.address ?? selectedDestinationPlace?.name ?? matchedDropoffStop?.address ?? matchedDropoffStop?.name))
        : null;
    final plannedStartTime = isDirectOrSegment
        ? (widget.prepareBookingResponse?.plannedStartTime ?? widget.tripSearchResult?.plannedStartTime)
        : null;
    final plannedStartDate = isDirectOrSegment
        ? (widget.prepareBookingResponse?.plannedStartDate ?? widget.tripSearchResult?.plannedStartDate)
        : null;
    final endPointLat = isDirectOrSegment
        ? (_isFromToSelectorNeeded
            ? (matchedDropoffStop?.lat != null ? double.tryParse(matchedDropoffStop!.lat!) : selectedDestinationPlace?.latitude)
            : (widget.prepareBookingResponse?.endStop?.lat != null ? double.tryParse(widget.prepareBookingResponse!.endStop!.lat!) : (widget.tripSearchResult?.endPoint?.latitude ?? selectedDestinationPlace?.latitude)))
        : null;
    final endPointLng = isDirectOrSegment
        ? (_isFromToSelectorNeeded
            ? (matchedDropoffStop?.lng != null ? double.tryParse(matchedDropoffStop!.lng!) : selectedDestinationPlace?.longitude)
            : (widget.prepareBookingResponse?.endStop?.lng != null ? double.tryParse(widget.prepareBookingResponse!.endStop!.lng!) : (widget.tripSearchResult?.endPoint?.longitude ?? selectedDestinationPlace?.longitude)))
        : null;

    final signature = _currentBookingSignature(
      plannedTripId: plannedTripId,
      tripSearchResultId: tripSearchResultId,
      startStopId: startStopId,
      endStopId: endStopId,
      seatsCount: _selectedSeatsCount,
    );
    if (_lastBookingSignature.isNotEmpty && _lastBookingSignature != signature) {
      _regenerateIdempotencyKey();
    }
    _lastBookingSignature = signature;

    if (kDebugMode) {
      debugPrint("[SHUTTLE_PAYMENT] planned_trip_id=$plannedTripId, start_stop_id=$startStopId, end_stop_id=$endStopId, seats_count=$_selectedSeatsCount, price=$rawPrice, payment_method=$selectedPaymentOption, idempotency_key=$_idempotencyKey");
    }

    if (isDirectOrSegment && (startStopId == null || endStopId == null)) {
      showErrorToast(context, translation(context)?.tripDetailsNotAvailable ?? "Trip stops are incomplete, cannot book.");
      return;
    }

    if (kDebugMode) {
      debugPrint("[Booking Debug] Executing Pay Flow:");
      debugPrint("  - isDirectBooking: ${widget.isDirectBooking}");
      debugPrint("  - plannedTripId: $plannedTripId");
      debugPrint("  - tripSearchResultId: $tripSearchResultId");
      debugPrint("  - price: $rawPrice");
      debugPrint("  - selected payment method: $selectedPaymentOption");
      debugPrint("  - idempotency_key: $_idempotencyKey");
    }

    final effectivePayMethod =
        thisApplicationViewModel.onlinePaymentsEnabled ? payMethod : PayMethod.CASH;

    if (effectivePayMethod == PayMethod.WALLET) {
      if (user.wallet != null && user.wallet! >= price) {
        showConfirmDialog(
          context,
          translation(context)?.bookTripConfirmTitle ?? "Book Trip",
          translation(context)?.bookTripConfirmMessage ?? "Are you sure you want to book this trip?",
          translation(context)?.confirmBooking ?? "Confirm Booking",
        ).then((value) {
          if (value == true) {
            thisApplicationViewModel.payForTripEndpoint(
              myBuildContext,
              tripSearchResultID: tripSearchResultId,
              plannedTripID: plannedTripId,
              paymentMethod: effectivePayMethod,
              promoCode: promoCode,
              seat: null,
              startStopID: startStopId,
              endStopID: endStopId,
              price: rawPrice,
              startAddress: startAddress,
              destinationAddress: destinationAddress,
              plannedStartTime: plannedStartTime,
              endPointLat: endPointLat,
              endPointLng: endPointLng,
              seatsCount: _selectedSeatsCount,
              idempotencyKey: _idempotencyKey,
            );
          }
        });
      } else {
        showErrorDialog(
          context,
          translation(context)?.notEnoughMoney ?? "You don't have enough money in your wallet.",
        );
      }
    } else {
      showConfirmDialog(
        context,
        translation(context)?.bookTripConfirmTitle ?? "Book Trip",
        translation(context)?.bookTripConfirmMessage ?? "Are you sure you want to book this trip?",
        translation(context)?.confirmBooking ?? "Confirm Booking",
      ).then((value) {
        if (value == true) {
          thisApplicationViewModel.payForTripEndpoint(
            myBuildContext,
            tripSearchResultID: tripSearchResultId,
            plannedTripID: plannedTripId,
            paymentMethod: effectivePayMethod,
            promoCode: promoCode,
            seat: null,
            startStopID: startStopId,
            endStopID: endStopId,
            price: rawPrice,
            startAddress: startAddress,
            destinationAddress: destinationAddress,
            plannedStartTime: plannedStartTime,
            endPointLat: endPointLat,
            endPointLng: endPointLng,
            seatsCount: _selectedSeatsCount,
            idempotencyKey: _idempotencyKey,
          );
        }
      });
    }
  }
}


