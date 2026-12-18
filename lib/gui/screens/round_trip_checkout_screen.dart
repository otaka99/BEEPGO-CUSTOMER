import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/pin_code_verification_screen.dart';
import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/gui/screens/subscription_availability_screen.dart';
import 'package:beepgo_customer/model/waitlist.dart';
import 'package:beepgo_customer/gui/screens/booking_confirmation_screen.dart';
import 'package:beepgo_customer/gui/screens/regular_subscription_pass_screen.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/gui/widgets/passenger_rules_card.dart';
import 'package:beepgo_customer/gui/widgets/card_payment_flow.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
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
  int _payment = 1; // 0 wallet, 1 cash — cash preselected like the one-way checkout
  bool _saving = false, _retrySamePayment = false, _refreshQuote = false;
  SubscriptionPass? _paidPass;
  // terms section 2 (children), ordinary round trips only
  int _childSeats = 0, _infants = 0;
  bool _minorsConfirmed = false;
  // cash subscriptions: the pass is created pending and activates once the cash is received
  SubscriptionPass? _cashPendingPass;
  bool get _onlinePaymentsEnabled =>
      serviceLocator.isRegistered<ThisApplicationViewModel>() &&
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
        returnId: widget.returnId,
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
        final booking = await widget.api.book(token, _payment, token, passengers: {
          'child_seats_count': _childSeats.clamp(0, PassengerRulesCard.maxChildSeats(widget.seats)),
          'infants_count': _infants.clamp(0, PassengerRulesCard.maxInfants(widget.seats, _childSeats)),
          'minors_accompanied_confirmed': _minorsConfirmed,
        });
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
          // Waitlist spec P-01..P-06: every outbound and return trip of the period must be available
          if (!await _subscriptionAvailable(period)) return;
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
          // Waitlist spec P-01..P-06: every outbound and return trip of the period must be available
          if (!await _subscriptionAvailable(period)) return;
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
        // subscriptions are paid by card (PayTabs payment page); wallet only while testing
        final outcome = (CardPaymentFlow.walletForSubscriptionsTesting && _payment == 0)
            ? await widget.api.payPass(_pendingPassId!).then((_) => CardPaymentOutcome.paid)
            : await CardPaymentFlow.payPass(context, passId: _pendingPassId!);
        if (outcome != CardPaymentOutcome.paid) {
          // a refunded pass can no longer be paid: a new one is created next time
          if (outcome == CardPaymentOutcome.refunded || outcome == CardPaymentOutcome.needsSupport) {
            _pendingPassId = null;
          }
          _message = CardPaymentFlow.messageFor(outcome, true);
          return;
        }
        final vm = serviceLocator<ThisApplicationViewModel>();
        final passes = await AllApis().getMySubscriptionPasses(vm.apiToken!);
        vm.getMySubscriptionPassesEndpoint();
        var parsedPass = passes.firstWhere(
          (p) => p.id.toString() == _pendingPassId,
          orElse: () => throw Exception('تعذر تحميل الاشتراك بعد الدفع.'),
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
    if (mounted && _bookingReference != null) _openConfirmation();
  }

  // Same confirmation screen the one-way checkout opens (PayForTripScreen).
  void _openConfirmation() {
    final bool paidByWallet = widget.subscription || _payment == 0;
    final data = BookingConfirmationData(
      plannedTripId: widget.outboundId,
      routeTitle: (widget.routeName != null && widget.routeName!.trim().isNotEmpty)
          ? widget.routeName!.trim()
          : '${widget.pickupName} ← ${widget.dropoffName}',
      pickupName: widget.pickupName,
      destinationName: widget.dropoffName,
      dateText: widget.plannedDate,
      timeText: widget.outboundPickupTime ?? '',
      seatsCount: widget.seats,
      paymentLabel: _paidPass != null
          ? 'اشتراك ذهاب وعودة'
          : (paidByWallet ? 'محفظة BeepGo' : 'الدفع نقدًا'),
      isPaid: paidByWallet,
      startDate: widget.plannedDate,
      startTime: widget.outboundPickupTime,
    );
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    navigator.push(
      MaterialPageRoute(builder: (_) => BookingConfirmationScreen(data: data)),
    );
  }

  /// true when payment may continue; otherwise shows why and offers the waitlist / notify-me.
  Future<bool> _subscriptionAvailable(String period) async {
    final token = widget.api.token;
    final api = WaitlistApi(token);
    final body = <String, Object?>{
      'pass_type': 'round_trip',
      'period_type': period,
      'planned_trip_id': widget.outboundId,
      'return_planned_trip_id': widget.returnId,
      'pickup_stop_id': widget.pickupId,
      'dropoff_stop_id': widget.dropoffId,
      'starts_at': widget.plannedDate,
    };
    SubscriptionAvailability result;
    try {
      result = await api.check(body);
    } on WaitlistApiError catch (e) {
      // server without the availability endpoint yet: keep the previous behaviour
      if (e.status == 404 && (e.message.isEmpty || e.message.toLowerCase().contains('route'))) return true;
      _message = e.message;
      return false;
    }
    if (result.canPay) return true;
    if (!mounted) return false;
    final choice = await Navigator.push<AvailabilityChoice>(
      context,
      MaterialPageRoute(
        builder: (_) => SubscriptionAvailabilityScreen(
          api: api,
          result: result,
          requestBody: body,
          showAlternatives: false,
          labels: SubscriptionChoiceLabels(
            routeTitle: widget.routeName ?? '${widget.pickupName} ← ${widget.dropoffName}',
            planLabel: period == 'monthly' ? 'شهري' : 'أسبوعي',
            departureTime: result.departureTime ?? widget.outboundPickupTime,
            returnDepartureTime: result.returnDepartureTime ?? _returnTrip.departureTime,
            pickupName: widget.pickupName,
            dropoffName: widget.dropoffName,
            startsAt: widget.plannedDate,
          ),
        ),
      ),
    );
    return choice?.proceed == true;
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



  // ── Layout mirrors PayForTripScreen: navy review header, overlapping
  // summary card, payment methods, price card, secure note, gold button.
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      bottomNavigationBar: FutureBuilder<void>(
        future: _review,
        builder: (context, snapshot) =>
            snapshot.connectionState == ConnectionState.done &&
                !snapshot.hasError &&
                _bookingReference == null &&
                _cashPendingPass == null
            ? _checkoutBar()
            : const SizedBox.shrink(),
      ),
      body: FutureBuilder<void>(
        future: _review,
        builder: (context, snapshot) {
          final bool loading =
              snapshot.connectionState != ConnectionState.done;
          final Widget overlap = loading
              ? _stateCard(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24.h),
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                )
              : snapshot.hasError
              ? _errorCard(snapshot.error)
              : _summaryCard();
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    _buildReviewHeader(),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        16.w,
                        MediaQuery.of(context).padding.top + 150.h,
                        16.w,
                        0,
                      ),
                      child: overlap,
                    ),
                  ],
                ),
                if (!loading && !snapshot.hasError)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      16.w,
                      16.h,
                      16.w,
                      16.h + MediaQuery.of(context).padding.bottom,
                    ),
                    child: _reviewContent(),
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );

  Widget _buildReviewHeader() {
    return Container(
      height: MediaQuery.of(context).padding.top + 210.h,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primary, AppTheme.darkPrimary],
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        16.w,
        MediaQuery.of(context).padding.top + 10.h,
        16.w,
        0,
      ),
      child: Column(
        children: [
          Row(
            children: [
              // back on the leading side (right in Arabic), logo at the end
              GestureDetector(
                onTap: _saving ? null : () => Navigator.pop(context),
                child: Container(
                  padding: EdgeInsets.all(8.r),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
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
            widget.subscription
                ? 'مراجعة الاشتراك والدفع'
                : 'مراجعة الحجز والدفع',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 20.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            'ذهاب وعودة • راجع الرحلتين واختيار الدفع',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 12.5.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stateCard({required Widget child}) => Container(
    padding: EdgeInsets.all(16.r),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20.r),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.06),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: child,
  );

  Widget _errorCard(Object? error) => _stateCard(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.error_outline_rounded, color: AppTheme.error, size: 40.sp),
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
  );

  Widget _summaryCard() {
    final outbound = _fare?['outbound'] as Map<String, dynamic>?;
    final returning = _fare?['return'] as Map<String, dynamic>?;
    final stops = _availability.stops;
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

    return _stateCard(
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
            SizedBox(height: 8.h),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const RoundTripBadge(compact: true),
              Text(
                widget.subscription
                    ? 'اشتراك ذهاب وعودة'
                    : '${widget.seats} مقعد',
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.normalGrey,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          _buildDirectionTile(
            icon: Icons.arrow_forward_rounded,
            badgeColor: AppTheme.primary,
            title:
                'الذهاب • ${Tools.to12h(outbound?['departure_at'] ?? [widget.plannedDate, widget.outboundPickupTime].nonNulls.join(' '))}',
            pickup: widget.pickupName,
            dropoff: widget.dropoffName,
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8.h),
            child: const Divider(height: 1, color: Color(0xFFE2E8F0)),
          ),
          _buildDirectionTile(
            icon: Icons.keyboard_return_rounded,
            badgeColor: AppTheme.gold,
            title:
                'العودة • ${Tools.to12h(returning?['departure_at'] ?? '${_returnTrip.plannedDate} ${_returnTrip.departureTime}')}',
            pickup: '${stops['pickup_stop_name'] ?? stops['pickup_stop_id']}',
            dropoff:
                '${stops['dropoff_stop_name'] ?? stops['dropoff_stop_id']}',
          ),
        ],
      ),
    );
  }

  Widget _reviewContent() {
    final pricing = _fare?['pricing'] as Map<String, dynamic>?;
    final locked =
        _saving ||
        _retrySamePayment ||
        _pendingPassId != null ||
        _bookingReference != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Subscription plan choice (`MOBILE-05`)
        if (widget.subscription && _plans.isNotEmpty) ...[
          _sectionTitle('اختر مدة الاشتراك'),
          SizedBox(height: 10.h),
          for (final entry in _plans.entries) ...[
            _planOption(entry.key, entry.value, locked),
            SizedBox(height: 8.h),
          ],
          SizedBox(height: 8.h),
        ],

        // Who is riding (terms section 2) — ordinary round trips
        if (!widget.subscription && _bookingReference == null) ...[
          PassengerRulesCard(
            seats: widget.seats,
            childSeats: _childSeats,
            infants: _infants,
            confirmed: _minorsConfirmed,
            isRtl: true,
            enabled: !locked,
            onChanged: (child, infants, confirmed) => setState(() {
              _childSeats = child;
              _infants = infants;
              _minorsConfirmed = confirmed;
            }),
          ),
          SizedBox(height: 16.h),
        ],

        // Subscriptions are paid in cash while online payments are off; card comes later
        if (widget.subscription && _paidPass == null && _cashPendingPass == null &&
            _bookingReference == null && !_onlinePaymentsEnabled) ...[
          _sectionTitle('طريقة الدفع'),
          SizedBox(height: 10.h),
          _paymentOption(
            value: 1,
            icon: Icons.money_rounded,
            title: 'نقدًا',
            subtitle: 'يتفعّل الاشتراك بعد استلام المبلغ نقدًا.',
            enabled: true,
            locked: locked,
          ),
          SizedBox(height: 8.h),
          _paymentOption(
            icon: Icons.credit_card_rounded,
            title: 'بطاقة ائتمان',
            enabled: false,
            locked: locked,
          ),
          SizedBox(height: 16.h),
        ],
        // Subscriptions by card (PayTabs payment page), only once online payments are on
        if (widget.subscription && _paidPass == null && _bookingReference == null &&
            _onlinePaymentsEnabled) ...[
          _sectionTitle('طريقة الدفع'),
          SizedBox(height: 10.h),
          _paymentOption(
            value: 2,
            icon: Icons.credit_card_rounded,
            title: 'بطاقة ائتمان',
            subtitle: CardPaymentFlow.walletForSubscriptionsTesting
                ? 'صفحة دفع آمنة.'
                : 'الاشتراكات تُدفع بالبطاقة فقط عبر صفحة دفع آمنة.',
            enabled: true,
            locked: locked,
          ),
          if (CardPaymentFlow.walletForSubscriptionsTesting) ...[
            SizedBox(height: 8.h),
            _paymentOption(
              value: 0,
              icon: Icons.account_balance_wallet_rounded,
              title: 'محفظة BeepGo',
              subtitle: _walletSubtitle(),
              enabled: true,
              locked: locked,
            ),
          ],
          SizedBox(height: 16.h),
        ],
        // Payment methods — same options and look as the one-way checkout
        if (!widget.subscription && _paidPass == null && _bookingReference == null) ...[
          _sectionTitle('طريقة الدفع'),
          SizedBox(height: 10.h),
          _paymentOption(
            value: 1,
            icon: Icons.money_rounded,
            title: 'الدفع نقدًا',
            enabled: !widget.subscription,
            locked: locked,
          ),
          SizedBox(height: 8.h),
          _paymentOption(
            icon: Icons.credit_card_rounded,
            title: 'بطاقة ائتمان',
            enabled: false,
            locked: locked,
          ),
          SizedBox(height: 8.h),
          _paymentOption(
            value: 0,
            icon: Icons.account_balance_wallet_rounded,
            title: 'محفظة BeepGo',
            subtitle: _walletSubtitle(),
            // wallet payment is an online payment: off until online payments are enabled
            enabled: _onlinePaymentsEnabled,
            locked: locked,
          ),
          SizedBox(height: 16.h),
        ],

        // Price summary (`MOBILE-05`)
        _sectionTitle('تفاصيل السعر'),
        SizedBox(height: 10.h),
        if (pricing != null)
          _priceCard([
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
          ], 'الإجمالي • ${widget.seats} مقعد', pricing['total_fare'], pricing['currency'])
        else if (_period != null && _plans[_period] != null)
          _planPriceCard(_plans[_period]!),

        if (_message != null) ...[
          SizedBox(height: 12.h),
          _messageBanner(),
        ],

        SizedBox(height: 12.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline_rounded, color: AppTheme.normalGrey, size: 14.sp),
            SizedBox(width: 6.w),
            Text(
              'وسائل الدفع الخاصة بك آمنة',
              style: TextStyle(
                fontSize: 12.sp,
                color: AppTheme.normalGrey,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),

        if (_paidPass != null || _cashPendingPass != null)
          Padding(
            padding: EdgeInsets.only(top: 8.h),
            child: TextButton(
              onPressed: _saving
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            RegularSubscriptionPassScreen(pass: _paidPass ?? _cashPendingPass),
                      ),
                    ),
              child: const Text('عرض الاشتراك'),
            ),
          ),
      ],
    );
  }

  String? _walletSubtitle() {
    if (!serviceLocator.isRegistered<ThisApplicationViewModel>()) return null;
    final vm = serviceLocator<ThisApplicationViewModel>();
    final balance = vm.currentUser?.wallet ?? 0.0;
    final text = Tools.formatPrice(vm, balance, 'ar');
    return text != null ? 'الرصيد المتاح: $text' : null;
  }

  Widget _sectionTitle(String text) => Text(
    text,
    style: TextStyle(
      fontSize: 14.sp,
      fontWeight: FontWeight.bold,
      color: AppTheme.primary,
    ),
  );

  // Card-style option matching PayForTripScreen._buildPaymentMethodOption.
  Widget _paymentOption({
    int? value,
    required IconData icon,
    required String title,
    String? subtitle,
    required bool enabled,
    required bool locked,
  }) {
    final bool isSelected = enabled &&
        (widget.subscription
            ? (_onlinePaymentsEnabled
                ? value == (CardPaymentFlow.walletForSubscriptionsTesting && _payment == 0 ? 0 : 2)
                : value == 1)
            : _payment == value);
    return GestureDetector(
      onTap: !enabled || locked || value == null ||
              (widget.subscription &&
                  (!_onlinePaymentsEnabled || !CardPaymentFlow.walletForSubscriptionsTesting))
          ? null
          : () => setState(() => _payment = value),
      child: Opacity(
        opacity: enabled ? 1.0 : 0.6,
        child: _optionShell(
          selected: isSelected,
          child: Row(
            children: [
              _optionIcon(icon),
              SizedBox(width: 14.w),
              Expanded(child: _optionTexts(title, subtitle)),
              if (!enabled) _comingSoonChip() else _checkDot(isSelected),
            ],
          ),
        ),
      ),
    );
  }

  Widget _planOption(String period, Map<String, dynamic> quote, bool locked) {
    final allowances = quote['allowances'] as Map;
    final pricing = quote['pricing'] as Map;
    final selected = _period == period;
    return GestureDetector(
      onTap: locked ? null : () => setState(() => _period = period),
      child: _optionShell(
        selected: selected,
        child: Row(
          children: [
            _optionIcon(
              period == 'weekly'
                  ? Icons.date_range_rounded
                  : Icons.calendar_month_rounded,
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: _optionTexts(
                period == 'weekly' ? 'اشتراك أسبوعي' : 'اشتراك شهري',
                '${allowances['outbound_rides_limit']} رحلة ذهاب + ${allowances['return_rides_limit']} رحلة عودة',
              ),
            ),
            Text(
              _amount(pricing['total_price']),
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary,
              ),
            ),
            SizedBox(width: 10.w),
            _checkDot(selected),
          ],
        ),
      ),
    );
  }

  Widget _optionShell({required bool selected, required Widget child}) =>
      Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 11.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(
            color: selected ? AppTheme.gold : const Color(0xFFEFF2F6),
            width: selected ? 2.w : 1.w,
          ),
        ),
        child: child,
      );

  Widget _optionIcon(IconData icon) => Container(
    padding: EdgeInsets.all(8.r),
    decoration: BoxDecoration(
      color: AppTheme.primary.withValues(alpha: 0.05),
      shape: BoxShape.circle,
    ),
    child: Icon(icon, color: AppTheme.primary, size: 20.sp),
  );

  Widget _optionTexts(String title, String? subtitle) => Column(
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
          style: TextStyle(fontSize: 10.5.sp, color: AppTheme.normalGrey),
        ),
    ],
  );

  Widget _comingSoonChip() => Container(
    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
    decoration: BoxDecoration(
      color: Colors.grey.shade100,
      borderRadius: BorderRadius.circular(6.r),
      border: Border.all(color: Colors.grey.shade300, width: 0.5.w),
    ),
    child: Text(
      'قريبًا',
      style: TextStyle(
        fontSize: 10.sp,
        color: Colors.grey.shade600,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  Widget _checkDot(bool selected) => Container(
    width: 20.r,
    height: 20.r,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: selected ? AppTheme.primary : const Color(0xFFD0D7DE),
        width: 2.w,
      ),
      color: selected ? AppTheme.primary : Colors.transparent,
    ),
    child: selected
        ? Icon(Icons.check_rounded, color: Colors.white, size: 12.sp)
        : null,
  );

  // Same container as PayForTripScreen._buildPriceSummaryCard.
  Widget _priceCard(
    List<Widget> rows,
    String totalLabel,
    Object? total,
    Object? currency,
  ) => Container(
    padding: EdgeInsets.all(16.r),
    decoration: BoxDecoration(
      color: const Color(0xFFF5F7FA),
      borderRadius: BorderRadius.circular(20.r),
      border: Border.all(color: const Color(0xFFEFF2F6)),
    ),
    child: Column(
      children: [
        for (int i = 0; i < rows.length; i++) ...[
          if (i > 0) SizedBox(height: 10.h),
          rows[i],
        ],
        const Divider(color: Color(0xFFDCDFE6), height: 24, thickness: 1),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              totalLabel,
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
              ),
            ),
            Text(
              _amount(total, currency),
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

  Widget _planPriceCard(Map<String, dynamic> quote) {
    final pricing = quote['pricing'] as Map;
    return _priceCard(
      [
        _priceRow('السعر قبل الخصم', pricing['subtotal_price']),
        _priceRow(
          'خصم الذهاب والعودة (${pricing['discount_percent']}٪)',
          pricing['discount_amount'],
          isDiscount: true,
        ),
      ],
      'الإجمالي',
      pricing['total_price'],
      null,
    );
  }

  Widget _messageBanner() {
    final bool ok = _paidPass != null;
    final Color color = ok ? AppTheme.success : AppTheme.error;
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            color: color,
            size: 20.sp,
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              _message!,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Sticky bar like PayForTripScreen._buildCheckoutBar: total + pay button.
  Widget _checkoutBar() {
    final pricing = _fare?['pricing'] as Map<String, dynamic>?;
    final plan = _period != null ? _plans[_period] : null;
    final Object? total = pricing != null
        ? pricing['total_fare']
        : (plan?['pricing'] as Map?)?['total_price'];
    return Container(
      padding: EdgeInsets.fromLTRB(
        16.w,
        12.h,
        16.w,
        12.h + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'الإجمالي',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: AppTheme.normalGrey,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                _amount(total, pricing?['currency']),
                style: TextStyle(
                  fontSize: 19.sp,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
          SizedBox(width: 16.w),
          Expanded(child: _confirmButton()),
        ],
      ),
    );
  }

  // Same button as PayForTripScreen._buildConfirmButton.
  Widget _confirmButton() {
    final String label = _refreshQuote
        ? 'تحديث عرض السعر'
        : _paidPass != null
        ? 'احجز الرحلتين بالاشتراك'
        : widget.subscription
        ? (_onlinePaymentsEnabled ? 'ادفع بالبطاقة' : 'اشترك وادفع نقدًا')
        : 'تأكيد الحجز';
    return SizedBox(
      height: 52.h,
      child: ElevatedButton.icon(
        onPressed: _saving || (!_refreshQuote && !widget.subscription && !_minorsConfirmed)
            ? null
            : (_refreshQuote ? _reload : _confirm),
        icon: _saving
            ? const SizedBox()
            : Icon(
                _refreshQuote
                    ? Icons.refresh_rounded
                    : Icons.check_circle_outline_rounded,
                color: Colors.white,
                size: 20.sp,
              ),
        label: _saving
            ? SizedBox(
                width: 20.r,
                height: 20.r,
                child: const CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
                ),
              )
            : Text(
                label,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.gold,
          disabledBackgroundColor: AppTheme.gold.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          elevation: 0,
        ),
      ),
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

  Widget _priceRow(
    String label,
    Object? amount, {
    Object? currency,
    bool isDiscount = false,
  }) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.sp,
            color: AppTheme.normalGrey,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      Text(
        (isDiscount ? '- ' : '') + _amount(amount, currency),
        style: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.bold,
          color: isDiscount ? Colors.red : AppTheme.primary,
        ),
      ),
    ],
  );
}
