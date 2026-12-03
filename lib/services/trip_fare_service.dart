import 'package:beepgo_customer/model/stop.dart';
import 'package:beepgo_customer/model/trip.dart';
import 'package:beepgo_customer/model/route_info.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/services/service_locator.dart';

class TripFareService {
  double? calculateFare({
    Stop? pickupStop,
    Stop? dropoffStop,
    RouteInfo? route,
    double? distanceKm,
    Trip? trip,
    double? searchResultPrice,
  }) {
    double? tryParse(dynamic val) {
      if (val == null) return null;
      final parsed = double.tryParse(val.toString());
      if (parsed != null && parsed > 0.0) {
        return parsed;
      }
      return null;
    }

    // 1. Search result price
    if (searchResultPrice != null) {
      final p = tryParse(searchResultPrice);
      if (p != null) return p;
    }

    // 2. Trip price
    if (trip != null) {
      final p = tryParse(trip.price);
      if (p != null) return p;
    }

    // 3. Route price, basePrice, fare, cost
    if (route != null) {
      double? p = tryParse(route.price);
      if (p != null) return p;

      p = tryParse(route.basePrice);
      if (p != null) return p;

      p = tryParse(route.fare);
      if (p != null) return p;

      p = tryParse(route.cost);
      if (p != null) return p;
    }

    // 4. Fallback matching routes list in view model
    final routeId = route?.id ?? trip?.routeId ?? trip?.route?.id;
    if (routeId != null) {
      final thisAppModel = serviceLocator<ThisApplicationViewModel>();
      final matchingRoute = thisAppModel.routes.firstWhere(
        (r) => r.id == routeId,
        orElse: () => RouteInfo(),
      );
      if (matchingRoute.id != null) {
        double? p = tryParse(matchingRoute.price);
        if (p != null) return p;

        p = tryParse(matchingRoute.basePrice);
        if (p != null) return p;

        p = tryParse(matchingRoute.fare);
        if (p != null) return p;

        p = tryParse(matchingRoute.cost);
        if (p != null) return p;
      }
    }

    return null;
  }
}
