import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/screens/subscription_stop_selection_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_departure_screen_widgets.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_departures.dart';
import 'package:beepgo_customer/gui/widgets/route_day_time_selector.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/model/trip_occurrence_adapters.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' as intl;

class SubscriptionStartOccurrenceScreen extends StatefulWidget {
  final SubscriptionSelectionState state;
  final String? initialDate;
  final RoundTripApi? roundTripApiOverride;

  const SubscriptionStartOccurrenceScreen({
    super.key,
    required this.state,
    this.initialDate,
    this.roundTripApiOverride,
  });

  @override
  State<SubscriptionStartOccurrenceScreen> createState() =>
      _SubscriptionStartOccurrenceScreenState();
}

class _SubscriptionStartOccurrenceScreenState
    extends State<SubscriptionStartOccurrenceScreen> {
  SubscriptionOccurrence? _selectedOccurrence;
  String? _selectedDay;
  ShuttleTimeFilter _selectedPeriod = ShuttleTimeFilter.all;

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

  bool _supportsRoundTrip(TripOccurrenceItem item) {
    if (item.supportsRoundTrip) return true;
    final raw = item.rawData;
    if (raw is SubscriptionOccurrence && raw.supportsRoundTrip) return true;
    return widget.state.selectedRoute.supportsRoundTrip;
  }

  void _changeMode(bool value) {
    setState(() {
      _roundTrip = value;
      _returnOccurrence = null;
      if (value &&
          _selectedOccurrence != null &&
          !(_selectedOccurrence!.supportsRoundTrip ||
              widget.state.selectedRoute.supportsRoundTrip)) {
        _selectedOccurrence = null;
      }
    });
  }

  List<TripOccurrenceItem> _adaptRouteOccurrences(SubscriptionRoute route) {
    return route.occurrences.map((occ) {
      return TripOccurrenceAdapters.fromSubscriptionOccurrence(
        occ,
        routeId: int.tryParse(occ.routeId ?? route.routeId ?? ''),
        parentTripId: int.tryParse(
          occ.parentTripId ?? route.parentTripId ?? '',
        ),
        selectedBoardingStopId: null,
      );
    }).toList();
  }

  List<String> _computeValidDates(List<TripOccurrenceItem> adapted) {
    final now = DateTime.now();
    final todayStr = intl.DateFormat('yyyy-MM-dd').format(now);
    final currentTimeStr = intl.DateFormat('HH:mm:ss').format(now);

    final validDates = <String>{};
    for (final item in adapted) {
      if (item.plannedDate.isEmpty) continue;
      if (item.plannedDate.compareTo(todayStr) < 0) continue;
      if (item.plannedDate == todayStr &&
          item.isPassedOnToday(todayStr, currentTimeStr)) {
        continue;
      }
      validDates.add(item.plannedDate);
    }
    return validDates.toList()..sort();
  }

  @override
  void initState() {
    super.initState();
    final adapted = _adaptRouteOccurrences(widget.state.selectedRoute);
    final sortedDates = _computeValidDates(adapted);

    if (widget.state.selectedOccurrence != null) {
      _selectedOccurrence = widget.state.selectedOccurrence;
      _selectedDay = widget.state.selectedOccurrence!.plannedDate;
    } else if (widget.initialDate != null &&
        sortedDates.contains(widget.initialDate)) {
      _selectedDay = widget.initialDate;
    } else if (sortedDates.isNotEmpty) {
      _selectedDay = sortedDates.first;
    }
  }

  void _onPeriodChanged(ShuttleTimeFilter period) {
    setState(() {
      _selectedPeriod = period;
      if (_selectedOccurrence != null) {
        final probe = TripOccurrenceItem(
          plannedTripId: _selectedOccurrence!.plannedTripId,
          plannedDate: _selectedOccurrence!.plannedDate,
          departureTime: _selectedOccurrence!.startTime,
        );
        if (!beepGoMatchesPeriodFilter(probe, period)) {
          _returnOccurrence = null;
          _selectedOccurrence = null;
          widget.state.selectedOccurrence = null;
        }
      }
    });
  }

  void _proceedToStopSelection() {
    if (_selectedOccurrence == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى اختيار موعد الرحلة للمتابعة'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    if (_roundTrip && _returnOccurrence == null) return;

    final occurrence = _selectedOccurrence!;
    final parsedDate =
        DateTime.tryParse(occurrence.plannedDate) ?? DateTime.now();

    widget.state.selectedOccurrence = occurrence;
    widget.state.startDate = parsedDate;
    widget.state.selectedTime = occurrence.startTime;

    final currentRoute = widget.state.selectedRoute;
    final chosenParentTripId =
        occurrence.parentTripId ?? currentRoute.parentTripId;
    final updatedRoute = currentRoute.copyWith(
      parentTripId: chosenParentTripId,
      plannedTripId: occurrence.plannedTripId.toString(),
      tripId: chosenParentTripId ?? currentRoute.tripId,
      routeId: occurrence.routeId ?? currentRoute.routeId,
      plannedDate: occurrence.plannedDate,
      departureTime: occurrence.startTime,
    );

    widget.state.selectedRoute = updatedRoute;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SubscriptionStopSelectionScreen(
          state: widget.state,
          route: updatedRoute,
          returnOccurrence: _roundTrip ? _returnOccurrence : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.state.selectedRoute;
    final isRtl = Directionality.of(context) == TextDirection.rtl ||
        Localizations.maybeLocaleOf(context)?.languageCode == 'ar';

    final firstStopName = route.from.isNotEmpty
        ? route.from
        : (route.stops.isNotEmpty ? route.stops.first.name : '');
    final lastStopName = route.to.isNotEmpty
        ? route.to
        : (route.stops.isNotEmpty ? route.stops.last.name : '');
    final fallbackRouteName =
        route.routeName ?? '$firstStopName ← $lastStopName';

    final adaptedOccurrences = _adaptRouteOccurrences(route);
    final availableDates = _computeValidDates(adaptedOccurrences);

    final now = DateTime.now();
    final todayStr = intl.DateFormat('yyyy-MM-dd').format(now);
    final currentTimeStr = intl.DateFormat('HH:mm:ss').format(now);

    final dayOccurrences = _selectedDay == null
        ? const <TripOccurrenceItem>[]
        : (adaptedOccurrences
              .where((o) => o.plannedDate == _selectedDay)
              .where(
                (o) => !(o.plannedDate == todayStr &&
                    o.isPassedOnToday(todayStr, currentTimeStr)),
              )
              .where((o) => beepGoMatchesPeriodFilter(o, _selectedPeriod))
              .toList()
            ..sort((a, b) => a.departureTime.compareTo(b.departureTime)));

    TripOccurrenceItem? selectedAdaptedItem;
    if (_selectedOccurrence != null) {
      for (final item in adaptedOccurrences) {
        if (item.plannedTripId == _selectedOccurrence!.plannedTripId) {
          selectedAdaptedItem = item;
          break;
        }
      }
    }

    final api = _roundTripApi;
    final roundTripSupported =
        api != null &&
        (route.supportsRoundTrip ||
            adaptedOccurrences.any(_supportsRoundTrip));
    final canContinue =
        _selectedOccurrence != null &&
        (!_roundTrip || _returnOccurrence != null);

    final headerTitle = _roundTrip
        ? (isRtl
              ? 'اختر مواعيد الذهاب والعودة'
              : 'Choose Outbound & Return Times')
        : (isRtl
              ? 'اختر موعد بداية الاشتراك'
              : 'Choose Subscription Start Time');
    final headerSubtitle = isRtl
        ? 'حدد المواعيد المناسبة لرحلتك'
        : 'Select the best schedule for your subscription';

    final planBadge = widget.state.selectedPlan.localizedName(isRtl);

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
                    fallbackRouteName: fallbackRouteName,
                    primaryRouteTitle: route.primaryRouteTitle().isNotEmpty
                        ? route.primaryRouteTitle()
                        : null,
                    availableDates: availableDates,
                    selectedDate: _selectedDay,
                    badgeSubtitle: planBadge,
                    onDateSelected: (newDay) {
                      setState(() {
                        _returnOccurrence = null;
                        _selectedDay = newDay;
                        _selectedPeriod = ShuttleTimeFilter.all;
                        _selectedOccurrence = null;
                        widget.state.selectedOccurrence = null;
                      });
                    },
                  ),
                  SizedBox(height: 14.h),
                  BeepGoDirectionDeparturesSection(
                    title: isRtl ? 'رحلات الذهاب' : 'Outbound trips',
                    isReturnDirection: false,
                    occurrences: dayOccurrences,
                    selectedOccurrence: selectedAdaptedItem,
                    selectedPeriod: _selectedPeriod,
                    onPeriodChanged: _onPeriodChanged,
                    isOccurrenceEnabled: _roundTrip
                        ? _supportsRoundTrip
                        : null,
                    fallbackOriginName: firstStopName,
                    fallbackDestinationName: lastStopName,
                    emptyMessage: isRtl
                        ? 'لا توجد مواعيد متاحة لبدء الاشتراك في هذه الفترة'
                        : 'No start times available in this period',
                    onOccurrenceSelected: (item) {
                      final original = route.occurrences.firstWhere(
                        (o) => o.plannedTripId == item.plannedTripId,
                        orElse: () => item.rawData is SubscriptionOccurrence
                            ? item.rawData as SubscriptionOccurrence
                            : route.occurrences.first,
                      );
                      setState(() {
                        if (_selectedOccurrence?.plannedTripId !=
                            original.plannedTripId) {
                          _returnOccurrence = null;
                        }
                        _selectedOccurrence = original;
                      });
                    },
                  ),
                  if (_roundTrip && api != null) ...[
                    SizedBox(height: 14.h),
                    RoundTripDepartures(
                      key: ValueKey(_selectedOccurrence?.plannedTripId ?? 0),
                      api: api,
                      outboundId: _selectedOccurrence?.plannedTripId ?? 0,
                      subscription: true,
                      selection: _returnOccurrence,
                      onSelected: (value) =>
                          setState(() => _returnOccurrence = value),
                    ),
                  ],
                ],
              ),
            ),
          ),
          BeepGoDepartureBottomBar(
            roundTrip: _roundTrip,
            outboundSelection: selectedAdaptedItem,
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
