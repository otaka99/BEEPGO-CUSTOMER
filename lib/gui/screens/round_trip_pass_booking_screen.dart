import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_departures.dart';
import 'package:beepgo_customer/gui/widgets/route_day_time_selector.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter/material.dart';

class RoundTripPassBookingScreen extends StatefulWidget {
  final RoundTripApi api;
  final SubscriptionPass pass;

  const RoundTripPassBookingScreen({
    super.key,
    required this.api,
    required this.pass,
  });

  @override
  State<RoundTripPassBookingScreen> createState() =>
      _RoundTripPassBookingScreenState();
}

enum _Direction { outbound, returning, both }

class _RoundTripPassBookingScreenState
    extends State<RoundTripPassBookingScreen> {
  late _Direction _direction =
      widget.pass.effectiveOutboundAvailableForBooking > 0
      ? _Direction.outbound
      : _Direction.returning;
  late Future<List<TripOccurrenceItem>> _trips = _load();
  TripOccurrenceItem? _selected, _return;
  String? _date, _message;
  ShuttleTimeFilter _period = ShuttleTimeFilter.all;
  bool _submitting = false;
  bool _confirmed = false;

  Future<List<TripOccurrenceItem>> _load() async {
    final routes = await AllApis().getPassAvailableTrips(
      widget.api.token,
      widget.pass.id,
      direction: _direction == _Direction.returning ? 'return' : 'outbound',
    );
    return [
      for (final route in routes)
        if (int.tryParse(route.plannedTripId ?? '') case final int id)
          TripOccurrenceItem(
            plannedTripId: id,
            plannedDate: route.plannedDate ?? '',
            departureTime: route.departureTime ?? '',
          ),
    ];
  }

  void _changeDirection(_Direction direction) => setState(() {
    _direction = direction;
    _date = null;
    _selected = null;
    _return = null;
    _period = ShuttleTimeFilter.all;
    _message = null;
    _trips = _load();
  });

  Future<void> _book() async {
    if (_submitting || _confirmed) return;
    setState(() {
      _submitting = true;
      _message = null;
    });
    try {
      final id = _selected!.plannedTripId;
      if (_direction == _Direction.both) {
        final booking = await widget.api.bookPass(
          widget.pass.id,
          id,
          _return!.plannedTripId,
        );
        _message = 'تم حجز الذهاب والعودة • ${booking['booking_reference']}';
      } else {
        await widget.api.bookPassLeg(
          widget.pass.id,
          id,
          _direction == _Direction.returning ? 'return' : 'outbound',
        );
        _message = 'تم حجز الرحلة بالاشتراك.';
      }
      _confirmed = true;
    } on RoundTripApiError catch (error) {
      _message = error.message;
    } catch (_) {
      _message = 'تعذر تأكيد النتيجة. راجع تذاكرك أو حاول مرة أخرى.';
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pass = widget.pass;
    final canGo = pass.effectiveOutboundAvailableForBooking > 0;
    final canReturn = pass.effectiveReturnAvailableForBooking > 0;
    final locked = _submitting || _confirmed;
    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        appBar: AppBar(title: const Text('احجز بالاشتراك')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<_Direction>(
              initialValue: _direction,
              decoration: InputDecoration(labelText: Directionality.of(context) == TextDirection.rtl ? 'اتجاه الرحلة' : 'Direction'),
              items: [
                if (canGo)
                  DropdownMenuItem(
                    value: _Direction.outbound,
                    child: Text(Directionality.of(context) == TextDirection.rtl ? 'ذهاب فقط' : 'Outbound only'),
                  ),
                if (canReturn)
                  DropdownMenuItem(
                    value: _Direction.returning,
                    child: Text(Directionality.of(context) == TextDirection.rtl ? 'عودة فقط' : 'Return only'),
                  ),
                if (canGo && canReturn)
                  DropdownMenuItem(
                    value: _Direction.both,
                    child: Text(Directionality.of(context) == TextDirection.rtl ? 'ذهاب وعودة' : 'Round trip'),
                  ),
              ],
              onChanged: locked ? null : (value) => _changeDirection(value!),
            ),
            const SizedBox(height: 16),
            FutureBuilder<List<TripOccurrenceItem>>(
              future: _trips,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return OutlinedButton(
                    onPressed: () => _changeDirection(_direction),
                    child: const Text('تعذر تحميل الرحلات. حاول مرة أخرى'),
                  );
                }
                final trips = snapshot.data!;
                if (trips.isEmpty) {
                  return const Text('مفيش رحلات متاحة للاشتراك في الاتجاه ده.');
                }
                return RouteDayTimeSelector(
                  occurrences: trips,
                  selectedDay: _date ?? trips.first.plannedDate,
                  selectedOccurrence: _selected,
                  showPeriodFilter: true,
                  selectedPeriod: _period,
                  onPeriodChanged: (period) => setState(() {
                    if (locked) return;
                    _period = period;
                    _selected = _return = null;
                  }),
                  onDayChanged: (date) => setState(() {
                    if (locked) return;
                    _date = date;
                    _period = ShuttleTimeFilter.all;
                    _selected = _return = null;
                  }),
                  onOccurrenceSelected: (trip) => setState(() {
                    if (locked) return;
                    _selected = trip;
                    _return = null;
                  }),
                );
              },
            ),
            if (_direction == _Direction.both && _selected != null)
              RoundTripDepartures(
                key: ValueKey(_selected!.plannedTripId),
                api: widget.api,
                outboundId: _selected!.plannedTripId,
                subscription: true,
                passId: int.tryParse(pass.id),
                pickupId: int.tryParse(pass.fromStopId ?? ''),
                dropoffId: int.tryParse(pass.toStopId ?? ''),
                selection: _return,
                onSelected: (value) {
                  if (!locked) setState(() => _return = value);
                },
              ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_message!),
              ),
            FilledButton(
              onPressed:
                  locked ||
                      _selected == null ||
                      (_direction == _Direction.both && _return == null)
                  ? null
                  : _book,
              child: Text(_submitting ? 'جاري الحجز…' : 'أكد الحجز بالاشتراك'),
            ),
          ],
        ),
      ),
    );
  }
}
