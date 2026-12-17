
import 'dart:async';
import 'dart:math';

import 'package:beepgo_customer/connection/response/trip_search_response.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/connection/response/prepare_booking_response.dart';
import 'package:beepgo_customer/model/place.dart';
import 'package:beepgo_customer/model/stop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/services/trip_fare_service.dart';
import 'package:beepgo_customer/services/route_segment_matcher.dart';
import 'package:beepgo_customer/gui/screens/set_location_on_map_screen.dart';
import 'package:beepgo_customer/gui/screens/terms_conditions_screen.dart';
import 'package:beepgo_customer/gui/widgets/passenger_rules_card.dart';
import 'package:beepgo_customer/gui/widgets/card_payment_flow.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/utils/time_utils.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:intl/intl.dart' as intl;
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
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
import 'booking_confirmation_screen.dart';
import 'subscription_availability_screen.dart';
import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/model/waitlist.dart';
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
  // temporary testing switch, see CardPaymentFlow
  static const bool kWalletForSubscriptionsTesting = CardPaymentFlow.walletForSubscriptionsTesting;

  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  PaymentFlowType get paymentFlowType => widget.subscriptionState != null ? PaymentFlowType.subscriptionPass : PaymentFlowType.trip;
  bool _useSubscriptionPass = false;

  // terms section 2 (children): seats for children 2-11, under-2s on a lap, and the under-16 confirmation
  int _childSeats = 0;
  int _infants = 0;
  bool _minorsConfirmed = false;
  bool get _passengerRulesApply => paymentFlowType == PaymentFlowType.trip && !_useSubscriptionPass;
  SubscriptionPass? _matchingPass;
  bool _isSubmittingSubscriptionPayment = false;
  // subscriptions: the cancellation & compensation policy must be accepted before paying
  bool _policyAccepted = false;
  SubscriptionPass? _pendingSubscriptionPass;
  // departure picked on the availability screen instead of the original one
  int? _altSubscriptionTripId;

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
        // subscriptions are paid by card (PayTabs) once online payments are on
        payMethod = PayMethod.CARD;
        selectedPaymentOption = "Credit Card";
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
          // Checkout bar stays on screen like in shopping apps: total + pay button
          bottomNavigationBar: _buildCheckoutBar(thisApplicationViewModel),
          body: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Navy Review Header with overlapping Summary Card
                Stack(
                  children: [
                    _buildReviewHeader(),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                          16.w, MediaQuery.of(context).padding.top + 150.h, 16.w, 0),
                      child: paymentFlowType == PaymentFlowType.subscriptionPass
                          ? _buildSubscriptionPassSummaryCard()
                          : _buildTripSummaryCard(),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      16.w, 16.h, 16.w, 16.h + MediaQuery.of(context).padding.bottom),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (paymentFlowType != PaymentFlowType.subscriptionPass &&
                          _isFromToSelectorNeeded) ...[
                        _buildFromToSelectorCard(),
                        SizedBox(height: 16.h),
                      ],
                      if (!_useSubscriptionPass) ...[
                        _buildPaymentMethodsSection(),
                        SizedBox(height: 16.h),
                        if (paymentFlowType != PaymentFlowType.subscriptionPass) ...[
                          _buildPromoCodeSection(thisApplicationViewModel),
                          SizedBox(height: 16.h),
                        ],
                      ] else ...[
                        _buildSubscriptionPassOption(),
                        SizedBox(height: 16.h),
                      ],
                      if (_passengerRulesApply) ...[
                        _buildPassengersCard(),
                        SizedBox(height: 16.h),
                      ],
                      _buildSectionTitle(Localizations.localeOf(context).languageCode == 'ar' ? 'تفاصيل السعر' : 'Price details'),
                      SizedBox(height: 10.h),
                      _buildPriceSummaryCard(thisApplicationViewModel),
                      SizedBox(height: 12.h),
                      _buildSecurityText(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  BookingConfirmationData _buildConfirmationData(int? plannedTripId, String? plannedStartDate, String? plannedStartTime) {
    final bool isRtl = Localizations.localeOf(context).languageCode == 'ar';
    final String localeCode = Localizations.localeOf(context).languageCode;

    final startName = widget.prepareBookingResponse?.startStop?.name ??
        widget.tripSearchResult?.startStop?.name ??
        selectedStartPlace?.name ??
        matchedPickupStop?.name ??
        '';
    final endName = widget.prepareBookingResponse?.endStop?.name ??
        widget.tripSearchResult?.endStop?.name ??
        selectedDestinationPlace?.name ??
        matchedDropoffStop?.name ??
        '';

    String dateText = plannedStartDate ?? '';
    if (plannedStartDate != null && plannedStartDate.isNotEmpty) {
      final parsedDt = TimeUtils.parseBackendEgyptTime(plannedStartDate) ?? DateTime.tryParse(plannedStartDate);
      if (parsedDt != null) {
        try {
          dateText = Tools.toLatinDigits(intl.DateFormat('EEEE، d MMMM yyyy', localeCode).format(parsedDt));
        } catch (_) {}
      }
    }

    final timeText = (plannedStartTime != null && plannedStartTime.trim().isNotEmpty)
        ? Tools.formatEstimatedTime(Tools.formatTimeLocalized(plannedStartTime, localeCode))
        : '';

    String paymentLabel;
    switch (selectedPaymentOption) {
      case "Wallet":
        paymentLabel = isRtl ? "محفظة BeepGo" : "BeepGo Wallet";
        break;
      case "Credit Card":
        paymentLabel = translation(context)?.creditCard ?? "Credit Card";
        break;
      case "Fawry":
        paymentLabel = translation(context)?.fawry ?? "Fawry";
        break;
      default:
        paymentLabel = translation(context)?.cashPayment ?? "Cash Payment";
    }

    return BookingConfirmationData(
      plannedTripId: plannedTripId,
      routeTitle: "$startName ${isRtl ? '←' : '→'} $endName",
      pickupName: startName,
      destinationName: endName,
      dateText: dateText,
      timeText: timeText,
      seatsCount: _selectedSeatsCount,
      paymentLabel: paymentLabel,
      isPaid: payMethod == PayMethod.WALLET,
      startDate: plannedStartDate,
      startTime: plannedStartTime,
    );
  }

  Widget _buildReviewHeader() {
    final bool isRtl = Localizations.localeOf(context).languageCode == 'ar';
    final bool isSubscription = paymentFlowType == PaymentFlowType.subscriptionPass;

    return Container(
      height: MediaQuery.of(context).padding.top + 210.h,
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
                height: 46.h,
                fit: BoxFit.contain,
                color: Colors.white,
                colorBlendMode: BlendMode.srcIn,
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Text(
            isSubscription
                ? (isRtl ? 'مراجعة الاشتراك والدفع' : 'Review Subscription & Pay')
                : (isRtl ? 'مراجعة الحجز والدفع' : 'Review Booking & Pay'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 20.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            isSubscription
                ? (isRtl ? 'راجع المسار والجدول ونقطتي الصعود والنزول' : 'Review the route, schedule and stops')
                : (isRtl ? 'راجع تفاصيل رحلتك واختيار الدفع' : 'Review your trip details and choose payment'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(0.75),
              fontSize: 12.5.sp,
            ),
          ),
        ],
      ),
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
      formattedPickupTime = isRtl ? "8:00 ص" : "08:00 AM";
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
          // Header Row: Bus Icon & Route Title
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(7.r),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.directions_bus_rounded, size: 18.sp, color: AppTheme.primary),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  "$startName ${isRtl ? '←' : '→'} $endName",
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                    height: 1.3,
                  ),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),

          // 6-Field Information Grid (3 columns x 2 rows)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Field 1: نقطة الصعود
                Expanded(
                  child: _buildSummaryGridItem(
                    icon: Icons.location_on_rounded,
                    iconColor: AppTheme.primary,
                    label: isRtl ? "نقطة الصعود" : "Boarding Point",
                    value: startName,
                  ),
                ),
                const VerticalDivider(width: 16, color: Color(0xFFEFF2F6)),
                // Field 2: نوع الرحلة
                Expanded(
                  child: _buildSummaryGridItem(
                    icon: Icons.swap_horiz_rounded,
                    iconColor: AppTheme.primary,
                    label: isRtl ? "نوع الرحلة" : "Trip Type",
                    value: tripTypeText,
                  ),
                ),
                const VerticalDivider(width: 16, color: Color(0xFFEFF2F6)),
                // Field 3: التاريخ
                Expanded(
                  child: _buildSummaryGridItem(
                    icon: Icons.calendar_today_rounded,
                    iconColor: AppTheme.primary,
                    label: isRtl ? "التاريخ" : "Date",
                    value: formattedDateText,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          const Divider(color: Color(0xFFEFF2F6), height: 1, thickness: 1),
          SizedBox(height: 12.h),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Field 4: وقت المغادرة
                Expanded(
                  child: _buildSummaryGridItem(
                    icon: Icons.access_time_rounded,
                    iconColor: AppTheme.primary,
                    label: isRtl ? "وقت المغادرة" : "Pickup Time",
                    value: formattedPickupTime,
                  ),
                ),
                const VerticalDivider(width: 16, color: Color(0xFFEFF2F6)),
                // Field 5: وقت الوصول المتوقع
                Expanded(
                  child: _buildSummaryGridItem(
                    icon: Icons.schedule_rounded,
                    iconColor: AppTheme.primary,
                    label: isRtl ? "وقت الوصول المتوقع" : "Expected Arrival",
                    value: formattedDropoffTime,
                  ),
                ),
                const VerticalDivider(width: 16, color: Color(0xFFEFF2F6)),
                // Field 6: عدد المقاعد
                Expanded(
                  child: _buildSummaryGridItem(
                    icon: Icons.people_outline_rounded,
                    iconColor: AppTheme.primary,
                    label: isRtl ? "عدد المقاعد" : "Seat Count",
                    value: seatsText,
                  ),
                ),
              ],
            ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.sp,
              color: AppTheme.normalGrey,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
          ),
        ),
        SizedBox(height: 4.h),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 14.sp, color: iconColor),
            SizedBox(width: 4.w),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.darkPrimary,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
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
                        maxLines: 2,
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
                        maxLines: 2,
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
        });
      }
    } catch (_) {}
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
                      ? "المتبقي: ${_matchingPass!.remainingRides} رحلات"
                      : "Remaining: ${_matchingPass!.remainingRides} rides",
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

  Widget _buildPaymentMethodsSection() {
    final isRtl = Localizations.localeOf(context).languageCode == 'ar';
    final balance = thisAppModel.currentUser?.wallet ?? 0.0;
    final balanceText = Tools.formatPrice(thisAppModel, balance, Localizations.localeOf(context).languageCode);

    if (paymentFlowType == PaymentFlowType.subscriptionPass) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            translation(context)?.paymentMethod ?? "Payment Method",
            style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
          ),
          SizedBox(height: 10.h),
          _buildPaymentMethodOption(
            "Credit Card",
            Icons.credit_card_rounded,
            translation(context)?.creditCard ?? "Credit Card",
            subtitle: kWalletForSubscriptionsTesting
                ? (isRtl ? "صفحة دفع آمنة." : "Secure payment page.")
                : (isRtl ? "الاشتراكات تُدفع بالبطاقة فقط عبر صفحة دفع آمنة." : "Subscriptions are paid by card only, on a secure payment page."),
          ),
          if (kWalletForSubscriptionsTesting) ...[
            SizedBox(height: 8.h),
            _buildPaymentMethodOption(
              "Wallet",
              Icons.account_balance_wallet_rounded,
              isRtl ? "محفظة BeepGo" : "BeepGo Wallet",
              subtitle: balanceText != null
                  ? (isRtl ? "الرصيد المتاح: $balanceText" : "Available balance: $balanceText")
                  : null,
            ),
          ],
        ],
      );
    }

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
          SizedBox(height: 10.h),
          _buildPaymentMethodOption("Cash", Icons.money_rounded, translation(context)?.cashPayment ?? "Cash Payment"),
          SizedBox(height: 8.h),
          _buildPaymentMethodOption("Credit Card", Icons.credit_card_rounded, translation(context)?.creditCard ?? "Credit Card"),
          SizedBox(height: 8.h),
          _buildPaymentMethodOption(
            "Wallet",
            Icons.account_balance_wallet_rounded,
            isRtl ? "محفظة BeepGo" : "BeepGo Wallet",
            subtitle: balanceText != null
                ? (isRtl ? "الرصيد المتاح: $balanceText" : "Available balance: $balanceText")
                : null,
          ),
        ],
      ],
    );
  }

  Widget _buildPaymentMethodOption(String option, IconData icon, String title, {String? subtitle}) {
    final bool isSubscription = paymentFlowType == PaymentFlowType.subscriptionPass;
    final bool onlineEnabled = thisAppModel.onlinePaymentsEnabled;
    // online payments off: cash only (wallet and card read "coming soon").
    // On: subscriptions by card (wallet only while testing); trips cash or wallet, card not yet.
    final bool isOptionDisabled = !onlineEnabled
        ? option != "Cash"
        : (isSubscription
            ? !(option == "Credit Card" || (kWalletForSubscriptionsTesting && option == "Wallet"))
            : option == "Credit Card");
    final isSelected = !onlineEnabled ? option == "Cash" : selectedPaymentOption == option;

    return GestureDetector(
      onTap: isOptionDisabled
          ? null
          : () {
              setState(() {
                selectedPaymentOption = option;
                // Wallet pays from balance; cash alternatives are cash flow in the endpoint
                payMethod = option == "Wallet"
                    ? PayMethod.WALLET
                    : (option == "Credit Card" ? PayMethod.CARD : PayMethod.CASH);
              });
            },
      child: Opacity(
        opacity: isOptionDisabled ? 0.6 : 1.0,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 11.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14.r),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 10.5.sp,
                          color: AppTheme.normalGrey,
                        ),
                      ),
                  ],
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
                      color: isSelected ? AppTheme.primary : const Color(0xFFD0D7DE),
                      width: 2.w,
                    ),
                    color: isSelected ? AppTheme.primary : Colors.transparent,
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
                backgroundColor: AppTheme.gold,
          foregroundColor: Colors.white,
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
                        valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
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
        Flexible(child: Text(
          label,
          style: TextStyle(
            fontSize: 13.sp,
            color: AppTheme.normalGrey,
            fontWeight: FontWeight.w500,
          ),
        )),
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

  /// Who is riding (terms section 2); same rules are checked by the backend.
  Widget _buildPassengersCard() {
    return PassengerRulesCard(
      seats: _selectedSeatsCount,
      childSeats: _childSeats,
      infants: _infants,
      confirmed: _minorsConfirmed,
      isRtl: Localizations.localeOf(context).languageCode == 'ar',
      onChanged: (child, infants, confirmed) => setState(() {
        _childSeats = child;
        _infants = infants;
        _minorsConfirmed = confirmed;
      }),
    );
  }

  Widget _buildSectionTitle(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 14.sp,
        fontWeight: FontWeight.bold,
        color: AppTheme.primary,
      ),
    );
  }

  // Amount the customer will pay, as shown in the price card
  double? _grandTotal(ThisApplicationViewModel vm) {
    if (paymentFlowType == PaymentFlowType.subscriptionPass && widget.subscriptionQuote != null) {
      return widget.subscriptionQuote!.totalPrice ?? widget.subscriptionQuote!.price;
    }
    final double? fare = _resolvedPrice;
    if (fare == null) return null;
    final double discount = vm.promoCodeDiscount ?? 0.0;
    return (fare * _selectedSeatsCount - discount).clamp(0.0, double.infinity);
  }

  Widget _buildCheckoutBar(ThisApplicationViewModel vm) {
    final isRtl = Localizations.localeOf(context).languageCode == 'ar';
    final total = _grandTotal(vm);
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.10),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.subscriptionState != null) _buildPolicyConsent(),
          Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                translation(context)?.total ?? (isRtl ? 'الإجمالي' : 'Total'),
                style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 2.h),
              Text(
                total == null
                    ? '—'
                    : (Tools.formatPrice(vm, total, Localizations.localeOf(context).languageCode) ?? '—'),
                style: TextStyle(fontSize: 19.sp, fontWeight: FontWeight.w900, color: AppTheme.primary),
              ),
            ],
          ),
          SizedBox(width: 16.w),
          Expanded(child: _buildConfirmButton(vm)),
        ],
      ),
        ],
      ),
    );
  }

  /// Required consent for subscriptions (journey PDF proposal 3), shown above the pay bar.
  Widget _buildPolicyConsent() {
    final isRtl = Localizations.localeOf(context).languageCode == 'ar';
    return Padding(
      padding: EdgeInsets.only(top: 4.h, bottom: 8.h),
      child: Row(
        children: [
          SizedBox(
            width: 28.r,
            height: 28.r,
            child: Checkbox(
              value: _policyAccepted,
              activeColor: AppTheme.primary,
              checkColor: Colors.white,
              onChanged: (v) => setState(() => _policyAccepted = v ?? false),
            ),
          ),
          SizedBox(width: 6.w),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _policyAccepted = !_policyAccepted),
              child: Text(
                isRtl ? 'قرأت سياسة الإلغاء والتعويض وأوافق عليها' : 'I read and accept the cancellation & compensation policy',
                style: TextStyle(fontSize: 12.5.sp, color: AppTheme.darkGrey, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          TextButton(
            onPressed: _showPolicy,
            child: Text(isRtl ? 'اقرأ السياسة' : 'Read policy',
                style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w800, color: AppTheme.primary, decoration: TextDecoration.underline)),
          ),
        ],
      ),
    );
  }

  void _showPolicy() {
    final isRtl = Localizations.localeOf(context).languageCode == 'ar';
    final points = isRtl
        ? [
            'رحلات الاشتراك لا يمكن إلغاؤها حالياً، وكل رحلة تُحسب من رصيد الاشتراك.',
            'عدم الحضور إلى المحطة في الموعد بعد انتظار المركبة 3 دقائق يُحسب رحلة مستخدمة.',
            'لو ألغت BeepGo رحلة أو أغلقت الخط أو تعذّر التشغيل، تُعاد الرحلة إلى رصيد اشتراكك.',
            'يمكنك طلب استرداد الرحلات غير المستخدمة: المبلغ المدفوع ناقص (عدد الرحلات المستخدمة × سعر الرحلة المفردة على الخط)، بعد خصم عمولة بوابات الدفع إن وُجدت.',
            'تراجع خدمة العملاء الطلب ثم الحسابات، ويُرد المبلغ إلى البطاقة التي دفعت بها.',
            'سعر الاشتراك ثابت طوال مدته.',
          ]
        : [
            "Subscription rides can't be cancelled for now; every ride counts toward your pass.",
            'Not showing up at the stop on time, after the vehicle waits 3 minutes, counts as a used ride.',
            'If BeepGo cancels a trip, closes the route or cannot operate, the ride goes back to your pass.',
            'You can request a refund of unused rides: amount paid minus (rides used × the single-ride fare on the route), less payment gateway fees if any.',
            'Customer service then finance review the request, and the amount is refunded to the card you paid with.',
            'The subscription price stays fixed for its whole period.',
          ];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24.r))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isRtl ? 'سياسة الإلغاء والتعويض' : 'Cancellation & compensation policy',
                  style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
              SizedBox(height: 12.h),
              for (final p in points)
                Padding(
                  padding: EdgeInsets.only(bottom: 8.h),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.check_circle_outline_rounded, size: 16.sp, color: AppTheme.primary),
                      SizedBox(width: 8.w),
                      Expanded(child: Text(p, style: TextStyle(fontSize: 13.sp, color: AppTheme.darkGrey, height: 1.45))),
                    ],
                  ),
                ),
              TextButton(
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const TermsConditionsScreen()));
                },
                child: Text(isRtl ? 'اقرأ الشروط والأحكام كاملة' : 'Read the full Terms & Conditions',
                    style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700, color: AppTheme.primary, decoration: TextDecoration.underline)),
              ),
            ],
          ),
        ),
      ),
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
    final bool needsPolicy = widget.subscriptionState != null && !_policyAccepted;
    final bool needsPassengerConfirm = _passengerRulesApply && !_minorsConfirmed;
    final bool isEnabled = isPriceAvailable && !isSoldOut && hasSufficientSeats && !isBusy && !needsPolicy && !needsPassengerConfirm;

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
                  valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
                ),
              )
            : Text(
                isSoldOut
                    ? (translation(context)?.soldOut ?? "Sold Out")
                    : !isPriceAvailable
                        ? (translation(context)?.tripPriceNotAvailable ?? "Trip price is not available.")
                        : (translation(context)?.confirmBooking ?? 'Confirm Booking'),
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

  /// Runs the availability check; returns true when payment may continue. When something is
  /// unavailable the customer sees the reason and alternatives; a chosen alternative updates the
  /// review here (start date / departure) and they confirm again.
  Future<bool> _confirmSubscriptionAvailability({
    required String planId,
    required int plannedTripId,
    required String startStopId,
    required String endStopId,
    required String startDate,
  }) async {
    final token = thisAppModel.apiToken;
    final state = widget.subscriptionState;
    if (token == null || token.isEmpty || state == null) return true;
    final api = WaitlistApi(token);
    final body = <String, Object?>{
      'plan_id': int.tryParse(planId) ?? planId,
      if (_altSubscriptionTripId != null) 'trip_id': _altSubscriptionTripId else 'planned_trip_id': plannedTripId,
      'pickup_stop_id': int.tryParse(startStopId) ?? startStopId,
      'dropoff_stop_id': int.tryParse(endStopId) ?? endStopId,
      'starts_at': startDate,
    };

    setState(() => _isSubmittingSubscriptionPayment = true);
    SubscriptionAvailability result;
    try {
      result = await api.check(body);
    } on WaitlistApiError catch (e) {
      if (mounted) setState(() => _isSubmittingSubscriptionPayment = false);
      // server without the availability endpoint yet: keep the previous behaviour
      if (e.status == 404 && (e.message.isEmpty || e.message.toLowerCase().contains('route'))) return true;
      if (mounted) showErrorToast(context, e.message);
      return false;
    } catch (e) {
      if (mounted) setState(() => _isSubmittingSubscriptionPayment = false);
      if (mounted) showErrorToast(context, e.toString().replaceFirst("Exception: ", ""));
      return false;
    }
    if (!mounted) return false;
    setState(() => _isSubmittingSubscriptionPayment = false);
    if (result.status == 'ok') return true;

    final isRtl = Localizations.localeOf(context).languageCode == 'ar';
    final choice = await Navigator.push<AvailabilityChoice>(
      context,
      MaterialPageRoute(
        builder: (_) => SubscriptionAvailabilityScreen(
          api: api,
          result: result,
          requestBody: body,
          labels: SubscriptionChoiceLabels(
            routeTitle: state.selectedRoute.primaryRouteTitle(),
            planLabel: state.selectedPlan.periodType == 'monthly' ? 'شهري' : 'أسبوعي',
            departureTime: result.departureTime ?? state.selectedTime,
            startsAt: startDate,
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return false;
    if (choice.proceed) return true;

    setState(() {
      if (choice.startsAt != null) {
        state.startDate = DateTime.tryParse(choice.startsAt!) ?? state.startDate;
      }
      if (choice.tripId != null) {
        _altSubscriptionTripId = choice.tripId;
        if (choice.departureTime != null) state.selectedTime = choice.departureTime!;
      }
    });
    InAppBanner.show(
      title: isRtl ? 'تم تحديث اختيارك' : 'Your choice was updated',
      message: isRtl ? 'راجع التفاصيل واضغط تأكيد للدفع.' : 'Review the details and confirm to pay.',
      type: InAppBannerType.success,
    );
    return false;
  }

  void showErrorDialog(BuildContext context, String s) {
    InAppBanner.show(
      title: translation(context)?.error ?? "Error",
      message: s,
      type: InAppBannerType.error,
      duration: const Duration(seconds: 5),
    );
  }

  void showErrorToast(BuildContext context, String s) {
    InAppBanner.show(
      title: s,
      type: InAppBannerType.error,
    );
  }

  showConfirmDialog(BuildContext context, String title, String content, String buttonText) {
    final bool isRtl = Localizations.localeOf(context).languageCode == 'ar';
    final String cancelText = translation(context)?.cancel ?? (isRtl ? "إلغاء" : "Cancel");
    return showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22.r)),
          insetPadding: EdgeInsets.symmetric(horizontal: 28.w),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 18.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 60.r,
                  height: 60.r,
                  decoration: BoxDecoration(
                    color: AppTheme.gold.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.confirmation_number_rounded, color: AppTheme.gold, size: 30.sp),
                ),
                SizedBox(height: 14.h),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w800, color: AppTheme.primary),
                ),
                SizedBox(height: 6.h),
                Text(
                  content,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.sp, height: 1.5, color: AppTheme.normalGrey),
                ),
                SizedBox(height: 20.h),
                SizedBox(
                  width: double.infinity,
                  height: 48.h,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.gold,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                    ),
                    child: Text(
                      buttonText,
                      style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ),
                SizedBox(height: 8.h),
                SizedBox(
                  width: double.infinity,
                  height: 46.h,
                  child: TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    style: TextButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                    ),
                    child: Text(
                      cancelText,
                      style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w700, color: AppTheme.normalGrey),
                    ),
                  ),
                ),
              ],
            ),
          ),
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

      // Waitlist spec P-01..P-06: every trip of the period must be available before any payment
      if (_pendingSubscriptionPass == null) {
        final available = await _confirmSubscriptionAvailability(
          planId: planId,
          plannedTripId: parsedPtId,
          startStopId: startStopId,
          endStopId: endStopId,
          startDate: formattedDate,
        );
        if (!available || !mounted) return;
      }

      // cash while online payments are off: the pass is created unpaid and activates once the cash is received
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
                tripId: _altSubscriptionTripId?.toString(),
                policyAccepted: _policyAccepted,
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


      // subscriptions are paid by card (PayTabs payment page); wallet only while testing
      {
        final bool useWallet = kWalletForSubscriptionsTesting && payMethod == PayMethod.WALLET;
        final price = widget.subscriptionQuote?.totalPrice ?? widget.subscriptionQuote?.price ?? 0.0;
        if (price <= 0) {
          showErrorToast(context, translation(context)?.tripPriceNotAvailable ?? "Subscription price is not available.");
          return;
        }
        if (useWallet && (user.wallet ?? 0.0) < price) {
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
                  paymentMethod: useWallet ? "Wallet" : "Card",
                  tripId: _altSubscriptionTripId?.toString(),
                  policyAccepted: _policyAccepted,
                );
                _pendingSubscriptionPass = pass;
              }
              
              if (pass.id.isEmpty) {
                throw Exception("فشل إنشاء الاشتراك، لم يتم استلام رقم الاشتراك");
              }
              
              SubscriptionPass paidPass = pass;
              final outcome = useWallet
                  ? CardPaymentOutcome.paid
                  : await CardPaymentFlow.payPass(context, passId: pass.id, policyAccepted: _policyAccepted);
              if (useWallet) {
                paidPass = await thisApplicationViewModel.paySubscriptionPassWithWalletDirect(pass.id);
                if (thisApplicationViewModel.currentUser != null) {
                  thisApplicationViewModel.currentUser!.wallet = (user.wallet ?? 0.0) - price;
                }
              }

              setState(() {
                _isSubmittingSubscriptionPayment = false;
                thisApplicationViewModel.payForTripLoadingState.setLoadingStatus(ScreenState.FINISH, thisApplicationViewModel);
                thisApplicationViewModel.payForTripLoadingState.setError(null);
              });

              if (outcome != CardPaymentOutcome.paid) {
                // a refunded pass can no longer be paid: start over with a new one next time
                if (outcome == CardPaymentOutcome.refunded || outcome == CardPaymentOutcome.needsSupport) {
                  _pendingSubscriptionPass = null;
                }
                thisApplicationViewModel.getMySubscriptionPassesEndpoint();
                if (mounted) {
                  showErrorDialog(context, CardPaymentFlow.messageFor(outcome, Localizations.localeOf(context).languageCode == 'ar'));
                }
                return;
              }

              final String rawPaidPassId = paidPass.id.toString().trim();
              final String rawPassId = pass.id.toString().trim();
              final String normalizedPassId = (rawPaidPassId.isNotEmpty && rawPaidPassId != '0' && rawPaidPassId != 'null')
                  ? rawPaidPassId
                  : ((rawPassId.isNotEmpty && rawPassId != '0' && rawPassId != 'null') ? rawPassId : '');

              // If a trip occurrence was selected during subscription setup, auto-book it
              if (normalizedPassId.isNotEmpty && widget.subscriptionState?.selectedOccurrence != null && _altSubscriptionTripId == null) {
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
                      paymentMethod: useWallet ? "Wallet" : "Card",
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

    final confirmationData = _buildConfirmationData(plannedTripId, plannedStartDate, plannedStartTime);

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
              childSeatsCount: _passengerRulesApply ? _childSeats.clamp(0, PassengerRulesCard.maxChildSeats(_selectedSeatsCount)) : null,
              infantsCount: _passengerRulesApply ? _infants.clamp(0, PassengerRulesCard.maxInfants(_selectedSeatsCount, _childSeats)) : null,
              minorsAccompaniedConfirmed: _passengerRulesApply ? _minorsConfirmed : null,
              confirmationData: confirmationData,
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
            childSeatsCount: _passengerRulesApply ? _childSeats.clamp(0, PassengerRulesCard.maxChildSeats(_selectedSeatsCount)) : null,
            infantsCount: _passengerRulesApply ? _infants.clamp(0, PassengerRulesCard.maxInfants(_selectedSeatsCount, _childSeats)) : null,
            minorsAccompaniedConfirmed: _passengerRulesApply ? _minorsConfirmed : null,
            confirmationData: confirmationData,
          );
        }
      });
    }
  }
}


