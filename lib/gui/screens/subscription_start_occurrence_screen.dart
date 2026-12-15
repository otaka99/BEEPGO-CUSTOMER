import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/screens/subscription_stop_selection_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_departure_screen_widgets.dart';
import 'package:beepgo_customer/gui/widgets/discovery_route_preview_card.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_departures.dart';
import 'package:beepgo_customer/gui/widgets/route_day_time_selector.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/model/trip_occurrence_adapters.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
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
      // start dates are offered for the coming week only
      if (!isInComingWeek(item.plannedDate)) continue;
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
      InAppBanner.show(title: 'يرجى اختيار موعد الرحلة للمتابعة', type: InAppBannerType.warning);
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

    // Same day strip as one-time booking, limited to the coming week (start dates):
    // today .. today+6 on the days the route runs (today only while it can still start)
    final runWeekdays = adaptedOccurrences
        .map((o) => DateTime.tryParse(o.plannedDate)?.weekday)
        .whereType<int>()
        .toSet();
    final weekDates = <String>[];
    for (int i = 0; i < 7; i++) {
      final d = DateTime.now().add(Duration(days: i));
      if (runWeekdays.isNotEmpty && !runWeekdays.contains(d.weekday)) continue;
      final ds = intl.DateFormat('yyyy-MM-dd').format(d);
      if (i == 0 && !availableDates.contains(ds)) continue;
      weekDates.add(ds);
    }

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
              ? 'مواعيد الاشتراك'
              : 'Subscription Schedule');
    final headerSubtitle = isRtl
        ? 'اختر تاريخ بداية اشتراكك والمواعيد المناسبة لك'
        : 'Choose your start date and the times that suit you';

    // Recurring subscription days: the weekdays this route operates on during the coming
    // week (today + 6 days), the same rule as the route card's operating days (Sunday first)
    final Map<int, String> operatingDays = {};
    for (final o in adaptedOccurrences) {
      if (!isInComingWeek(o.plannedDate)) continue;
      final d = DateTime.tryParse(o.plannedDate);
      if (d != null) {
        operatingDays[d.weekday % 7] =
            intl.DateFormat('EEEE', isRtl ? 'ar' : 'en').format(d);
      }
    }
    final sortedDayKeys = operatingDays.keys.toList()..sort();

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
                    weekDates: weekDates,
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
                  if (sortedDayKeys.isNotEmpty) ...[
                    SizedBox(height: 14.h),
                    _buildRecurringDaysCard(
                      isRtl: isRtl,
                      days: sortedDayKeys.map((k) => operatingDays[k]!).toList(),
                    ),
                  ],
                  SizedBox(height: 14.h),
                  BeepGoDirectionDeparturesSection(
                    // same section title as one-time booking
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
                  SizedBox(height: 14.h),
                  _buildPriceNote(isRtl),
                ],
              ),
            ),
          ),
          BeepGoDepartureBottomBar(
            roundTrip: _roundTrip,
            outboundSelection: selectedAdaptedItem,
            returnSelection: _returnOccurrence,
            canContinue: canContinue,
            buttonLabel: isRtl ? 'التالي' : 'Next',
            onContinue: _proceedToStopSelection,
          ),
        ],
      ),
    );
  }

  Widget _buildRecurringDaysCard({required bool isRtl, required List<String> days}) {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_repeat_rounded, color: AppTheme.primary, size: 18.sp),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  isRtl ? 'أيام الاشتراك المتكررة' : 'Recurring subscription days',
                  style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: AppTheme.darkGrey),
                ),
              ),
            ],
          ),
          SizedBox(height: 2.h),
          Text(
            isRtl ? 'الأيام التي يعمل فيها هذا المسار ضمن اشتراكك' : 'The days this route runs within your subscription',
            style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
          ),
          SizedBox(height: 10.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: days.map((day) {
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8EB),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: AppTheme.colorSecondary.withOpacity(0.6)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_rounded, color: AppTheme.colorSecondary, size: 15.sp),
                    SizedBox(width: 4.w),
                    Text(
                      day,
                      style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: AppTheme.darkGrey),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceNote(bool isRtl) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          Container(
            width: 24.r,
            height: 24.r,
            decoration: const BoxDecoration(
              color: AppTheme.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.info_outline_rounded, color: Colors.white, size: 15.sp),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isRtl ? 'سيتم تحديد السعر بعد اختيار جميع المواعيد والتواريخ' : 'The price is set after all times and dates are chosen',
                  style: TextStyle(fontSize: 11.5.sp, fontWeight: FontWeight.w800, color: AppTheme.darkGrey),
                ),
                SizedBox(height: 2.h),
                Text(
                  isRtl ? 'يعتمد سعر الاشتراك على المسار الذي تختاره والمواعيد المحددة.' : 'The subscription price depends on your route and chosen times.',
                  style: TextStyle(fontSize: 10.5.sp, color: AppTheme.normalGrey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
