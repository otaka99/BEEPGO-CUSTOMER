import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/pin_code_verification_screen.dart';
import 'package:beepgo_customer/gui/screens/regular_subscription_pass_screen.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class RoundTripCheckoutScreen extends StatefulWidget {
  final RoundTripApi api;
  final int outboundId, returnId, pickupId, dropoffId, seats;
  final String pickupName, dropoffName, plannedDate;
  final String? outboundPickupTime;
  final String? routeName;
  final bool subscription;

  const RoundTripCheckoutScreen({
    super.key,
    required this.api,
    required this.outboundId,
    required this.returnId,
    required this.pickupId,
    required this.dropoffId,
    required this.pickupName,
    required this.dropoffName,
    required this.plannedDate,
    this.outboundPickupTime,
    this.routeName,
    required this.seats,
    required this.subscription,
  });

  @override
  State<RoundTripCheckoutScreen> createState() =>
      _RoundTripCheckoutScreenState();
}

class _RoundTripCheckoutScreenState extends State<RoundTripCheckoutScreen> {
  late Future<void> _review = _load();
  late ReturnAvailability _availability;
  late TripOccurrenceItem _returnTrip;
  Map<String, dynamic>? _fare;
  final Map<String, Map<String, dynamic>> _plans = {};
  String? _period, _pendingPassId, _bookingReference, _message;
  int _payment = 1;
  bool _saving = false, _retrySamePayment = false, _refreshQuote = false;
  SubscriptionPass? _paidPass;
  SubscriptionPass? _cashPendingPass;
  bool get _onlinePaymentsEnabled =>
      serviceLocator<ThisApplicationViewModel>().onlinePaymentsEnabled;

  Future<void> _load() async {
    _plans.clear();
    _availability = await widget.api.availability(
      outboundId: widget.outboundId,
      seats: widget.seats,
      subscription: widget.subscription,
      pickupId: widget.pickupId,
      dropoffId: widget.dropoffId,
    );
    final matching = _availability.trips.where(
      (trip) => trip.plannedTripId == widget.returnId,
    );
    if (matching.isEmpty) {
      throw const RoundTripApiError(
        409,
        'ميعاد العودة المختار مش متاح للمحطات دي. ارجع واختار ميعاد تاني.',
      );
    }
    _returnTrip = matching.first;
    if (!widget.subscription) {
      _fare = await widget.api.ordinaryQuote(
        outboundId: widget.outboundId,
        returnId: widget.returnId,
        pickupId: widget.pickupId,
        dropoffId: widget.dropoffId,
        seats: widget.seats,
      );
      final quotedReturn = _fare!['return'] as Map<String, dynamic>;
      final stops = _availability.stops;
      if (quotedReturn['start_stop_id'] != stops['pickup_stop_id'] ||
          quotedReturn['end_stop_id'] != stops['dropoff_stop_id']) {
        throw const RoundTripApiError(
          409,
          'محطات العودة اتغيرت. حدّث عرض السعر قبل الحجز.',
        );
      }
      return;
    }
    RoundTripApiError? planError;
    for (final period in ['weekly', 'monthly']) {
      try {
        _plans[period] = await _requestPlan('quote', period);
      } on RoundTripApiError catch (error) {
        if (error.status != 404 && error.status != 422) rethrow;
        planError = error;
      }
    }
    if (_plans.isEmpty && planError != null) throw planError;
    _period = _plans.keys.first;
  }

  Future<Map<String, dynamic>> _requestPlan(
    String action,
    String period, {
    String? paymentMethod,
  }) =>
      widget.api.subscriptionPlan(
        action,
        period: period,
        outboundId: widget.outboundId,
        pickupId: widget.pickupId,
        dropoffId: widget.dropoffId,
        date: widget.plannedDate,
        paymentMethod: paymentMethod,
      );

  Future<void> _confirm() async {
    if (_saving || _bookingReference != null) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      if (!widget.subscription) {
        final token = _fare!['quote_token'] as String;
        final booking = await widget.api.book(token, _payment, token);
        _bookingReference = booking['booking_reference'] as String;
      } else if (_paidPass != null) {
        final booking = await widget.api.bookPass(
          _paidPass!.id,
          widget.outboundId,
          widget.returnId,
        );
        _bookingReference = booking['booking_reference'] as String;
      } else {
        final period = _period!;
        if (!_onlinePaymentsEnabled) {
          final purchase = await _requestPlan(
            'purchase',
            period,
            paymentMethod: 'cash',
          );
          final passJson = purchase['pass'] as Map<String, dynamic>;
          _pendingPassId = passJson['id'].toString();
          var parsedPass = AllApis.enrichPassFromCatalog(
            SubscriptionPass.fromJson(passJson),
          );
          if (parsedPass.routeName.trim().isEmpty &&
              widget.routeName != null &&
              widget.routeName!.trim().isNotEmpty) {
            parsedPass =
                parsedPass.copyWith(routeName: widget.routeName!.trim());
          }
          _cashPendingPass = parsedPass;
          final passRef = parsedPass.passCode.trim().isNotEmpty
              ? parsedPass.passCode.trim()
              : parsedPass.id;
          _message =
              '${translation(context)?.subscriptionCashPendingTitle ?? 'Subscription request created — pay cash to activate'} ($passRef)';
          return;
        }
        if (_pendingPassId == null) {
          final purchase = await _requestPlan('purchase', period);
          final pass = purchase['pass'] as Map<String, dynamic>;
          _pendingPassId = pass['id'].toString();
          final confirmedPrice = num.parse(pass['total_price'].toString());
          final pricing = _plans[period]!['pricing'] as Map<String, dynamic>;
          if (confirmedPrice != num.parse(pricing['total_price'].toString())) {
            _plans[period] = {
              ..._plans[period]!,
              'pricing': purchase['pricing'],
              'allowances': pass['allowances'] ?? _plans[period]!['allowances'],
            };
            _message = 'سعر الاشتراك اتغير. راجع السعر الجديد قبل الدفع.';
            return;
          }
        }
        final payment = await widget.api.payPass(_pendingPassId!);
        var parsedPass = AllApis.enrichPassFromCatalog(
          SubscriptionPass.fromJson(
            payment['pass'] as Map<String, dynamic>,
          ),
        );
        if (parsedPass.routeName.trim().isEmpty &&
            widget.routeName != null &&
            widget.routeName!.trim().isNotEmpty) {
          parsedPass = parsedPass.copyWith(routeName: widget.routeName!.trim());
        }
        _paidPass = parsedPass;
        _message =
            'تم تفعيل الاشتراك. تقدر تحجز رحلة الذهاب والعودة المختارة دلوقتي.';
      }
      _retrySamePayment = false;
    } on RoundTripApiError catch (error) {
      if (error.status == 403 && error.code == 'otp_required') {
        if (!PinCodeVerificationScreen.isCurrentlyOpen && mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const PinCodeVerificationScreen(),
            ),
          );
        }
        _message = translation(context)?.emailVerification ??
            'OTP verification required';
      } else if (error.status == 403 &&
          error.code == 'online_payments_disabled') {
        _message = translation(context)?.comingSoon ?? 'Coming soon';
      } else {
        _message = error.message == 'Insufficient wallet balance.'
            ? 'رصيد المحفظة مش كافي.'
            : error.message;
      }
      if (!widget.subscription &&
          (error.status == 409 || error.status == 422)) {
        _refreshQuote = true;
        _retrySamePayment = false;
      }
      if (error.status >= 500) _retrySamePayment = true;
    } catch (_) {
      _retrySamePayment = true;
      _message = 'تعذر تأكيد النتيجة. اضغط مرة تانية لمراجعة نفس الطلب.';
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _reload() => setState(() {
    _message = null;
    _refreshQuote = false;
    _review = _load();
  });

  String _amount(Object? value, [Object? currency]) {
    final amount = num.tryParse('$value')?.toStringAsFixed(2) ?? '—';
    return '$amount ${currency == null || currency == 'EGP' ? 'ج.م' : currency}';
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'مراجعة الذهاب والعودة',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: FutureBuilder<void>(
        future: _review,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return Center(
              child: Padding(
                padding: EdgeInsets.all(20.w),
                child: Container(
                  padding: EdgeInsets.all(20.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18.r),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: Colors.red.shade700,
                        size: 40.sp,
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        error is RoundTripApiError
                            ? error.message
                            : 'تعذر مراجعة رحلة الذهاب والعودة.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.darkGrey,
                        ),
                      ),
                      SizedBox(height: 14.h),
                      TextButton.icon(
                        onPressed: _reload,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('حاول مرة أخرى'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('الرجوع لاختيار المحطات'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          return _reviewContent();
        },
      ),
    ),
  );

  Widget _reviewContent() {
    final outbound = _fare?['outbound'] as Map<String, dynamic>?;
    final returning = _fare?['return'] as Map<String, dynamic>?;
    final stops = _availability.stops;
    final pricing = _fare?['pricing'] as Map<String, dynamic>?;
    final locked =
        _saving ||
        _retrySamePayment ||
        _pendingPassId != null ||
        _bookingReference != null;

    final selectedQuote = _period != null ? _plans[_period] : null;
    final quotedRouteMap = selectedQuote?['route'] is Map
        ? Map<String, dynamic>.from(selectedQuote!['route'] as Map)
        : null;
    final String subscriptionRouteTitle = widget.subscription
        ? ((widget.routeName?.trim().isNotEmpty == true)
              ? widget.routeName!.trim()
              : ((quotedRouteMap?['name']?.toString().trim().isNotEmpty == true)
                    ? quotedRouteMap!['name'].toString().trim()
                    : (_paidPass?.primaryRouteTitle() ?? '')))
        : '';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Outbound & Return Itinerary Summary Card
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (subscriptionRouteTitle.isNotEmpty) ...[
                Text(
                  subscriptionRouteTitle,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const RoundTripBadge(compact: true),
                  Text(
                    widget.subscription
                        ? 'اشتراك ذهاب وعودة'
                        : '${widget.seats} مقعد',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.normalGrey,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildDirectionTile(
                icon: Icons.arrow_forward_rounded,
                badgeColor: AppTheme.primary,
                title:
                    'الذهاب • ${outbound?['departure_at'] ?? [widget.plannedDate, widget.outboundPickupTime].nonNulls.join(' ')}',
                pickup: widget.pickupName,
                dropoff: widget.dropoffName,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Divider(height: 1, color: Color(0xFFE2E8F0)),
              ),
              _buildDirectionTile(
                icon: Icons.keyboard_return_rounded,
                badgeColor: const Color(0xFFF58216),
                title:
                    'العودة • ${returning?['departure_at'] ?? '${_returnTrip.plannedDate} ${_returnTrip.departureTime}'}',
                pickup:
                    '${stops['pickup_stop_name'] ?? stops['pickup_stop_id']}',
                dropoff:
                    '${stops['dropoff_stop_name'] ?? stops['dropoff_stop_id']}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Authoritative Ordinary Pricing Card (`MOBILE-05`)
        if (pricing != null) ...[
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                _priceRow(
                  'سعر الذهاب',
                  pricing['outbound_total_fare'],
                  currency: pricing['currency'],
                ),
                _priceRow(
                  'سعر العودة',
                  pricing['return_total_fare'],
                  currency: pricing['currency'],
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _priceRow(
                  'الإجمالي • ${widget.seats} مقعد',
                  pricing['total_fare'],
                  currency: pricing['currency'],
                  highlight: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_bookingReference == null)
            DropdownButtonFormField<int>(
              initialValue: _onlinePaymentsEnabled ? _payment : 1,
              decoration: const InputDecoration(labelText: 'طريقة الدفع'),
              items: [
                DropdownMenuItem(
                  value: 0,
                  enabled: _onlinePaymentsEnabled,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'المحفظة',
                        style: TextStyle(
                          color: _onlinePaymentsEnabled ? null : Colors.grey,
                        ),
                      ),
                      if (!_onlinePaymentsEnabled) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.grey.shade300,
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            translation(context)?.comingSoon ?? 'Coming soon',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const DropdownMenuItem(value: 1, child: Text('نقدًا')),
              ],
              onChanged: locked
                  ? null
                  : (value) {
                      if (value == null) return;
                      if (value == 0 && !_onlinePaymentsEnabled) return;
                      setState(() => _payment = value);
                    },
            ),
          const SizedBox(height: 10),
        ],

        // Authoritative Subscription Plan Cards (`MOBILE-05`)
        for (final entry in _plans.entries) ...[
          _planCard(entry.key, entry.value, locked),
          const SizedBox(height: 10),
        ],

        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              _message!,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: _paidPass != null
                    ? const Color(0xFF14532D)
                    : Colors.red.shade800,
              ),
            ),
          ),

        if (_bookingReference != null)
          ListTile(
            leading: const Icon(Icons.check_circle, color: AppTheme.success),
            title: const Text(
              'تم حجز الذهاب والعودة',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text('رقم الحجز $_bookingReference'),
          ),

        if (_bookingReference == null && _cashPendingPass == null)
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF58216),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _saving ? null : (_refreshQuote ? _reload : _confirm),
            child: Text(
              _saving
                  ? 'جاري التأكيد…'
                  : _refreshQuote
                  ? 'تحديث عرض السعر'
                  : _paidPass != null
                  ? 'احجز الرحلتين بالاشتراك'
                  : widget.subscription
                  ? (_onlinePaymentsEnabled
                      ? 'ادفع من المحفظة'
                      : (translation(context)?.cashPayment ?? 'Cash Payment'))
                  : 'أكد الحجز',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),

        if (_paidPass != null || _cashPendingPass != null)
          TextButton(
            onPressed: _saving
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RegularSubscriptionPassScreen(
                        pass: _paidPass ?? _cashPendingPass,
                      ),
                    ),
                  ),
            child: const Text('عرض الاشتراك'),
          ),
      ],
    );
  }

  Widget _buildDirectionTile({
    required IconData icon,
    required Color badgeColor,
    required String title,
    required String pickup,
    required String dropoff,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(8.r),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Icon(icon, color: badgeColor, size: 18.sp),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.darkGrey,
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                'الركوب من $pickup\nالنزول في $dropoff',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.normalGrey,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _planCard(String period, Map<String, dynamic> quote, bool locked) {
    final pricing = quote['pricing'] as Map;
    final allowances = quote['allowances'] as Map;
    final selected = _period == period;
    return Container(
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFEEF5FF) : Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: selected ? AppTheme.primary : const Color(0xFFE2E8F0),
          width: selected ? 1.6 : 1.0,
        ),
      ),
      child: Column(
        children: [
          ListTile(
            enabled: !locked,
            selected: selected,
            leading: Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppTheme.primary : AppTheme.normalGrey,
            ),
            title: Text(
              period == 'weekly' ? 'اشتراك أسبوعي' : 'اشتراك شهري',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              '${allowances['outbound_rides_limit']} رحلة ذهاب + ${allowances['return_rides_limit']} رحلة عودة',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            trailing: const RoundTripBadge(compact: true),
            onTap: locked ? null : () => setState(() => _period = period),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          _priceRow('السعر قبل الخصم', pricing['subtotal_price']),
          _priceRow(
            'خصم الذهاب والعودة (${pricing['discount_percent']}٪)',
            pricing['discount_amount'],
          ),
          _priceRow(
            'السعر النهائي',
            pricing['total_price'],
            highlight: true,
          ),
        ],
      ),
    );
  }

  Widget _priceRow(
    String label,
    Object? amount, {
    Object? currency,
    bool highlight = false,
  }) => ListTile(
    dense: true,
    title: Text(
      label,
      style: TextStyle(
        fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
        color: highlight ? AppTheme.primary : AppTheme.darkGrey,
      ),
    ),
    trailing: Text(
      _amount(amount, currency),
      style: TextStyle(
        fontSize: highlight ? 15.sp : 13.5.sp,
        fontWeight: highlight ? FontWeight.w900 : FontWeight.w700,
        color: highlight ? const Color(0xFFF58216) : AppTheme.darkGrey,
      ),
    ),
  );
}
