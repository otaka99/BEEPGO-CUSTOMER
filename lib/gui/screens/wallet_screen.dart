import 'dart:convert';

import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../../widgets.dart';

/// BeepGo wallet = a credit balance. It grows from refunds and customer-service credit and
/// pays for trips and subscriptions. Customers can't top it up themselves.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  WalletScreenState createState() => WalletScreenState();
}

class _WalletEntry {
  final double amount;
  final double balanceAfter;
  final String type;
  final String? description;
  final DateTime? createdAt;

  _WalletEntry.fromJson(Map<String, dynamic> j)
      : amount = double.tryParse('${j['amount']}') ?? 0,
        balanceAfter = double.tryParse('${j['balance_after']}') ?? 0,
        type = '${j['type']}',
        description = j['description']?.toString(),
        createdAt = DateTime.tryParse('${j['created_at']}')?.toLocal();
}

class WalletScreenState extends State<WalletScreen> {
  final ThisApplicationViewModel _vm = serviceLocator<ThisApplicationViewModel>();
  bool _loading = true;
  String? _error;
  double? _balance;
  List<_WalletEntry> _entries = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = _vm.apiToken;
    if (token == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final resp = await http.get(
        AllApis().getFullUrl('api/users/wallet-transactions'),
        headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
      ).timeout(Duration(seconds: Constant.timeOut));
      if (resp.statusCode != 200) throw Exception('status ${resp.statusCode}');
      final data = (jsonDecode(utf8.decode(resp.bodyBytes)) as Map)['data'] as Map;
      if (!mounted) return;
      setState(() {
        _balance = double.tryParse('${data['balance']}');
        _entries = ((data['transactions'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => _WalletEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = Tools.friendlyError(e);
        _loading = false;
      });
    }
  }

  String _money(double v, bool ar) {
    final s = NumberFormat('#,##0.00', 'en').format(v);
    return ar ? '$s جنيه' : 'EGP $s';
  }

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    return Consumer<ThisApplicationViewModel>(
      builder: (context, vm, _) => Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        appBar: BeepGoAppHeader(
          title: ar ? 'رصيدي' : 'My balance',
          showBackButton: Navigator.canPop(context),
        ),
        body: vm.isLoggedIn != true
            ? signInOut(context, widget)
            : RefreshIndicator(
                onRefresh: _load,
                color: AppTheme.primary,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
                  children: [
                    _balanceCard(ar, _balance ?? vm.currentUser?.wallet ?? 0),
                    SizedBox(height: 14.h),
                    _howItWorks(ar),
                    SizedBox(height: 20.h),
                    Text(ar ? 'سجل الرصيد' : 'Balance history',
                        style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
                    SizedBox(height: 10.h),
                    if (_loading)
                      Padding(
                        padding: EdgeInsets.all(24.r),
                        child: const Center(child: CircularProgressIndicator(color: AppTheme.primary)),
                      )
                    else if (_error != null)
                      _message(Icons.cloud_off_rounded, _error!)
                    else if (_entries.isEmpty)
                      _message(Icons.history_rounded, ar ? 'لا توجد حركات على رصيدك بعد.' : 'No balance activity yet.')
                    else
                      for (final e in _entries) ...[
                        _entryTile(e, ar),
                        SizedBox(height: 10.h),
                      ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _balanceCard(bool ar, double balance) {
    return Container(
      padding: EdgeInsets.all(20.r),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [AppTheme.primary, Color(0xFF061B40)],
        ),
        borderRadius: BorderRadius.circular(22.r),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ar ? 'رصيدك في BeepGo' : 'Your BeepGo balance',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13.sp)),
                SizedBox(height: 6.h),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(_money(balance, ar),
                      style: TextStyle(color: Colors.white, fontSize: 28.sp, fontWeight: FontWeight.w900)),
                ),
                SizedBox(height: 6.h),
                Text(ar ? 'يمكنك استخدامه لدفع رحلاتك واشتراكاتك.' : 'Use it to pay for trips and subscriptions.',
                    style: TextStyle(color: AppTheme.gold, fontSize: 12.5.sp, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          Container(
            width: 52.r,
            height: 52.r,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.10), shape: BoxShape.circle),
            child: Icon(Icons.account_balance_wallet_rounded, color: AppTheme.gold, size: 26.sp),
          ),
        ],
      ),
    );
  }

  Widget _howItWorks(bool ar) {
    Widget row(IconData icon, String text) => Padding(
          padding: EdgeInsets.symmetric(vertical: 5.h),
          child: Row(
            children: [
              Icon(icon, size: 18.sp, color: AppTheme.primary),
              SizedBox(width: 10.w),
              Expanded(child: Text(text, style: TextStyle(fontSize: 12.5.sp, color: AppTheme.darkGrey, height: 1.35))),
            ],
          ),
        );
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(ar ? 'كيف يُضاف الرصيد؟' : 'How does credit get added?',
              style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
          SizedBox(height: 6.h),
          row(Icons.assignment_return_rounded,
              ar ? 'عند استرداد مبلغ رحلة أو اشتراك لك.' : 'When a trip or subscription amount is refunded to you.'),
          row(Icons.support_agent_rounded,
              ar ? 'تعويض أو إضافة من خدمة العملاء.' : 'Compensation or credit from customer service.'),
          row(Icons.info_outline_rounded,
              ar ? 'الرصيد لا يُشحن من التطبيق.' : "Balance can't be topped up in the app."),
        ],
      ),
    );
  }

  Widget _message(IconData icon, String text) => Padding(
        padding: EdgeInsets.symmetric(vertical: 28.h),
        child: Column(
          children: [
            Icon(icon, size: 48.sp, color: AppTheme.primary.withValues(alpha: 0.2)),
            SizedBox(height: 10.h),
            Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey)),
          ],
        ),
      );

  Widget _entryTile(_WalletEntry e, bool ar) {
    final credit = e.amount >= 0;
    final (IconData icon, String label) = switch (e.type) {
      'refund' => (Icons.assignment_return_rounded, ar ? 'استرداد' : 'Refund'),
      'cancellation_refund' => (Icons.event_busy_rounded, ar ? 'إلغاء حجز' : 'Booking cancelled'),
      'cs_credit' => (Icons.support_agent_rounded, ar ? 'من خدمة العملاء' : 'Customer service'),
      'trip_payment' => (Icons.directions_bus_rounded, ar ? 'دفع رحلة' : 'Trip payment'),
      'subscription_payment' => (Icons.card_membership_rounded, ar ? 'دفع اشتراك' : 'Subscription payment'),
      'topup' => (Icons.add_card_rounded, ar ? 'شحن رصيد' : 'Top-up'),
      _ => (Icons.tune_rounded, ar ? 'تسوية' : 'Adjustment'),
    };
    final date = e.createdAt == null
        ? ''
        : Tools.toLatinDigits(DateFormat('d MMMM yyyy · h:mm a', ar ? 'ar' : 'en').format(e.createdAt!));
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16.r)),
      child: Row(
        children: [
          Container(
            width: 40.r,
            height: 40.r,
            decoration: BoxDecoration(
              color: credit ? const Color(0xFFEAF7EF) : const Color(0xFFEEF2FA),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20.sp, color: credit ? const Color(0xFF15803D) : AppTheme.primary),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
                if ((e.description ?? '').isNotEmpty)
                  Text(e.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.sp, color: AppTheme.darkGrey)),
                SizedBox(height: 2.h),
                Text(date, style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey)),
              ],
            ),
          ),
          Text(
            '${credit ? '+' : '−'}${_money(e.amount.abs(), ar)}',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w800,
              color: credit ? const Color(0xFF15803D) : AppTheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}
