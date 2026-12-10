import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// A-09: pick another departure time for an active pass. The server switches at once when
/// every remaining day has a seat; otherwise the customer waits in line for that time and
/// keeps the current one until the switch.
Future<bool?> showTimeChangeSheet(BuildContext context, {required WaitlistApi api, required String passId}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24.r))),
    builder: (_) => _TimeChangeSheet(api: api, passId: passId),
  );
}

class _TimeChangeSheet extends StatefulWidget {
  final WaitlistApi api;
  final String passId;

  const _TimeChangeSheet({required this.api, required this.passId});

  @override
  State<_TimeChangeSheet> createState() => _TimeChangeSheetState();
}

class _TimeChangeSheetState extends State<_TimeChangeSheet> {
  Map<String, dynamic>? _data;
  String? _error;
  int? _selected;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await widget.api.timeChangeOptions(widget.passId);
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = Tools.friendlyError(e));
    }
  }

  Future<void> _submit(bool ar) async {
    if (_selected == null) return;
    setState(() => _sending = true);
    try {
      final r = await widget.api.requestTimeChange(widget.passId, _selected!);
      final switched = r['result'] == 'switched';
      InAppBanner.show(
        title: switched
            ? (ar ? 'تم تغيير ميعاد اشتراكك' : 'Your departure time was changed')
            : (ar
                ? 'الميعاد الجديد ممتلئ في بعض الأيام. انضممت لقائمة الانتظار، وميعادك الحالي محفوظ لحد ما يتوفر.'
                : "The new time is full on some days. You're on its waitlist and keep your current time until it frees up."),
        type: switched ? InAppBannerType.success : InAppBannerType.info,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      InAppBanner.show(title: Tools.friendlyError(e), type: InAppBannerType.error);
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    final options = (_data?['options'] as List?)?.cast<Map>() ?? const [];
    final open = _data?['open_request'] as Map?;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 16.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(ar ? 'تغيير ميعاد الاشتراك' : 'Change departure time',
                style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
            SizedBox(height: 4.h),
            Text(
              ar
                  ? 'يبدأ الميعاد الجديد من ${_data?['switch_from'] ?? '—'} حتى نهاية اشتراكك. لو ممتلئ في أي يوم، تنضم لقائمة انتظاره وتحتفظ بميعادك الحالي.'
                  : "Starts ${_data?['switch_from'] ?? '—'} until your pass ends. If it's full on any day you join its waitlist and keep your current time.",
              style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey, height: 1.4),
            ),
            if (open != null) ...[
              SizedBox(height: 10.h),
              Container(
                padding: EdgeInsets.all(10.r),
                decoration: BoxDecoration(color: const Color(0xFFFFF6E5), borderRadius: BorderRadius.circular(12.r)),
                child: Text(
                  ar
                      ? 'لديك طلب تغيير قيد الانتظار (${open['request_code']}) — متوفر ${open['available_trips']} من ${open['required_trips']} يوم. اختيار ميعاد آخر يستبدله.'
                      : "Pending change (${open['request_code']}) — ${open['available_trips']} of ${open['required_trips']} days available. Choosing another time replaces it.",
                  style: TextStyle(fontSize: 12.sp, color: AppTheme.primary),
                ),
              ),
            ],
            SizedBox(height: 14.h),
            if (_error != null)
              Text(_error!, style: TextStyle(fontSize: 13.sp, color: const Color(0xFFB91C1C)))
            else if (_data == null)
              const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: AppTheme.primary)))
            else if (options.isEmpty)
              Text(ar ? 'لا توجد مواعيد أخرى على هذا الخط حالياً.' : 'No other times on this route right now.',
                  style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey))
            else
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: 320.h),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final o in options)
                      Padding(
                        padding: EdgeInsets.only(bottom: 8.h),
                        child: _option(o, ar),
                      ),
                  ],
                ),
              ),
            SizedBox(height: 12.h),
            SizedBox(
              height: 50.h,
              child: ElevatedButton(
                onPressed: (_selected == null || _sending) ? null : () => _submit(ar),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.gold,
                  foregroundColor: AppTheme.primary,
                  disabledBackgroundColor: const Color(0xFFE6EBF2),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                ),
                child: _sending
                    ? SizedBox(width: 22.r, height: 22.r, child: const CircularProgressIndicator(strokeWidth: 2.4, color: AppTheme.primary))
                    : Text(ar ? 'تأكيد الميعاد الجديد' : 'Confirm new time',
                        style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _option(Map o, bool ar) {
    final id = int.tryParse('${o['trip_id']}');
    final selected = id != null && id == _selected;
    final dep = Tools.to12h(o['departure_time']?.toString() ?? '', ar ? 'ar' : 'en');
    final arr = o['arrival_time'] != null ? Tools.to12h(o['arrival_time'].toString(), ar ? 'ar' : 'en') : null;
    return InkWell(
      borderRadius: BorderRadius.circular(14.r),
      onTap: id == null ? null : () => setState(() => _selected = id),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF6E5) : Colors.white,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: selected ? AppTheme.gold : AppTheme.primary.withValues(alpha: 0.12), width: selected ? 2 : 1),
        ),
        child: Row(
          children: [
            Icon(Icons.schedule_rounded, color: AppTheme.primary, size: 20.sp),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                arr == null ? dep : '$dep  ←  $arr',
                style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800, color: AppTheme.darkGrey),
              ),
            ),
            Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: selected ? AppTheme.gold : AppTheme.primary.withValues(alpha: 0.3), size: 22.sp),
          ],
        ),
      ),
    );
  }
}
