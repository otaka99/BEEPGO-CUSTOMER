import 'package:flutter/foundation.dart';
import 'package:beepgo_customer/model/trip.dart';

class TripsListResponse {
  List<List<Trip>>? items = [];

  TripsListResponse({this.items});

  factory TripsListResponse.fromJson(dynamic list) {
    if (list == null) {
      if (kDebugMode) {
        debugPrint('[TripsListResponse] list is null');
      }
      return TripsListResponse(items: []);
    }

    if (list is! List) {
      if (kDebugMode) {
        debugPrint('[TripsListResponse] list is not a List: ${list.runtimeType}');
      }
      throw Exception('Expected a list of trips but received ${list.runtimeType}');
    }

    if (list.isEmpty) {
      if (kDebugMode) {
        debugPrint('[TripsListResponse] list is empty');
      }
      return TripsListResponse(items: []);
    }

    // Check the first element shape
    final firstElement = list[0];
    if (firstElement is List) {
      if (kDebugMode) {
        debugPrint('response shape: nested');
      }
      try {
        final nestedItems = list.map((innerList) {
          if (innerList is! List) {
            throw Exception('Invalid JSON format: Expected a list of lists');
          }
          return innerList.map((p) {
            try {
              return Trip.fromJson(p);
            } catch (e, stackTrace) {
              if (kDebugMode) {
                debugPrint('[TripsListResponse] Error parsing trip in nested list: $e');
                debugPrint('[TripsListResponse] Raw trip JSON: $p');
                debugPrint('[TripsListResponse] StackTrace: $stackTrace');
              }
              rethrow;
            }
          }).toList();
        }).toList();
        
        if (kDebugMode) {
          int count = 0;
          for (var group in nestedItems) {
            count += group.length;
          }
          debugPrint('parsed trips count: $count');
        }
        return TripsListResponse(items: nestedItems);
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[TripsListResponse] Error parsing nested list: $e');
        }
        rethrow;
      }
    } else if (firstElement is Map) {
      if (kDebugMode) {
        debugPrint('response shape: flat');
      }
      try {
        final flatItems = list.map((item) {
          try {
            return [Trip.fromJson(item)];
          } catch (e, stackTrace) {
            if (kDebugMode) {
              debugPrint('[TripsListResponse] Error parsing trip in flat list: $e');
              debugPrint('[TripsListResponse] Raw trip JSON: $item');
              debugPrint('[TripsListResponse] StackTrace: $stackTrace');
            }
            rethrow;
          }
        }).toList();
        
        if (kDebugMode) {
          debugPrint('parsed trips count: ${flatItems.length}');
        }
        return TripsListResponse(items: flatItems);
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[TripsListResponse] Error parsing flat list: $e');
        }
        rethrow;
      }
    } else {
      if (kDebugMode) {
        debugPrint('[TripsListResponse] Unexpected response shape: first element is ${firstElement.runtimeType}');
      }
      throw Exception('Unexpected response shape: first element is ${firstElement.runtimeType}');
    }
  }
}