import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/gui/screens/subscription_discovery_screen.dart';
import 'package:beepgo_customer/gui/screens/subscription_selection.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/auth.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

class _Apis extends Fake implements AllApis {}
class _Auth extends Fake implements Auth {}
class _DiscoveryModel extends ThisApplicationViewModel {
  late void Function(List<SubscriptionRoute>) complete;
  late VoidCallback fail;

  @override
  void getAvailableSubscriptionTripsEndpoint({
    String? startAddress, String? destinationAddress, double? startLat, double? startLng,
    double? endLat, double? endLng, String? date, String? dateFrom, String? dateTo,
    String? startStopId, String? endStopId, void Function()? onFailure,
    void Function(List<SubscriptionRoute>)? onFinished, void Function(Map<String, dynamic>)? onDebugInfo,
  }) {
    complete = onFinished!;
    fail = onFailure!;
  }
}

void main() {
  test('a backend route without plans cannot create a selection', () {
    expect(initialSubscriptionState(route: SubscriptionRoute.fromJson({'id': '1', 'plans': []})), isNull);
  });

  test('plan details use the server values even for a recognized period', () {
    final plan = SubscriptionPlan.fromJson({'id': '7', 'period_type': 'weekly',
      'rides_limit': 6, 'duration_days': 5, 'name_en': 'Six rides', 'description_en': 'From the server'});
    expect(plan.effectiveRidesLimit, 6);
    expect(plan.effectiveDurationDays, 5);
    expect(plan.localizedName(false), 'Six rides');
    expect(plan.localizedDescription(false), 'From the server');
  });

  for (final failed in [false, true]) {
    testWidgets('discovery resolves loading to ${failed ? 'error' : 'empty'}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      serviceLocator.registerSingleton<AllApis>(_Apis());
      serviceLocator.registerSingleton<Auth>(_Auth());
      final model = _DiscoveryModel();
      serviceLocator.registerSingleton<ThisApplicationViewModel>(model);
      addTearDown(() async { await serviceLocator.reset(); model.dispose(); });
      await tester.pumpWidget(ScreenUtilInit(
        builder: (_, child) => MaterialApp(home: child),
        child: ChangeNotifierProvider<ThisApplicationViewModel>.value(value: model, child: const SubscriptionDiscoveryScreen()),
      ));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      // the list loads once the saved location / GPS check finishes
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      if (failed) { model.fail(); } else { model.complete([]); }
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text(failed ? 'Unable to load subscriptions' : 'لا توجد رحلات اشتراك متاحة حالياً'), findsOneWidget);
    });
  }
}
