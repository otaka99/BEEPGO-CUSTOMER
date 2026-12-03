import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/gui/widgets/ticket_widget.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class RoundTripBookingsScreen extends StatefulWidget {
  final RoundTripApi api;

  const RoundTripBookingsScreen({super.key, required this.api});

  @override
  State<RoundTripBookingsScreen> createState() =>
      _RoundTripBookingsScreenState();
}

class _RoundTripBookingsScreenState extends State<RoundTripBookingsScreen> {
  int _page = 1;
  late Future<Map<String, dynamic>> _bookings = widget.api.myBookings(_page);

  void _load(int page) => setState(() {
    _page = page;
    _bookings = widget.api.myBookings(page);
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.backgroundColor,
    appBar: AppBar(title: const Text('حجوزات الذهاب والعودة')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _bookings,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => _load(_page),
              child: const Text('تعذر تحميل الحجوزات. حاول مرة أخرى'),
            ),
          );
        }
        final data = snapshot.data!;
        final bookings = (data['data'] as List).cast<Map<String, dynamic>>();
        if (bookings.isEmpty) {
          return const Center(child: Text('مفيش حجوزات ذهاب وعودة.'));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final booking in bookings)
              Container(
                margin: EdgeInsets.only(bottom: 12.h),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16.r),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _RoundTripBookingDetails(
                        api: widget.api,
                        reference: booking['booking_reference'] as String,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(14.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const RoundTripBadge(compact: true),
                            Text(
                              '${booking['booking_reference']}',
                              style: TextStyle(
                                fontSize: 12.5.sp,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.primary,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        Text(
                          'الذهاب: ${_time(booking, 'outbound')}',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.darkGrey,
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          'العودة: ${_time(booking, 'return')}',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.darkGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (_page > 1 || data['next_page_url'] != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _page > 1 ? () => _load(_page - 1) : null,
                    child: const Text('السابق'),
                  ),
                  TextButton(
                    onPressed: data['next_page_url'] != null
                        ? () => _load(_page + 1)
                        : null,
                    child: const Text('التالي'),
                  ),
                ],
              ),
          ],
        );
      },
    ),
  );
}

Iterable<Map<String, dynamic>> _legs(
  Map<String, dynamic> booking,
  String direction,
) => (booking['reservations'] as List).cast<Map<String, dynamic>>().where(
  (row) => row['trip_leg'] == direction,
);

String _time(Map<String, dynamic> booking, String direction) {
  final trip = booking['${direction}_planned_trip'] as Map?;
  final time = _legs(booking, direction).firstOrNull?['planned_start_time'];
  return [trip?['planned_date'], time].whereType<Object>().join(' ');
}

class _RoundTripBookingDetails extends StatefulWidget {
  final RoundTripApi api;
  final String reference;

  const _RoundTripBookingDetails({required this.api, required this.reference});

  @override
  State<_RoundTripBookingDetails> createState() =>
      _RoundTripBookingDetailsState();
}

class _RoundTripBookingDetailsState extends State<_RoundTripBookingDetails> {
  late Future<Map<String, dynamic>> _details = widget.api.bookingDetails(
    widget.reference,
  );
  final _tickets = <int, Future<Reservation>>{};

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.backgroundColor,
    appBar: AppBar(title: Text(widget.reference)),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _details,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(
                () => _details = widget.api.bookingDetails(widget.reference),
              ),
              child: const Text('تعذر تحميل الحجز. حاول مرة أخرى'),
            ),
          );
        }
        final booking = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final direction in ['outbound', 'return']) ...[
              ListTile(
                leading: Icon(
                  direction == 'outbound'
                      ? Icons.arrow_forward
                      : Icons.keyboard_return,
                ),
                title: Text(direction == 'outbound' ? 'الذهاب' : 'العودة'),
                subtitle: Text(_time(booking, direction)),
              ),
              for (final ticket in _legs(booking, direction))
                _ticket(ticket['id'] as int),
            ],
          ],
        );
      },
    ),
  );

  Widget _ticket(int id) => FutureBuilder<Reservation>(
    future: _tickets.putIfAbsent(
      id,
      () => AllApis().getReservationDetails(widget.api.token, id),
    ),
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return TicketContentWidget(
          key: ValueKey(id),
          isDialog: false,
          index: 0,
          reservation: snapshot.data!,
        );
      }
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () => setState(() => _tickets.remove(id)),
          child: const Text('تعذر تحميل التذكرة. حاول مرة أخرى'),
        );
      }
      return const LinearProgressIndicator();
    },
  );
}
