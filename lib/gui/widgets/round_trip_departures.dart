import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_departure_screen_widgets.dart';
import 'package:beepgo_customer/gui/widgets/route_day_time_selector.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class RoundTripModeSelector extends StatelessWidget {
  final bool roundTrip;
  final ValueChanged<bool> onChanged;

  const RoundTripModeSelector({
    super.key,
    required this.roundTrip,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<bool>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          foregroundColor: AppTheme.primary,
          selectedForegroundColor: Colors.white,
          selectedBackgroundColor: AppTheme.primary,
          backgroundColor: Colors.white,
        ),
        segments: [
          ButtonSegment(
            value: true,
            icon: const Icon(Icons.swap_horiz),
            label: Text(ar ? 'ذهاب وعودة' : 'Round trip'),
          ),
          ButtonSegment(
            value: false,
            icon: const Icon(Icons.arrow_forward),
            label: Text(ar ? 'ذهاب فقط' : 'One way'),
          ),
        ],
        selected: {roundTrip},
        onSelectionChanged: (value) => onChanged(value.single),
      ),
    );
  }
}

class RoundTripDepartures extends StatefulWidget {
  final RoundTripApi api;
  final int outboundId;
  final int seats;
  final bool subscription;
  final int? passId;
  final int? pickupId;
  final int? dropoffId;
  final TripOccurrenceItem? selection;
  final ValueChanged<TripOccurrenceItem?> onSelected;

  const RoundTripDepartures({
    super.key,
    required this.api,
    required this.outboundId,
    this.seats = 1,
    this.subscription = false,
    this.passId,
    this.pickupId,
    this.dropoffId,
    this.selection,
    required this.onSelected,
  });

  @override
  State<RoundTripDepartures> createState() => _RoundTripDeparturesState();
}

class _RoundTripDeparturesState extends State<RoundTripDepartures> {
  Future<ReturnAvailability>? _availability;
  String? _date;
  ShuttleTimeFilter _period = ShuttleTimeFilter.all;

  @override
  void initState() {
    super.initState();
    if (widget.outboundId > 0) {
      _availability = _load();
    }
  }

  @override
  void didUpdateWidget(covariant RoundTripDepartures oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.outboundId != widget.outboundId ||
        oldWidget.seats != widget.seats ||
        oldWidget.subscription != widget.subscription ||
        oldWidget.passId != widget.passId ||
        oldWidget.pickupId != widget.pickupId ||
        oldWidget.dropoffId != widget.dropoffId) {
      _date = null;
      _period = ShuttleTimeFilter.all;
      _availability = widget.outboundId > 0 ? _load() : null;
    }
  }

  Future<ReturnAvailability> _load() {
    if (widget.pickupId == null && widget.dropoffId == null) {
      return widget.api.discoverReturnDepartures(
        outboundId: widget.outboundId,
        seats: widget.seats,
        subscription: widget.subscription,
        passId: widget.passId,
      );
    }
    return widget.api.availability(
      outboundId: widget.outboundId,
      seats: widget.seats,
      subscription: widget.subscription,
      passId: widget.passId,
      pickupId: widget.pickupId,
      dropoffId: widget.dropoffId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    final sectionTitle = ar ? 'رحلات العودة' : 'Return trips';

    if (widget.outboundId <= 0) {
      return BeepGoDirectionDeparturesSection(
        title: sectionTitle,
        isReturnDirection: true,
        selectedPeriod: _period,
        onPeriodChanged: (_) {},
        onOccurrenceSelected: (_) {},
        customBody: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 18.h),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: kBeepGoCardBorder),
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.r),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(
                  Icons.touch_app_rounded,
                  color: kBeepGoOrange,
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  ar
                      ? 'اختر موعد رحلة الذهاب أولاً لعرض مواعيد العودة المتاحة'
                      : 'Choose an outbound trip to see returns',
                  style: TextStyle(
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.darkGrey,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return FutureBuilder<ReturnAvailability>(
      future: _availability,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return BeepGoDirectionDeparturesSection(
            title: sectionTitle,
            isReturnDirection: true,
            selectedPeriod: _period,
            onPeriodChanged: (_) {},
            onOccurrenceSelected: (_) {},
            customBody: Padding(
              padding: EdgeInsets.symmetric(vertical: 24.h),
              child: Column(
                children: [
                  const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                  SizedBox(height: 10.h),
                  Text(
                    ar
                        ? 'جاري تحميل مواعيد العودة المتاحة...'
                        : 'Loading available return trips...',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: AppTheme.normalGrey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          final error = snapshot.error;
          final errMessage = error is RoundTripApiError
              ? error.message
              : (ar
                    ? 'تعذر عرض رحلات العودة. تحقق من الاتصال وحاول مرة أخرى.'
                    : 'Could not load return trips');
          return BeepGoDirectionDeparturesSection(
            title: sectionTitle,
            isReturnDirection: true,
            selectedPeriod: _period,
            onPeriodChanged: (_) {},
            onOccurrenceSelected: (_) {},
            customBody: Container(
              width: double.infinity,
              padding: EdgeInsets.all(14.w),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(14.r),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: Colors.red.shade700,
                        size: 20.sp,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          errMessage,
                          style: TextStyle(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.red.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        widget.onSelected(null);
                        setState(() {
                          _availability = _load();
                        });
                      },
                      icon: Icon(Icons.refresh_rounded, size: 16.sp),
                      label: Text(ar ? 'حاول مرة أخرى' : 'Retry'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kBeepGoHeaderNavy,
                        side: const BorderSide(color: kBeepGoHeaderNavy),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final avail = snapshot.data!;
        final allTrips = avail.trips;
        if (allTrips.isEmpty) {
          return BeepGoDirectionDeparturesSection(
            title: sectionTitle,
            isReturnDirection: true,
            selectedPeriod: _period,
            onPeriodChanged: (_) {},
            onOccurrenceSelected: (_) {},
            customBody: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 20.h),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14.r),
                border: Border.all(color: kBeepGoCardBorder),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.event_busy_rounded,
                    color: AppTheme.normalGrey,
                    size: 26.sp,
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    ar
                        ? 'لا توجد رحلات عودة متاحة بعد موعد الذهاب المختار'
                        : 'No returns available for this outbound trip',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.darkGrey,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final uniqueDates = <String>{
          for (final t in allTrips)
            if (t.plannedDate.isNotEmpty) t.plannedDate,
        }.toList()..sort();
        final activeDate =
            (_date != null && uniqueDates.contains(_date))
            ? _date!
            : uniqueDates.first;

        final dayTrips = allTrips
            .where((t) => t.plannedDate == activeDate)
            .where((t) => beepGoMatchesPeriodFilter(t, _period))
            .toList();

        final retRoute = avail.returnRoute;
        final fallbackOrigin =
            (avail.stops['pickup_stop_name'] ?? retRoute?['start_stop_name'])
                ?.toString();
        final fallbackDest =
            (avail.stops['dropoff_stop_name'] ?? retRoute?['end_stop_name'])
                ?.toString();

        return BeepGoDirectionDeparturesSection(
          title: sectionTitle,
          isReturnDirection: true,
          occurrences: dayTrips,
          selectedOccurrence: widget.selection,
          selectedPeriod: _period,
          returnDates: uniqueDates,
          selectedReturnDate: activeDate,
          fallbackOriginName: fallbackOrigin,
          fallbackDestinationName: fallbackDest,
          emptyMessage: ar
              ? 'لا توجد رحلات عودة في هذه الفترة الزمنية'
              : 'No return trips in this time period',
          onReturnDateChanged: (newDate) {
            widget.onSelected(null);
            setState(() {
              _date = newDate;
              _period = ShuttleTimeFilter.all;
            });
          },
          onPeriodChanged: (value) {
            if (widget.selection != null &&
                !beepGoMatchesPeriodFilter(widget.selection!, value)) {
              widget.onSelected(null);
            }
            setState(() => _period = value);
          },
          onOccurrenceSelected: (occ) => widget.onSelected(occ),
        );
      },
    );
  }
}
