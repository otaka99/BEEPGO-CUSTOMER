import 'dart:math';

import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/gui/screens/shuttle_stop_selection_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_departure_screen_widgets.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_departures.dart';
import 'package:beepgo_customer/gui/widgets/route_day_time_selector.dart';
import 'package:beepgo_customer/model/seat_allowance.dart';
import 'package:beepgo_customer/model/trip_occurrence_adapters.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart' as intl;

class ShuttleDateTimeSelectionScreen extends StatefulWidget {
  final Map<String, dynamic> tripData;
  final LatLng? userLocation;
  final String? initialDate;
  final RoundTripApi? roundTripApiOverride;

  const ShuttleDateTimeSelectionScreen({
    super.key,
    required this.tripData,
    this.userLocation,
    this.initialDate,
    this.roundTripApiOverride,
  });

  @override
  State<ShuttleDateTimeSelectionScreen> createState() =>
      _ShuttleDateTimeSelectionScreenState();
}

class _ShuttleDateTimeSelectionScreenState
    extends State<ShuttleDateTimeSelectionScreen> {
  List<TripOccurrenceItem> _adaptedOccurrences = [];
  List<String> _availableDates = [];
  // The next 7 days the route runs, starting today if today's trip can still be
  // booked (e.g. runs Sun-Thu, today Wed: Wed, Thu, Sun, Mon, Tue, Wed, Thu);
  // days the route never runs are not shown at all
  List<String> _weekDates = const [];

  Set<int> _operatingWeekdays(List<TripOccurrenceItem> items) {
    final fromRoute = widget.tripData['operating_weekdays_set'];
    if (fromRoute is Set<int> && fromRoute.isNotEmpty) return fromRoute;
    final fromTrip = ((widget.tripData['operating_weekdays'] as List?) ?? const [])
        .map((d) => int.tryParse(d.toString()))
        .whereType<int>()
        .toSet();
    if (fromTrip.isNotEmpty) return fromTrip;
    return items
        .map((o) => DateTime.tryParse(o.plannedDate)?.weekday)
        .whereType<int>()
        .toSet();
  }
  String? _selectedDate;
  TripOccurrenceItem? _selectedOccurrence;
  ShuttleTimeFilter _selectedPeriod = ShuttleTimeFilter.all;
  int _requestedSeats = 1;

  // seats this customer can still book on the chosen trips (server rule: per trip, same stops)
  final Map<int, SeatAllowance> _seatAllowances = {};
  final Set<int> _loadingAllowances = {};

  SeatAllowance? get _outboundAllowance =>
      _seatAllowances[_selectedOccurrence?.plannedTripId];

  SeatAllowance? get _returnAllowance =>
      _roundTrip ? _seatAllowances[_returnOccurrence?.plannedTripId] : null;

  /// Seats the customer may still take, whatever is free on the vehicle.
  int get _customerSeatLimit {
    final outbound = _outboundAllowance;
    final back = _returnAllowance;
    if (outbound == null && back == null) return SeatAllowance.defaultMaxSeats;
    if (outbound == null) return back!.remainingSeats;
    if (back == null) return outbound.remainingSeats;
    return min(outbound.remainingSeats, back.remainingSeats);
  }

  int get _maxSeats => max(
    1,
    min(
      _customerSeatLimit,
      _selectedOccurrence?.availableSeats ?? SeatAllowance.defaultMaxSeats,
    ),
  );

  Future<void> _loadSeatAllowance(int? plannedTripId) async {
    final api = _roundTripApi;
    if (api == null || plannedTripId == null || plannedTripId <= 0) return;
    setState(() => _loadingAllowances.add(plannedTripId));
    SeatAllowance? allowance;
    try {
      allowance = await api
          .seatAllowance(plannedTripId)
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      // the server checks the same rule again before payment
    }
    if (!mounted) return;
    setState(() {
      _loadingAllowances.remove(plannedTripId);
      if (allowance != null) _seatAllowances[plannedTripId] = allowance;
      _requestedSeats = min(_requestedSeats, _maxSeats);
    });
  }

  String _seatsHint(bool isRtl) {
    final outbound = _outboundAllowance;
    final hasBooking =
        (outbound?.hasBooking ?? false) ||
        (_returnAllowance?.hasBooking ?? false);
    if (hasBooking) {
      final left = _customerSeatLimit;
      if (left <= 0) {
        return isRtl
            ? 'وصلت للحد الأقصى على هذه الرحلة'
            : 'You reached the limit on this trip';
      }
      return isRtl
          ? 'المتبقي لك على هذه الرحلة: $left'
          : 'Left for you on this trip: $left';
    }
    final limit = outbound?.maxSeats ?? SeatAllowance.defaultMaxSeats;
    return isRtl
        ? 'الحد الأقصى لكل رحلة: $limit'
        : 'Maximum per trip: $limit';
  }

  Set<int> _roundTripParents = const {};
  bool _loadingRoundTripSupport = false;
  String? _roundTripSupportError;

  bool _roundTrip = false;
  TripOccurrenceItem? _returnOccurrence;

  RoundTripApi? get _roundTripApi {
    if (widget.roundTripApiOverride != null) {
      return widget.roundTripApiOverride;
    }
    if (!serviceLocator.isRegistered<ThisApplicationViewModel>()) return null;
    final token = serviceLocator<ThisApplicationViewModel>().apiToken;
    return token == null || token.isEmpty ? null : RoundTripApi(token);
  }

  bool get _tripDataDeclaresRoundTrip =>
      widget.tripData['is_round_trip'] == true ||
      widget.tripData['trip_type']?.toString() == 'round_trip';

  bool _supportsRoundTrip(TripOccurrenceItem item) {
    if (item.supportsRoundTrip) return true;
    if (_roundTripParents.isNotEmpty) {
      return item.parentTripId != null &&
          _roundTripParents.contains(item.parentTripId);
    }
    return _tripDataDeclaresRoundTrip;
  }

  Future<void> _loadRoundTripSupport(int routeId) async {
    final api = _roundTripApi;
    if (api == null) return;
    setState(() {
      _loadingRoundTripSupport = true;
      _roundTripSupportError = null;
    });
    try {
      final parents = await api.eligibleShuttleParents(routeId);
      if (!mounted) return;
      setState(() {
        _roundTripParents = parents;
        _loadingRoundTripSupport = false;
        _roundTripSupportError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingRoundTripSupport = false;
        if (!_tripDataDeclaresRoundTrip &&
            !_adaptedOccurrences.any((o) => o.supportsRoundTrip)) {
          _roundTripSupportError = e is RoundTripApiError
              ? e.message
              : 'تعذر التحقق من إتاحة الذهاب والعودة لهذا الخط.';
        }
      });
    }
  }

  void _changeMode(bool value) {
    setState(() {
      _roundTrip = value;
      _returnOccurrence = null;
      if (value &&
          _selectedOccurrence != null &&
          !_supportsRoundTrip(_selectedOccurrence!)) {
        _selectedOccurrence = null;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final rawOccurrences = List<Map<String, dynamic>>.from(
      widget.tripData['occurrences'] ?? [],
    );
    final rId = int.tryParse(widget.tripData['route_id']?.toString() ?? '');
    final tId = int.tryParse(widget.tripData['trip_id']?.toString() ?? '');

    _adaptedOccurrences = rawOccurrences.map((occ) {
      return TripOccurrenceAdapters.fromShuttleOccurrenceMap(
        occ,
        routeId: rId,
        parentTripId: tId,
        selectedBoardingStopId: null,
      );
    }).toList();

    final operating = _operatingWeekdays(_adaptedOccurrences);
    final validDates = _computeValidDates(_adaptedOccurrences);
    final todayStr = intl.DateFormat('yyyy-MM-dd').format(DateTime.now());
    final days = <String>[];
    for (int i = 0; i < 28 && days.length < 7; i++) {
      final d = DateTime.now().add(Duration(days: i));
      if (operating.isNotEmpty && !operating.contains(d.weekday)) continue;
      final ds = intl.DateFormat('yyyy-MM-dd').format(d);
      // today only while its trip can still be booked
      if (ds == todayStr && !validDates.contains(ds)) continue;
      days.add(ds);
    }
    _weekDates = days;
    _availableDates = validDates.where(_weekDates.contains).toList();
    if (widget.initialDate != null &&
        _availableDates.contains(widget.initialDate)) {
      _selectedDate = widget.initialDate;
    } else if (_availableDates.isNotEmpty) {
      _selectedDate = _availableDates.first;
    }

    if (rId != null && _roundTripApi != null) {
      _loadRoundTripSupport(rId);
    }
  }

  List<String> _computeValidDates(List<TripOccurrenceItem> items) {
    final now = DateTime.now();
    final todayStr = intl.DateFormat('yyyy-MM-dd').format(now);
    final currentTimeStr = intl.DateFormat('HH:mm:ss').format(now);

    final validDates = <String>{};
    for (final occ in items) {
      if (occ.plannedDate.isEmpty) continue;
      if (occ.plannedDate.compareTo(todayStr) < 0) continue;
      if (occ.plannedDate == todayStr &&
          _isPassedToday(occ, todayStr, currentTimeStr)) {
        continue;
      }
      validDates.add(occ.plannedDate);
    }
    return validDates.toList()..sort();
  }

  bool _isPassedToday(
    TripOccurrenceItem occ,
    String todayStr,
    String currentTimeStr,
  ) {
    if (occ.plannedDate != todayStr) return false;
    final t = occ.departureTime.trim();
    if (t.isEmpty) return false;
    final comparableTime = t.length == 5 ? '$t:00' : t;
    final comparableCurrent = currentTimeStr.length == 5
        ? '$currentTimeStr:00'
        : currentTimeStr;
    return comparableTime.compareTo(comparableCurrent) <= 0;
  }

  List<TripOccurrenceItem> _filteredOutboundForSelectedDay() {
    if (_selectedDate == null) return const [];
    final now = DateTime.now();
    final todayStr = intl.DateFormat('yyyy-MM-dd').format(now);
    final currentTimeStr = intl.DateFormat('HH:mm:ss').format(now);

    final list = _adaptedOccurrences
        .where((o) => o.plannedDate == _selectedDate)
        .where((o) => !_isPassedToday(o, todayStr, currentTimeStr))
        .where((o) => beepGoMatchesPeriodFilter(o, _selectedPeriod))
        .toList();
    list.sort((a, b) => a.departureTime.compareTo(b.departureTime));
    return list;
  }

  void _selectDate(String date) {
    setState(() {
      _selectedDate = date;
      _returnOccurrence = null;
      _selectedOccurrence = null;
      _selectedPeriod = ShuttleTimeFilter.all;
      _requestedSeats = 1;
    });
  }

  void _onPeriodChanged(ShuttleTimeFilter period) {
    setState(() {
      _selectedPeriod = period;
      if (_selectedOccurrence != null &&
          !beepGoMatchesPeriodFilter(_selectedOccurrence!, period)) {
        _returnOccurrence = null;
        _selectedOccurrence = null;
      }
    });
  }

  void _selectOccurrence(TripOccurrenceItem occ) {
    setState(() {
      if (_selectedOccurrence?.plannedTripId != occ.plannedTripId) {
        _returnOccurrence = null;
      }
      _selectedOccurrence = occ;
      _requestedSeats = min(_requestedSeats, _maxSeats);
    });
    _loadSeatAllowance(occ.plannedTripId);
  }

  void _selectReturn(TripOccurrenceItem? value) {
    final changed = value?.plannedTripId != _returnOccurrence?.plannedTripId;
    setState(() => _returnOccurrence = value);
    if (changed) _loadSeatAllowance(value?.plannedTripId);
  }

  void _updateSeatsCount(int nextSeats) {
    final clamped = nextSeats.clamp(1, _maxSeats).toInt();
    if (clamped == _requestedSeats) return;
    setState(() {
      _requestedSeats = clamped;
      _returnOccurrence = null;
    });
  }

  // B-04: alert when a seat opens on a full departure (protected seats opening or a cancellation)
  Future<void> _requestSeatAlert(TripOccurrenceItem occ) async {
    if (!serviceLocator.isRegistered<ThisApplicationViewModel>()) return;
    final token = serviceLocator<ThisApplicationViewModel>().apiToken;
    if (token == null || token.isEmpty) return;
    try {
      await WaitlistApi(token).seatAlert(occ.plannedTripId);
      InAppBanner.show(
        title: 'هنبلغك فور فتح مكان على ${occ.formattedDepartureTime}',
        type: InAppBannerType.success,
      );
    } catch (e) {
      InAppBanner.show(title: e.toString(), type: InAppBannerType.error);
    }
  }

  Future<void> _proceedToStopSelection() async {
    if (_selectedOccurrence == null) return;
    if (_roundTrip && _returnOccurrence == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShuttleStopSelectionScreen(
          tripData: widget.tripData,
          selectedOccurrence: _selectedOccurrence!,
          userLocation: widget.userLocation,
          requestedSeats: _requestedSeats,
          returnOccurrence: _roundTrip ? _returnOccurrence : null,
          seatAllowance: _outboundAllowance,
        ),
      ),
    );
    // back here after a booking: the seats left may have changed
    if (!mounted) return;
    _loadSeatAllowance(_selectedOccurrence?.plannedTripId);
    if (_roundTrip) _loadSeatAllowance(_returnOccurrence?.plannedTripId);
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final routeName =
        (widget.tripData['route_name'] ?? widget.tripData['trip_title'] ?? '')
            .toString();
    final rawStops = List<Map<String, dynamic>>.from(
      widget.tripData['stops'] ?? [],
    );
    final firstStopName = rawStops.isNotEmpty
        ? (rawStops.first['name'] ?? '').toString()
        : (widget.tripData['start_stop_name'] ?? '').toString();
    final lastStopName = rawStops.isNotEmpty
        ? (rawStops.last['name'] ?? '').toString()
        : (widget.tripData['end_stop_name'] ?? '').toString();

    final routeId = int.tryParse(widget.tripData['route_id']?.toString() ?? '');
    final api = _roundTripApi;
    final roundTripSupported =
        api != null &&
        (_tripDataDeclaresRoundTrip ||
            _adaptedOccurrences.any(_supportsRoundTrip));
    final canContinue =
        _selectedOccurrence != null &&
        (!_roundTrip || _returnOccurrence != null) &&
        _customerSeatLimit > 0 &&
        !_loadingAllowances.contains(_selectedOccurrence!.plannedTripId) &&
        !(_roundTrip &&
            _loadingAllowances.contains(_returnOccurrence!.plannedTripId));

    final dayOccurrences = _filteredOutboundForSelectedDay();

    final headerTitle = _roundTrip
        ? (isRtl
              ? 'اختر مواعيد الذهاب والعودة'
              : 'Choose Outbound & Return Times')
        : (isRtl ? 'اختر موعد رحلة الذهاب' : 'Choose Departure Time');
    final headerSubtitle = isRtl
        ? 'حدد المواعيد المناسبة لرحلتك'
        : 'Select the best schedule for your trip';

    return Scaffold(
      backgroundColor: kBeepGoPageBg,
      body: Column(
        children: [
          BeepGoDepartureHeader(
            title: headerTitle,
            subtitle: headerSubtitle,
            currentStep: 2,
            totalSteps: 4,
            roundTrip: _roundTrip,
            roundTripSupported: roundTripSupported,
            roundTripLoading: _loadingRoundTripSupport,
            roundTripError: _roundTripSupportError,
            onRetryRoundTripSupport: routeId != null
                ? () => _loadRoundTripSupport(routeId)
                : null,
            onModeChanged: _changeMode,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 20.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BeepGoRouteDateSelectorCard(
                    originName: firstStopName,
                    destinationName: lastStopName,
                    fallbackRouteName: routeName,
                    availableDates: _availableDates,
                    weekDates: _weekDates,
                    selectedDate: _selectedDate,
                    onDateSelected: _selectDate,
                    seatsCount: _requestedSeats,
                    maxSeats: _maxSeats,
                    seatsEnabled: true,
                    onSeatsChanged: _updateSeatsCount,
                    seatsHint: _seatsHint(isRtl),
                  ),
                  SizedBox(height: 14.h),
                  BeepGoDirectionDeparturesSection(
                    title: isRtl ? 'رحلات الذهاب' : 'Outbound trips',
                    isReturnDirection: false,
                    occurrences: dayOccurrences,
                    selectedOccurrence: _selectedOccurrence,
                    selectedPeriod: _selectedPeriod,
                    onPeriodChanged: _onPeriodChanged,
                    onOccurrenceSelected: _selectOccurrence,
                    isOccurrenceEnabled: _roundTrip
                        ? _supportsRoundTrip
                        : null,
                    fallbackOriginName: firstStopName,
                    fallbackDestinationName: lastStopName,
                    onNotifyMe: _requestSeatAlert,
                    emptyMessage: isRtl
                        ? 'لا توجد مواعيد انطلاق متاحة لهذا اليوم في هذه الفترة'
                        : 'No departure times available for this period',
                  ),
                  if (_roundTrip && api != null) ...[
                    SizedBox(height: 14.h),
                    RoundTripDepartures(
                      key: ValueKey((
                        _selectedOccurrence?.plannedTripId ?? 0,
                        _requestedSeats,
                      )),
                      api: api,
                      outboundId: _selectedOccurrence?.plannedTripId ?? 0,
                      seats: _requestedSeats,
                      selection: _returnOccurrence,
                      onSelected: _selectReturn,
                    ),
                  ],
                ],
              ),
            ),
          ),
          BeepGoDepartureBottomBar(
            roundTrip: _roundTrip,
            outboundSelection: _selectedOccurrence,
            returnSelection: _returnOccurrence,
            canContinue: canContinue,
            buttonLabel: isRtl ? 'متابعة الحجز' : 'Continue booking',
            onContinue: _proceedToStopSelection,
          ),
        ],
      ),
    );
  }
}
