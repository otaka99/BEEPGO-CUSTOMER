import 'place.dart';

class SubscriptionStop {
  final String? id;
  final String name;
  final String timeOffset;
  final String description;
  final String? plannedTimestamp;
  final String? plannedTime;
  final double? lat;
  final double? lng;

  const SubscriptionStop({
    this.id,
    required this.name,
    required this.timeOffset,
    required this.description,
    this.plannedTimestamp,
    this.plannedTime,
    this.lat,
    this.lng,
  });

  factory SubscriptionStop.fromJson(Map<String, dynamic> json) {
    final pTimestamp = json['planned_timestamp']?.toString() ?? json['plannedTimestamp']?.toString();
    final pTime = json['planned_time']?.toString() ?? json['plannedTime']?.toString() ?? json['time_offset']?.toString() ?? json['timeOffset']?.toString() ?? '';
    final rawLat = json['latitude'] ?? json['lat'];
    final rawLng = json['longitude'] ?? json['lng'];
    return SubscriptionStop(
      id: json['id']?.toString(),
      name: json['name']?.toString() ?? '',
      timeOffset: pTime,
      description: json['description']?.toString() ?? '',
      plannedTimestamp: pTimestamp,
      plannedTime: pTime.isNotEmpty ? pTime : null,
      lat: rawLat != null ? double.tryParse(rawLat.toString()) : null,
      lng: rawLng != null ? double.tryParse(rawLng.toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'time_offset': timeOffset,
      'description': description,
      if (plannedTimestamp != null) 'planned_timestamp': plannedTimestamp,
      if (plannedTime != null) 'planned_time': plannedTime,
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
    };
  }
}

class SubscriptionPlan {
  final String id;
  final String name;
  final double price;
  final String description;
  final int? durationDays;
  final int? totalRides;

  final String? nameEn;
  final String? nameAr;
  final String? periodType;
  final double? discountPercent;
  final int? ridesLimit;
  final String? descriptionEn;
  final String? descriptionAr;

  const SubscriptionPlan({
    required this.id,
    required this.name,
    required this.price,
    required this.description,
    this.durationDays,
    this.totalRides,
    this.nameEn,
    this.nameAr,
    this.periodType,
    this.discountPercent,
    this.ridesLimit,
    this.descriptionEn,
    this.descriptionAr,
  });

  static String? normalizePeriodType({
    String? rawPeriodType,
    String? rawId,
    String? rawName,
    int? rawRides,
    int? rawDays,
  }) {
    final pt = (rawPeriodType ?? '').toLowerCase().trim();
    if (pt == 'weekly' || pt == 'week') return 'weekly';
    if (pt == 'monthly' || pt == 'month') return 'monthly';
    if (pt.isNotEmpty) return pt;

    final idLower = (rawId ?? '').toLowerCase().trim();
    if (idLower == 'weekly' || idLower == 'plan_weekly') return 'weekly';
    if (idLower == 'monthly' || idLower == 'plan_monthly') return 'monthly';

    final nameLower = (rawName ?? '').toLowerCase().trim();
    if (nameLower.contains('week') || nameLower.contains('أسبوع') || nameLower.contains('اسبوع')) {
      return 'weekly';
    }
    if (nameLower.contains('month') || nameLower.contains('شهر')) {
      if (!nameLower.contains('3') && !nameLower.contains('quarter') && !nameLower.contains('ربع')) {
        return 'monthly';
      }
    }

    if (rawRides == 10 || rawDays == 7) return 'weekly';
    if (rawRides == 44 || rawDays == 30) return 'monthly';

    return null;
  }

  bool get isWeekly => (periodType ?? '').toLowerCase() == 'weekly';
  bool get isMonthly => (periodType ?? '').toLowerCase() == 'monthly';
  bool get isSupportedPeriod => isWeekly || isMonthly;

  int get effectiveRidesLimit => ridesLimit ?? totalRides ?? 0;
  int get effectiveDurationDays => durationDays ?? 0;

  String localizedTypeLabel(bool isAr) {
    if (isWeekly) return isAr ? 'أسبوعي' : 'Weekly';
    if (isMonthly) return isAr ? 'شهري' : 'Monthly';
    return isAr ? (nameAr ?? name) : (nameEn ?? name);
  }

  String localizedName(bool isAr) {
    if (isAr && nameAr != null && nameAr!.trim().isNotEmpty) return nameAr!;
    if (!isAr && nameEn != null && nameEn!.trim().isNotEmpty) return nameEn!;
    return name;
  }

  String localizedDescription(bool isAr) {
    if (isAr && descriptionAr?.isNotEmpty == true) return descriptionAr!;
    if (!isAr && descriptionEn?.isNotEmpty == true) return descriptionEn!;
    if (description.isEmpty && effectiveRidesLimit > 0 && effectiveDurationDays > 0) {
      return isAr ? '$effectiveRidesLimit رحلة صالحة لمدة $effectiveDurationDays يوم' : '$effectiveRidesLimit rides valid for $effectiveDurationDays days';
    }
    return description;
  }

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) {
    final rawId = json['id']?.toString() ?? '';
    final rawName = json['name']?.toString() ?? json['name_en']?.toString() ?? json['name_ar']?.toString() ?? '';
    final rawRides = json['rides_limit'] != null
        ? int.tryParse(json['rides_limit'].toString())
        : (json['total_rides'] != null ? int.tryParse(json['total_rides'].toString()) : null);
    final rawDays = json['duration_days'] != null ? int.tryParse(json['duration_days'].toString()) : null;
    final normalizedPeriod = normalizePeriodType(
      rawPeriodType: json['period_type']?.toString(),
      rawId: rawId,
      rawName: rawName,
      rawRides: rawRides,
      rawDays: rawDays,
    );

    return SubscriptionPlan(
      id: rawId.isNotEmpty ? rawId : (normalizedPeriod ?? ''),
      name: rawName,
      price: double.tryParse(json['price']?.toString() ?? '') ?? 0.0,
      description: json['description']?.toString() ?? '',
      durationDays: rawDays,
      totalRides: rawRides,
      nameEn: json['name_en']?.toString(),
      nameAr: json['name_ar']?.toString(),
      periodType: normalizedPeriod,
      discountPercent: json['discount_percent'] != null ? double.tryParse(json['discount_percent'].toString()) : null,
      ridesLimit: rawRides,
      descriptionEn: json['description_en']?.toString(),
      descriptionAr: json['description_ar']?.toString(),
    );
  }

  SubscriptionPlan copyWith({
    String? id,
    String? name,
    double? price,
    String? description,
    int? durationDays,
    int? totalRides,
    String? nameEn,
    String? nameAr,
    String? periodType,
    double? discountPercent,
    int? ridesLimit,
    String? descriptionEn,
    String? descriptionAr,
  }) {
    return SubscriptionPlan(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      description: description ?? this.description,
      durationDays: durationDays ?? this.durationDays,
      totalRides: totalRides ?? this.totalRides,
      nameEn: nameEn ?? this.nameEn,
      nameAr: nameAr ?? this.nameAr,
      periodType: periodType ?? this.periodType,
      discountPercent: discountPercent ?? this.discountPercent,
      ridesLimit: ridesLimit ?? this.ridesLimit,
      descriptionEn: descriptionEn ?? this.descriptionEn,
      descriptionAr: descriptionAr ?? this.descriptionAr,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'description': description,
      'duration_days': durationDays,
      'total_rides': totalRides,
      'name_en': nameEn,
      'name_ar': nameAr,
      'period_type': periodType,
      'discount_percent': discountPercent,
      'rides_limit': ridesLimit,
      'description_en': descriptionEn,
      'description_ar': descriptionAr,
    };
  }
}

class SubscriptionOccurrence {
  final int plannedTripId;
  final String plannedDate;
  final String startTime;
  final String? firstStopTime;
  final String? lastStopTime;
  final int? driverId;
  final bool hasDriver;
  final int? busId;
  final bool hasBus;
  final int vehicleCapacity;
  final int reservedSeats;
  final int? availableSeats;
  final bool isSoldOut;
  final List<Map<String, dynamic>> stopTimings;
  final String? parentTripId;
  final String? routeId;
  final bool supportsRoundTrip;
  final String? originStopName;
  final String? destinationStopName;
  final int? durationMinutes;
  final int? roundTripGroupId;

  const SubscriptionOccurrence({
    required this.plannedTripId,
    required this.plannedDate,
    required this.startTime,
    this.firstStopTime,
    this.lastStopTime,
    this.driverId,
    this.hasDriver = true,
    this.busId,
    this.hasBus = true,
    this.vehicleCapacity = 0,
    this.reservedSeats = 0,
    this.availableSeats,
    this.isSoldOut = false,
    required this.stopTimings,
    this.parentTripId,
    this.routeId,
    this.supportsRoundTrip = false,
    this.originStopName,
    this.destinationStopName,
    this.durationMinutes,
    this.roundTripGroupId,
  });

  factory SubscriptionOccurrence.fromJson(
    Map<String, dynamic> json, {
    String? parentTripId,
    String? routeId,
    bool supportsRoundTrip = false,
  }) {
    final timingsList = json['stop_timings'] as List<dynamic>? ?? [];
    final parsedTimings = timingsList.map((x) => Map<String, dynamic>.from(x as Map)).toList();
    final dId = json['driver_id'] != null ? int.tryParse(json['driver_id'].toString()) : null;
    final bId = json['bus_id'] != null ? int.tryParse(json['bus_id'].toString()) : null;
    final hasD = json['has_driver'] != null ? (json['has_driver'] == true || json['has_driver'] == 1 || json['has_driver'] == '1') : (dId != null && dId > 0);
    final hasB = json['has_bus'] != null ? (json['has_bus'] == true || json['has_bus'] == 1 || json['has_bus'] == '1') : (bId != null && bId > 0);
    final cap = int.tryParse(json['vehicle_capacity']?.toString() ?? json['total_seats']?.toString() ?? '0') ?? 0;
    final res = int.tryParse(json['reserved_seats']?.toString() ?? '0') ?? 0;
    final int? avail = json['available_seats'] != null
        ? int.tryParse(json['available_seats'].toString())
        : (json['remaining_seats'] != null ? int.tryParse(json['remaining_seats'].toString()) : null);
    final bool soldOut = json['is_sold_out'] == true || (hasB && avail != null && avail <= 0);

    final pTripId = json['parent_trip_id']?.toString() ?? json['trip_id']?.toString() ?? parentTripId;
    final rId = json['route_id']?.toString() ?? routeId;
    final occHasRtLink = json['return_route_id'] != null || json['round_trip_group_id'] != null || json['return_route'] != null;
    final occIsRt = (json['is_round_trip'] == true || json['trip_type']?.toString() == 'round_trip') && (occHasRtLink || json['is_round_trip'] == true);

    final firstStopName = parsedTimings.isNotEmpty
        ? (parsedTimings.first['stop_name'] ?? parsedTimings.first['name'])?.toString()
        : null;
    final lastStopName = parsedTimings.isNotEmpty
        ? (parsedTimings.last['stop_name'] ?? parsedTimings.last['name'])?.toString()
        : null;

    return SubscriptionOccurrence(
      plannedTripId: int.tryParse(json['planned_trip_id']?.toString() ?? json['id']?.toString() ?? '0') ?? 0,
      plannedDate: json['planned_date']?.toString() ?? '',
      startTime: json['start_time']?.toString() ?? json['first_stop_time']?.toString() ?? '',
      firstStopTime: json['first_stop_time']?.toString(),
      lastStopTime: json['last_stop_time']?.toString(),
      driverId: dId,
      hasDriver: hasD,
      busId: bId,
      hasBus: hasB,
      vehicleCapacity: cap,
      reservedSeats: res,
      availableSeats: avail,
      isSoldOut: soldOut,
      stopTimings: parsedTimings,
      parentTripId: pTripId,
      routeId: rId,
      supportsRoundTrip: supportsRoundTrip || occIsRt,
      originStopName: json['origin_stop_name']?.toString() ?? firstStopName,
      destinationStopName: json['destination_stop_name']?.toString() ?? lastStopName,
      durationMinutes: json['duration_minutes'] != null ? int.tryParse(json['duration_minutes'].toString()) : null,
      roundTripGroupId: json['round_trip_group_id'] != null ? int.tryParse(json['round_trip_group_id'].toString()) : null,
    );
  }

  String? getPickupTimeForStop(String? stopId) {
    if (stopId == null) return null;
    for (var t in stopTimings) {
      if (t['stop_id']?.toString() == stopId.toString()) {
        final pTime = t['planned_time']?.toString() ?? t['time_offset']?.toString();
        if (pTime != null && pTime.isNotEmpty) {
          return pTime;
        }
      }
    }
    return null;
  }
}

class SubscriptionRoute {
  final String id;
  final String from;
  final String to;
  final String? routeName;
  final List<SubscriptionStop> stops;
  final List<String> schedules;
  final List<SubscriptionPlan> plans;
  final List<SubscriptionOccurrence> occurrences;
  final int totalSeats;
  final Map<String, int> remainingSeatsPerSchedule;
  final String statusTag;
  final bool? availableForSubscription;
  final bool? subscriptionOnly;
  final String? parentTripId;
  final String? plannedTripId;
  final String? tripId;
  final String? routeId;
  final String? plannedDate;
  final String? departureTime;
  final double? weeklyDiscountPercent;
  final double? monthlyDiscountPercent;
  final bool supportsRoundTrip;
  final String? returnRouteId;
  final String? returnRouteName;
  final double? roundTripWeeklyDiscountPercent;
  final double? roundTripMonthlyDiscountPercent;

  const SubscriptionRoute({
    required this.id,
    required this.from,
    required this.to,
    this.routeName,
    required this.stops,
    required this.schedules,
    required this.plans,
    this.occurrences = const [],
    required this.totalSeats,
    required this.remainingSeatsPerSchedule,
    required this.statusTag,
    this.availableForSubscription,
    this.subscriptionOnly,
    this.parentTripId,
    this.plannedTripId,
    this.tripId,
    this.routeId,
    this.plannedDate,
    this.departureTime,
    this.weeklyDiscountPercent,
    this.monthlyDiscountPercent,
    this.supportsRoundTrip = false,
    this.returnRouteId,
    this.returnRouteName,
    this.roundTripWeeklyDiscountPercent,
    this.roundTripMonthlyDiscountPercent,
  });

  factory SubscriptionRoute.fromJson(Map<String, dynamic> json) {
    var stopsList = json['stops'] as List<dynamic>?;
    var plansList = (json['plans'] as List<dynamic>?) ?? (json['active_plans'] as List<dynamic>?);
    var schedulesList = json['schedules'] as List<dynamic>?;
    var occurrencesList = json['occurrences'] as List<dynamic>?;
    var seatsMap = json['remaining_seats_per_schedule'] ?? json['remainingSeatsPerSchedule'];

    bool? parseBool(dynamic val) {
      if (val == null) return null;
      if (val is bool) return val;
      if (val is num) return val == 1;
      final s = val.toString().toLowerCase().trim();
      return s == '1' || s == 'true';
    }

    final parentJson = (json['trip'] is Map<String, dynamic>)
        ? json['trip']
        : ((json['parent_trip'] is Map<String, dynamic>)
            ? json['parent_trip']
            : ((json['parentTrip'] is Map<String, dynamic>)
                ? json['parentTrip']
                : null));

    final routeJson = (json['route'] is Map<String, dynamic>)
        ? json['route']
        : ((json['line'] is Map<String, dynamic>)
            ? json['line']
            : null);

    bool? availSub = parseBool(json['available_for_subscription']) ??
        parseBool(json['availableForSubscription']);

    bool? subOnly = parseBool(json['subscription_only']) ??
        parseBool(json['subscriptionOnly']);

    String? pTripId;
    if (parentJson != null) {
      pTripId = parentJson['id']?.toString();
      final parentAvailSub = parseBool(parentJson['available_for_subscription']) ??
          parseBool(parentJson['availableForSubscription']);

      final parentSubOnly = parseBool(parentJson['subscription_only']) ??
          parseBool(parentJson['subscriptionOnly']);

      if (parentAvailSub != null) availSub = parentAvailSub;
      if (parentSubOnly != null) subOnly = parentSubOnly;
    }

    final String? plannedTripIdStr = json['planned_trip_id']?.toString() ?? json['id']?.toString();
    final String? tripIdStr = json['trip_id']?.toString() ?? parentJson?['id']?.toString();
    final String? routeIdStr = json['route_id']?.toString() ?? parentJson?['route_id']?.toString() ?? routeJson?['id']?.toString();
    final String? plannedDateStr = json['planned_date']?.toString();

    String? departureTimeStr;
    if (json['first_stop_time'] != null && json['first_stop_time'].toString().isNotEmpty) {
      departureTimeStr = json['first_stop_time']?.toString();
    } else if (json['start_time'] != null && json['start_time'].toString().isNotEmpty) {
      departureTimeStr = json['start_time']?.toString();
    } else if (json['departure_time'] != null && json['departure_time'].toString().isNotEmpty) {
      departureTimeStr = json['departure_time']?.toString();
    } else if (parentJson != null && parentJson['first_stop_time'] != null && parentJson['first_stop_time'].toString().isNotEmpty) {
      departureTimeStr = parentJson['first_stop_time']?.toString();
    }

    final List<String> parsedSchedules = [];
    if (schedulesList != null && schedulesList.isNotEmpty) {
      parsedSchedules.addAll(schedulesList.map((x) => x.toString()));
    } else if (departureTimeStr != null && departureTimeStr.isNotEmpty) {
      parsedSchedules.add(departureTimeStr);
    }

    Map<String, int> finalSeatsMap = {};
    if (seatsMap != null) {
      finalSeatsMap = Map<String, int>.from(seatsMap.map((k, v) => MapEntry(k.toString(), int.tryParse(v.toString()) ?? 0)));
    } else if (departureTimeStr != null) {
      final int remSeats = json['remaining_seats'] != null 
          ? (int.tryParse(json['remaining_seats'].toString()) ?? 12)
          : (json['total_seats'] != null ? (int.tryParse(json['total_seats'].toString()) ?? 12) : 12);
      finalSeatsMap[departureTimeStr] = remSeats;
    }

    final String fromStr = json['from']?.toString() ??
        parentJson?['from']?.toString() ??
        routeJson?['from']?.toString() ??
        '';
    final String toStr = json['to']?.toString() ??
        parentJson?['to']?.toString() ??
        routeJson?['to']?.toString() ??
        '';
    final String? nestedRouteName =
        routeJson?['original_name']?.toString() ??
        routeJson?['route_name']?.toString() ??
        routeJson?['name']?.toString();
    final String? routeNameStr =
        (nestedRouteName != null && nestedRouteName.trim().isNotEmpty)
            ? nestedRouteName.trim()
            : (json['route_name']?.toString() ??
                parentJson?['route_name']?.toString());

    final double? weeklyDisc = double.tryParse(
      (json['weekly_discount_percentage'] ?? routeJson?['weekly_discount_percentage'] ?? '')
          .toString(),
    );
    final double? monthlyDisc = double.tryParse(
      (json['monthly_discount_percentage'] ?? routeJson?['monthly_discount_percentage'] ?? '')
          .toString(),
    );
    final double? rtWeeklyDisc = double.tryParse(
      (json['round_trip_weekly_discount_percentage'] ?? parentJson?['round_trip_weekly_discount_percentage'] ?? '')
          .toString(),
    );
    final double? rtMonthlyDisc = double.tryParse(
      (json['round_trip_monthly_discount_percentage'] ?? parentJson?['round_trip_monthly_discount_percentage'] ?? '')
          .toString(),
    );

    final returnRouteJson = json['return_route'] is Map
        ? Map<String, dynamic>.from(json['return_route'] as Map)
        : (parentJson?['return_route'] is Map
            ? Map<String, dynamic>.from(parentJson!['return_route'] as Map)
            : null);
    final String? returnRouteIdStr = (json['return_route_id'] ??
            parentJson?['return_route_id'] ??
            returnRouteJson?['id'])
        ?.toString();
    final String? returnRouteNameStr = returnRouteJson?['name']?.toString();
    final bool topLevelRt = (parseBool(json['is_round_trip']) == true ||
            json['trip_type']?.toString() == 'round_trip' ||
            parentJson?['trip_type']?.toString() == 'round_trip') &&
        (returnRouteIdStr != null ||
            json['round_trip_group_id'] != null ||
            parseBool(json['is_round_trip']) == true);

    final List<SubscriptionPlan> parsedPlans = plansList != null
        ? plansList
            .whereType<Map>()
            .map((x) => SubscriptionPlan.fromJson(Map<String, dynamic>.from(x)))
            .where((p) => p.isSupportedPeriod)
            .toList()
        : [];
    parsedPlans.sort((a, b) => (a.isWeekly ? 0 : 1).compareTo(b.isWeekly ? 0 : 1));

    final parsedOccurrences = occurrencesList != null
        ? occurrencesList
            .whereType<Map>()
            .map((x) => SubscriptionOccurrence.fromJson(
                  Map<String, dynamic>.from(x),
                  parentTripId: pTripId ?? tripIdStr,
                  routeId: routeIdStr,
                  supportsRoundTrip: topLevelRt,
                ))
            .toList()
        : <SubscriptionOccurrence>[];

    return SubscriptionRoute(
      id: json['id']?.toString() ?? '',
      from: fromStr,
      to: toStr,
      routeName: routeNameStr,
      stops: stopsList != null ? stopsList.map((x) => SubscriptionStop.fromJson(x)).toList() : [],
      plans: parsedPlans,
      occurrences: parsedOccurrences,
      schedules: parsedSchedules,
      totalSeats: json['total_seats'] != null ? int.tryParse(json['total_seats'].toString()) ?? 0 : 0,
      remainingSeatsPerSchedule: finalSeatsMap,
      statusTag: json['status_tag']?.toString() ?? json['statusTag']?.toString() ?? '',
      availableForSubscription: availSub,
      subscriptionOnly: subOnly,
      parentTripId: pTripId,
      plannedTripId: plannedTripIdStr,
      tripId: tripIdStr,
      routeId: routeIdStr,
      plannedDate: plannedDateStr,
      departureTime: departureTimeStr,
      weeklyDiscountPercent: weeklyDisc,
      monthlyDiscountPercent: monthlyDisc,
      supportsRoundTrip: topLevelRt || parsedOccurrences.any((o) => o.supportsRoundTrip),
      returnRouteId: returnRouteIdStr,
      returnRouteName: returnRouteNameStr,
      roundTripWeeklyDiscountPercent: rtWeeklyDisc,
      roundTripMonthlyDiscountPercent: rtMonthlyDisc,
    );
  }

  SubscriptionRoute copyWith({
    String? id,
    String? from,
    String? to,
    String? routeName,
    List<SubscriptionStop>? stops,
    List<String>? schedules,
    List<SubscriptionPlan>? plans,
    List<SubscriptionOccurrence>? occurrences,
    int? totalSeats,
    Map<String, int>? remainingSeatsPerSchedule,
    String? statusTag,
    bool? availableForSubscription,
    bool? subscriptionOnly,
    String? parentTripId,
    String? plannedTripId,
    String? tripId,
    String? routeId,
    String? plannedDate,
    String? departureTime,
    double? weeklyDiscountPercent,
    double? monthlyDiscountPercent,
    bool? supportsRoundTrip,
    String? returnRouteId,
    String? returnRouteName,
    double? roundTripWeeklyDiscountPercent,
    double? roundTripMonthlyDiscountPercent,
  }) {
    return SubscriptionRoute(
      id: id ?? this.id,
      from: from ?? this.from,
      to: to ?? this.to,
      routeName: routeName ?? this.routeName,
      stops: stops ?? this.stops,
      schedules: schedules ?? this.schedules,
      plans: plans ?? this.plans,
      occurrences: occurrences ?? this.occurrences,
      totalSeats: totalSeats ?? this.totalSeats,
      remainingSeatsPerSchedule: remainingSeatsPerSchedule ?? this.remainingSeatsPerSchedule,
      statusTag: statusTag ?? this.statusTag,
      availableForSubscription: availableForSubscription ?? this.availableForSubscription,
      subscriptionOnly: subscriptionOnly ?? this.subscriptionOnly,
      parentTripId: parentTripId ?? this.parentTripId,
      plannedTripId: plannedTripId ?? this.plannedTripId,
      tripId: tripId ?? this.tripId,
      routeId: routeId ?? this.routeId,
      plannedDate: plannedDate ?? this.plannedDate,
      departureTime: departureTime ?? this.departureTime,
      weeklyDiscountPercent: weeklyDiscountPercent ?? this.weeklyDiscountPercent,
      monthlyDiscountPercent: monthlyDiscountPercent ?? this.monthlyDiscountPercent,
      supportsRoundTrip: supportsRoundTrip ?? this.supportsRoundTrip,
      returnRouteId: returnRouteId ?? this.returnRouteId,
      returnRouteName: returnRouteName ?? this.returnRouteName,
      roundTripWeeklyDiscountPercent: roundTripWeeklyDiscountPercent ?? this.roundTripWeeklyDiscountPercent,
      roundTripMonthlyDiscountPercent: roundTripMonthlyDiscountPercent ?? this.roundTripMonthlyDiscountPercent,
    );
  }

  double get startingPrice => plans.isEmpty ? 0.0 : plans.map((p) => p.price).reduce((a, b) => a < b ? a : b);

  /// Original Route Making route name when available; falls back only if empty.
  String primaryRouteTitle({String fallback = ''}) {
    final trimmed = routeName?.trim() ?? '';
    if (trimmed.isNotEmpty) return trimmed;
    return fallback;
  }

  String get displayStartTime {
    final raw = (departureTime != null && departureTime!.isNotEmpty)
        ? departureTime!
        : (schedules.isNotEmpty ? schedules.first : '');
    if (raw.isEmpty) return '';
    final t = raw.trim();
    if (t.length >= 5) {
      final parts = t.split(':');
      if (parts.length >= 2) {
        final hh = parts[0].padLeft(2, '0');
        final mm = parts[1].padLeft(2, '0');
        return '$hh:$mm';
      }
    }
    return t;
  }
}

class SubscriptionSelectionState {
  SubscriptionRoute selectedRoute;
  String selectedTime;
  SubscriptionPlan selectedPlan;
  DateTime startDate;
  SubscriptionOccurrence? selectedOccurrence;

  Place? fromPlace;
  Place? toPlace;
  String? startStopId;
  String? endStopId;

  String? stopIdResolutionStatus;
  String? nearestStartStopInfo;
  String? nearestEndStopInfo;

  String? searchMode;
  String? dateFrom;
  String? dateTo;
  String? exactDate;

  SubscriptionSelectionState({
    required this.selectedRoute,
    required this.selectedTime,
    required this.selectedPlan,
    required this.startDate,
    this.selectedOccurrence,
    this.fromPlace,
    this.toPlace,
    this.startStopId,
    this.endStopId,
    this.stopIdResolutionStatus,
    this.nearestStartStopInfo,
    this.nearestEndStopInfo,
    this.searchMode,
    this.dateFrom,
    this.dateTo,
    this.exactDate,
  });
}

class SubscriptionQuote {
  final double price;
  final double subtotal;
  final double tax;
  final double fees;
  final String? endDate;
  final String? planId;
  final bool success;

  final double? singleRideFare;
  final int? ridesLimit;
  final double? subtotalPrice;
  final double? discountPercent;
  final double? discountAmount;
  final double? totalPrice;

  SubscriptionQuote({
    required this.price,
    required this.subtotal,
    required this.tax,
    required this.fees,
    this.endDate,
    this.planId,
    this.success = false,
    this.singleRideFare,
    this.ridesLimit,
    this.subtotalPrice,
    this.discountPercent,
    this.discountAmount,
    this.totalPrice,
  });

  factory SubscriptionQuote.fromJson(Map<String, dynamic> json, {String? planId, bool? success}) {
    Map<String, dynamic>? pricing;
    if (json['pricing'] is Map<String, dynamic>) {
      pricing = json['pricing'] as Map<String, dynamic>;
    } else if (json['data'] is Map && json['data']['pricing'] is Map<String, dynamic>) {
      pricing = json['data']['pricing'] as Map<String, dynamic>;
    }

    final srf = pricing != null ? double.tryParse(pricing['single_ride_fare']?.toString() ?? '') : null;
    final rl = pricing != null ? int.tryParse(pricing['rides_limit']?.toString() ?? '') : null;
    final subP = pricing != null ? double.tryParse(pricing['subtotal_price']?.toString() ?? '') : null;
    final discP = pricing != null ? double.tryParse(pricing['discount_percent']?.toString() ?? '') : null;
    final discA = pricing != null ? double.tryParse(pricing['discount_amount']?.toString() ?? '') : null;
    final totP = pricing != null ? double.tryParse(pricing['total_price']?.toString() ?? '') : null;

    double parsedPrice = 0.0;
    if (totP != null) {
      parsedPrice = totP;
    } else if (json['total_price'] != null) {
      parsedPrice = double.tryParse(json['total_price'].toString()) ?? 0.0;
    } else if (json['price'] != null) {
      parsedPrice = double.tryParse(json['price'].toString()) ?? 0.0;
    } else if (json['data'] is Map && json['data']['total_price'] != null) {
      parsedPrice = double.tryParse(json['data']['total_price'].toString()) ?? 0.0;
    } else if (json['data'] is Map && json['data']['price'] != null) {
      parsedPrice = double.tryParse(json['data']['price'].toString()) ?? 0.0;
    }

    final subtotalVal = subP ?? double.tryParse(json['subtotal']?.toString() ?? '0') ?? 0.0;

    return SubscriptionQuote(
      price: parsedPrice,
      subtotal: subtotalVal,
      tax: double.tryParse(json['tax']?.toString() ?? '0') ?? 0.0,
      fees: double.tryParse(json['fees']?.toString() ?? '0') ?? 0.0,
      endDate: json['end_date']?.toString(),
      planId: planId ?? json['plan_id']?.toString() ?? (json['data'] is Map ? json['data']['plan_id']?.toString() : null),
      success: success ?? json['success'] as bool? ?? (json['data'] is Map ? json['data']['success'] as bool? : null) ?? true,
      singleRideFare: srf,
      ridesLimit: rl,
      subtotalPrice: subP,
      discountPercent: discP,
      discountAmount: discA,
      totalPrice: totP ?? parsedPrice,
    );
  }
}

class SubscriptionPass {
  final bool isRoundTrip;
  final int? outboundRidesRemaining;
  final int? returnRidesRemaining;
  final int? outboundRidesLimit;
  final int? outboundRidesUsed;
  final int? outboundRidesConsumed;
  final int? outboundRidesReserved;
  final int? outboundUnconsumedRemaining;
  final int? outboundAvailableForBooking;
  final int? returnRidesLimit;
  final int? returnRidesUsed;
  final int? returnRidesConsumed;
  final int? returnRidesReserved;
  final int? returnUnconsumedRemaining;
  final int? returnAvailableForBooking;
  final bool hasAuthoritativeConsumptionBreakdown;
  final int? ridesConsumed;
  final int? ridesReserved;
  /// Trips the company cancelled during this pass (journey PDF: used / left / cancelled).
  final int companyCancelledTrips;
  // card brand + last 4 digits when the pass was paid by card (PayTabs)
  final String? cardScheme;
  final String? cardLast4;
  final int? unconsumedRidesRemaining;
  final int? availableRidesForBooking;
  final String? returnPickupName;
  final String? returnDropoffName;
  final String? returnRouteId;
  final String? returnRouteName;
  final String id;
  final String passCode;
  final String status;
  final String? computedStatus;
  final bool? isExpired;
  final String planName;
  final String? planNameAr;
  final String? planNameEn;
  final String routeName;
  final String fromStop;
  final String toStop;
  final String selectedTime;
  final String? tripFirstStopTime;
  final String? tripLastStopTime;
  final String startDate;
  final String? expiryDate;
  final int? remainingRides;

  /// Rides still to be taken: total minus completed. A booked (confirmed) ride that
  /// hasn't happened yet still counts as left, so a new 10-ride pass shows 10/10.
  int? get ridesLeftToTake {
    if (unconsumedRidesRemaining != null) return unconsumedRidesRemaining;
    if (ridesLimit != null && ridesConsumed != null) {
      return (ridesLimit! - ridesConsumed!).clamp(0, ridesLimit!);
    }
    if (remainingRides != null && ridesReserved != null) {
      final left = remainingRides! + ridesReserved!;
      return ridesLimit != null ? left.clamp(0, ridesLimit!) : left;
    }
    return remainingRides;
  }

  /// Upcoming rides already booked on this pass.
  int get confirmedRides => ridesReserved ?? 0;
  final int? ridesUsed;
  final int? remainingDays;

  final String? routeId;
  final String? tripId;
  final String? plannedTripId;
  final String? planId;
  final String? fromStopId;
  final String? toStopId;

  final int? ridesLimit;
  final double? subtotalPrice;
  final double? discountAmount;
  final double? totalPrice;
  final double? singleRideFare;
  final double? discountPercent;
  final String? paymentStatus;
  final String? periodType;
  final int? durationDays;
  final int? usagesCount;
  final String? paymentMethod;
  final Map<String, dynamic>? nextTrip;
  final List<dynamic>? upcomingTrips;

  SubscriptionPass({
    this.isRoundTrip = false,
    this.outboundRidesRemaining,
    this.returnRidesRemaining,
    this.outboundRidesLimit,
    this.outboundRidesUsed,
    this.outboundRidesConsumed,
    this.outboundRidesReserved,
    this.outboundUnconsumedRemaining,
    this.outboundAvailableForBooking,
    this.returnRidesLimit,
    this.returnRidesUsed,
    this.returnRidesConsumed,
    this.returnRidesReserved,
    this.returnUnconsumedRemaining,
    this.returnAvailableForBooking,
    this.hasAuthoritativeConsumptionBreakdown = false,
    this.ridesConsumed,
    this.ridesReserved,
    this.companyCancelledTrips = 0,
    this.cardScheme,
    this.cardLast4,
    this.unconsumedRidesRemaining,
    this.availableRidesForBooking,
    this.returnPickupName,
    this.returnDropoffName,
    this.returnRouteId,
    this.returnRouteName,
    required this.id,
    required this.passCode,
    required this.status,
    this.computedStatus,
    this.isExpired,
    required this.planName,
    this.planNameAr,
    this.planNameEn,
    required this.routeName,
    required this.fromStop,
    required this.toStop,
    required this.selectedTime,
    this.tripFirstStopTime,
    this.tripLastStopTime,
    required this.startDate,
    this.expiryDate,
    this.remainingRides,
    this.ridesUsed,
    this.remainingDays,
    this.routeId,
    this.tripId,
    this.plannedTripId,
    this.planId,
    this.fromStopId,
    this.toStopId,
    this.ridesLimit,
    this.subtotalPrice,
    this.discountAmount,
    this.totalPrice,
    this.singleRideFare,
    this.discountPercent,
    this.paymentStatus,
    this.periodType,
    this.durationDays,
    this.usagesCount,
    this.paymentMethod,
    this.nextTrip,
    this.upcomingTrips,
  });

  /// Effective rides available for creating NEW bookings (never overstates reserved rides).
  int get effectiveAvailableForBooking =>
      availableRidesForBooking ?? remainingRides ?? 0;

  int get effectiveOutboundAvailableForBooking =>
      outboundAvailableForBooking ?? outboundRidesRemaining ?? 0;

  int get effectiveReturnAvailableForBooking =>
      returnAvailableForBooking ?? returnRidesRemaining ?? 0;

  bool get isWeekly => (periodType ?? '').toLowerCase() == 'weekly';
  bool get isMonthly => (periodType ?? '').toLowerCase() == 'monthly';

  /// Active cash pass: usable now, the cash is collected later (on board or by customer service).
  bool get isActiveCashDue =>
      status.toLowerCase() == 'active' &&
      (paymentStatus ?? '').toLowerCase() == 'pending' &&
      (paymentMethod ?? '').toLowerCase() == 'cash';

  bool get isPaidAndActive =>
      status.toLowerCase() == 'active' &&
      ((paymentStatus ?? '').toLowerCase() == 'paid' || isActiveCashDue);

  bool get isPendingPayment {
    if (isActiveCashDue) return false;
    final s = status.toLowerCase();
    final ps = (paymentStatus ?? '').toLowerCase();
    return ps == 'pending' || ps == 'unpaid' || s == 'pending' || s == 'unpaid';
  }

  /// Original Route Making route name when available; falls back only if empty.
  String primaryRouteTitle({String fallback = ''}) {
    final trimmed = routeName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return fallback;
  }

  /// "Visa •••• 1111" for card-paid passes, "محفظة BeepGo" for older wallet-paid ones.
  String paymentMethodLabel(bool isAr) {
    if (paymentMethod == 'card') {
      final brand = (cardScheme != null && cardScheme!.trim().isNotEmpty) ? cardScheme!.trim() : (isAr ? 'بطاقة' : 'Card');
      return cardLast4 != null && cardLast4!.isNotEmpty ? '$brand •••• $cardLast4' : brand;
    }
    if ((paymentMethod ?? '').toLowerCase() == 'cash') return isAr ? 'كاش' : 'Cash';
    return isAr ? 'محفظة BeepGo' : 'BeepGo Wallet';
  }

  String subscriptionTypeLabel(bool isAr) {
    if (isWeekly) return isAr ? 'أسبوعي' : 'Weekly';
    if (isMonthly) return isAr ? 'شهري' : 'Monthly';
    final rl = ridesLimit ?? 0;
    if (rl == 10) return isAr ? 'أسبوعي' : 'Weekly';
    if (rl >= 40) return isAr ? 'شهري' : 'Monthly';
    return isAr ? (planNameAr ?? planName) : (planNameEn ?? planName);
  }

  String getLocalizedPlanName(String locale) {
    final isAr = locale == 'ar';
    if (isWeekly) return isAr ? 'اشتراك أسبوعي' : 'Weekly Subscription';
    if (isMonthly) return isAr ? 'اشتراك شهري' : 'Monthly Subscription';
    if (isAr && planNameAr != null && planNameAr!.trim().isNotEmpty) {
      return planNameAr!;
    }
    if (!isAr && planNameEn != null && planNameEn!.trim().isNotEmpty) {
      return planNameEn!;
    }
    return planName;
  }

  SubscriptionPass copyWith({
    String? id,
    String? passCode,
    String? status,
    String? computedStatus,
    bool? isExpired,
    String? planName,
    String? planNameAr,
    String? planNameEn,
    String? routeName,
    String? returnRouteId,
    String? returnRouteName,
    String? fromStop,
    String? toStop,
    String? selectedTime,
    String? tripFirstStopTime,
    String? tripLastStopTime,
    String? startDate,
    String? expiryDate,
    int? remainingRides,
    int? ridesUsed,
    int? remainingDays,
    String? routeId,
    String? tripId,
    String? plannedTripId,
    String? planId,
    String? fromStopId,
    String? toStopId,
    int? ridesLimit,
    double? subtotalPrice,
    double? discountAmount,
    double? totalPrice,
    double? singleRideFare,
    double? discountPercent,
    String? paymentStatus,
    String? periodType,
    int? durationDays,
    int? usagesCount,
    String? paymentMethod,
  }) {
    return SubscriptionPass(
      id: id ?? this.id,
      isRoundTrip: isRoundTrip,
      outboundRidesRemaining: outboundRidesRemaining,
      returnRidesRemaining: returnRidesRemaining,
      outboundRidesLimit: outboundRidesLimit,
      outboundRidesUsed: outboundRidesUsed,
      outboundRidesConsumed: outboundRidesConsumed,
      outboundRidesReserved: outboundRidesReserved,
      outboundUnconsumedRemaining: outboundUnconsumedRemaining,
      outboundAvailableForBooking: outboundAvailableForBooking,
      returnRidesLimit: returnRidesLimit,
      returnRidesUsed: returnRidesUsed,
      returnRidesConsumed: returnRidesConsumed,
      returnRidesReserved: returnRidesReserved,
      returnUnconsumedRemaining: returnUnconsumedRemaining,
      returnAvailableForBooking: returnAvailableForBooking,
      hasAuthoritativeConsumptionBreakdown:
          hasAuthoritativeConsumptionBreakdown,
      ridesConsumed: ridesConsumed,
      ridesReserved: ridesReserved,
      companyCancelledTrips: companyCancelledTrips,
      cardScheme: cardScheme,
      cardLast4: cardLast4,
      unconsumedRidesRemaining: unconsumedRidesRemaining,
      availableRidesForBooking:
          remainingRides ?? availableRidesForBooking,
      returnPickupName: returnPickupName,
      returnDropoffName: returnDropoffName,
      returnRouteId: returnRouteId ?? this.returnRouteId,
      returnRouteName: returnRouteName ?? this.returnRouteName,
      passCode: passCode ?? this.passCode,
      status: status ?? this.status,
      computedStatus: computedStatus ?? this.computedStatus,
      isExpired: isExpired ?? this.isExpired,
      planName: planName ?? this.planName,
      planNameAr: planNameAr ?? this.planNameAr,
      planNameEn: planNameEn ?? this.planNameEn,
      routeName: routeName ?? this.routeName,
      fromStop: fromStop ?? this.fromStop,
      toStop: toStop ?? this.toStop,
      selectedTime: selectedTime ?? this.selectedTime,
      tripFirstStopTime: tripFirstStopTime ?? this.tripFirstStopTime,
      tripLastStopTime: tripLastStopTime ?? this.tripLastStopTime,
      startDate: startDate ?? this.startDate,
      expiryDate: expiryDate ?? this.expiryDate,
      remainingRides: remainingRides ?? this.remainingRides,
      ridesUsed: ridesUsed ?? this.ridesUsed,
      remainingDays: remainingDays ?? this.remainingDays,
      routeId: routeId ?? this.routeId,
      tripId: tripId ?? this.tripId,
      plannedTripId: plannedTripId ?? this.plannedTripId,
      planId: planId ?? this.planId,
      fromStopId: fromStopId ?? this.fromStopId,
      toStopId: toStopId ?? this.toStopId,
      ridesLimit: ridesLimit ?? this.ridesLimit,
      subtotalPrice: subtotalPrice ?? this.subtotalPrice,
      discountAmount: discountAmount ?? this.discountAmount,
      totalPrice: totalPrice ?? this.totalPrice,
      singleRideFare: singleRideFare ?? this.singleRideFare,
      discountPercent: discountPercent ?? this.discountPercent,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      periodType: periodType ?? this.periodType,
      durationDays: durationDays ?? this.durationDays,
      usagesCount: usagesCount ?? this.usagesCount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      nextTrip: nextTrip,
      upcomingTrips: upcomingTrips,
    );
  }

  static String? extractRoutePassIdFromPurchaseResponse(dynamic body) {
    if (body == null || body is! Map) return null;

    if (body['id'] != null) return body['id'].toString();
    if (body['pass_id'] != null) return body['pass_id'].toString();
    if (body['route_subscription_pass_id'] != null) return body['route_subscription_pass_id'].toString();

    if (body['data'] is Map) {
      final data = body['data'] as Map;
      if (data['id'] != null) return data['id'].toString();
      if (data['pass_id'] != null) return data['pass_id'].toString();
      if (data['route_subscription_pass_id'] != null) return data['route_subscription_pass_id'].toString();
      if (data['pass'] is Map) {
        final pass = data['pass'] as Map;
        if (pass['id'] != null) return pass['id'].toString();
      }
    }

    if (body['pass'] is Map) {
      final pass = body['pass'] as Map;
      if (pass['id'] != null) return pass['id'].toString();
    }

    return null;
  }

  factory SubscriptionPass.fromJson(Map<String, dynamic> json) {
    final String parsedId = extractRoutePassIdFromPurchaseResponse(json) ?? '';

    // Status
    final rawStatus = json['status']?.toString() ?? 'active';
    final computed = json['computed_status']?.toString() ?? rawStatus;
    final bool expired = json['is_expired'] != null 
        ? (json['is_expired'] == true || json['is_expired'] == 1 || json['is_expired'] == '1')
        : (computed.toLowerCase() == 'expired' || rawStatus.toLowerCase() == 'expired');

    // Plan & Rides
    final planMap = json['plan'] is Map ? json['plan'] as Map : null;
    final int? ridesLim = json['rides_limit'] != null 
        ? int.tryParse(json['rides_limit'].toString()) 
        : (planMap?['rides_limit'] != null ? int.tryParse(planMap!['rides_limit'].toString()) : null);
    final durationDays = planMap?['duration_days'] != null 
        ? int.tryParse(planMap!['duration_days'].toString()) 
        : (json['duration_days'] != null ? int.tryParse(json['duration_days'].toString()) : null);

    final rawPeriodType = planMap?['period_type']?.toString() ?? json['period_type']?.toString();
    final rawPlanName = planMap?['name_ar']?.toString() ??
        planMap?['name_en']?.toString() ??
        planMap?['name']?.toString() ??
        json['plan_name']?.toString() ??
        '';
    final periodType = SubscriptionPlan.normalizePeriodType(
      rawPeriodType: rawPeriodType,
      rawName: rawPlanName,
      rawRides: ridesLim,
      rawDays: durationDays,
    );

    final isWeekly = periodType == 'weekly';
    final isMonthly = periodType == 'monthly';

    final planNameAr = isWeekly
        ? 'اشتراك أسبوعي'
        : (isMonthly ? 'اشتراك شهري' : (planMap?['name_ar']?.toString() ?? rawPlanName));
    final planNameEn = isWeekly
        ? 'Weekly Subscription'
        : (isMonthly ? 'Monthly Subscription' : (planMap?['name_en']?.toString() ?? rawPlanName));
    final planName = planNameAr.isNotEmpty ? planNameAr : (planNameEn.isNotEmpty ? planNameEn : rawPlanName);

    // Route
    final routeMap = json['route'] is Map ? json['route'] as Map : null;
    final routeName = routeMap?['name']?.toString() ?? json['route_name']?.toString() ?? '';

    // Stops (Backend uses pickup_stop and dropoff_stop)
    final pickupMap = json['pickup_stop'] is Map 
        ? json['pickup_stop'] as Map 
        : (json['from_stop'] is Map ? json['from_stop'] as Map : null);
    final dropoffMap = json['dropoff_stop'] is Map 
        ? json['dropoff_stop'] as Map 
        : (json['to_stop'] is Map ? json['to_stop'] as Map : null);

    final fromStopName = pickupMap?['name']?.toString() ?? json['from_stop_name']?.toString() ?? json['pickup_stop_name']?.toString() ?? '';
    final toStopName = dropoffMap?['name']?.toString() ?? json['to_stop_name']?.toString() ?? json['dropoff_stop_name']?.toString() ?? '';

    final fromStopId = pickupMap?['id']?.toString() ?? json['pickup_stop_id']?.toString() ?? json['from_stop_id']?.toString() ?? json['from_stop']?.toString();
    final toStopId = dropoffMap?['id']?.toString() ?? json['dropoff_stop_id']?.toString() ?? json['to_stop_id']?.toString() ?? json['to_stop']?.toString();

    // Trip timings
    final tripMap = json['trip'] is Map ? json['trip'] as Map : null;
    final tripFirstTime = tripMap?['first_stop_time']?.toString() ?? json['first_stop_time']?.toString();
    final tripLastTime = tripMap?['last_stop_time']?.toString() ?? json['last_stop_time']?.toString();
    final selTime = json['selected_time']?.toString() ?? tripFirstTime ?? '';

    // Dates (Backend uses starts_at and ends_at)
    final startAt = json['starts_at']?.toString() ?? json['start_date']?.toString() ?? '';
    final endsAt = json['ends_at']?.toString() ?? json['expiry_date']?.toString() ?? json['end_date']?.toString();

    final int? ridesUsed = json['rides_used'] != null ? int.tryParse(json['rides_used'].toString()) : 0;
    int? ridesRem = json['rides_remaining'] != null 
        ? int.tryParse(json['rides_remaining'].toString()) 
        : (json['remaining_rides'] != null ? int.tryParse(json['remaining_rides'].toString()) : null);
    if (ridesRem == null && ridesLim != null) {
      ridesRem = ridesLim - (ridesUsed ?? 0);
    }

    // Days remaining
    int? remDays = json['remaining_days'] != null ? int.tryParse(json['remaining_days'].toString()) : null;
    if (remDays == null && endsAt != null && endsAt.isNotEmpty) {
      try {
        final exp = DateTime.parse(endsAt);
        final now = DateTime.now();
        final diff = exp.difference(DateTime(now.year, now.month, now.day)).inDays;
        remDays = diff >= 0 ? diff : 0;
      } catch (_) {}
    }

    // Pricing
    double? subtotalPrice;
    if (json['subtotal_price'] != null) {
      subtotalPrice = double.tryParse(json['subtotal_price'].toString());
    } else if (json['pricing'] is Map && json['pricing']['subtotal_price'] != null) {
      subtotalPrice = double.tryParse(json['pricing']['subtotal_price'].toString());
    } else if (json['quote'] is Map && json['quote']['pricing'] is Map && json['quote']['pricing']['subtotal_price'] != null) {
      subtotalPrice = double.tryParse(json['quote']['pricing']['subtotal_price'].toString());
    }

    double? discountAmount;
    if (json['discount_amount'] != null) {
      discountAmount = double.tryParse(json['discount_amount'].toString());
    } else if (json['pricing'] is Map && json['pricing']['discount_amount'] != null) {
      discountAmount = double.tryParse(json['pricing']['discount_amount'].toString());
    } else if (json['quote'] is Map && json['quote']['pricing'] is Map && json['quote']['pricing']['discount_amount'] != null) {
      discountAmount = double.tryParse(json['quote']['pricing']['discount_amount'].toString());
    }

    double? totalPrice;
    if (json['total_price'] != null) {
      totalPrice = double.tryParse(json['total_price'].toString());
    } else if (json['price'] != null) {
      totalPrice = double.tryParse(json['price'].toString());
    } else if (json['paid_amount'] != null) {
      totalPrice = double.tryParse(json['paid_amount'].toString());
    } else if (json['amount'] != null) {
      totalPrice = double.tryParse(json['amount'].toString());
    } else if (json['pricing'] is Map && json['pricing']['total_price'] != null) {
      totalPrice = double.tryParse(json['pricing']['total_price'].toString());
    } else if (json['quote'] is Map) {
      final q = json['quote'] as Map;
      if (q['pricing'] is Map && q['pricing']['total_price'] != null) {
        totalPrice = double.tryParse(q['pricing']['total_price'].toString());
      }
    } else if (planMap != null && planMap['price'] != null) {
      totalPrice = double.tryParse(planMap['price'].toString());
    }

    final double? singleFare = json['single_ride_fare_snapshot'] != null
        ? double.tryParse(json['single_ride_fare_snapshot'].toString())
        : (json['single_ride_fare'] != null ? double.tryParse(json['single_ride_fare'].toString()) : null);

    final double? discountPct = json['discount_percent_snapshot'] != null
        ? double.tryParse(json['discount_percent_snapshot'].toString())
        : (json['discount_percent'] != null 
            ? double.tryParse(json['discount_percent'].toString())
            : (planMap?['discount_percent'] != null ? double.tryParse(planMap!['discount_percent'].toString()) : null));

    final payStatus = json['payment_status']?.toString() ?? rawStatus;
    final usagesCount = json['usages_count'] != null ? int.tryParse(json['usages_count'].toString()) : null;
    final paymentMethod = json['payment_method']?.toString() ?? json['paymentMethod']?.toString();
    final nextTrip = json['next_trip'] is Map ? Map<String, dynamic>.from(json['next_trip']) : null;
    final upcomingTrips = json['upcoming_trips'] is List ? List<dynamic>.from(json['upcoming_trips']) : null;

    int? parseOptInt(dynamic v) => v == null ? null : int.tryParse(v.toString());
    final allowances = json['allowances'] is Map
        ? Map<String, dynamic>.from(json['allowances'] as Map)
        : null;

    final outLimit = parseOptInt(
      json['outbound_rides_limit'] ?? allowances?['outbound_rides_limit'],
    );
    final outUsed = parseOptInt(
      json['outbound_rides_used'] ?? allowances?['outbound_rides_used'],
    );
    final outRem = parseOptInt(
      json['outbound_rides_remaining'] ?? allowances?['outbound_rides_remaining'],
    );
    final outConsumed = parseOptInt(
      json['outbound_rides_consumed'] ??
          json['outbound_completed_rides'] ??
          allowances?['outbound_rides_consumed'] ??
          allowances?['outbound_completed_rides'],
    );
    final outReserved = parseOptInt(
      json['outbound_rides_reserved'] ??
          json['outbound_reserved_rides'] ??
          allowances?['outbound_rides_reserved'] ??
          allowances?['outbound_reserved_rides'],
    );
    final outUnconsumed = parseOptInt(
          json['outbound_unconsumed_remaining'] ??
              allowances?['outbound_unconsumed_remaining'],
        ) ??
        ((outLimit != null && outConsumed != null)
            ? (outLimit - outConsumed).clamp(0, outLimit)
            : null);
    final outAvailForBooking = parseOptInt(
          json['outbound_available_for_booking'] ??
              allowances?['outbound_available_for_booking'],
        ) ??
        ((outLimit != null && outConsumed != null && outReserved != null)
            ? (outLimit - outConsumed - outReserved).clamp(0, outLimit)
            : outRem);

    final retLimit = parseOptInt(
      json['return_rides_limit'] ?? allowances?['return_rides_limit'],
    );
    final retUsed = parseOptInt(
      json['return_rides_used'] ?? allowances?['return_rides_used'],
    );
    final retRem = parseOptInt(
      json['return_rides_remaining'] ?? allowances?['return_rides_remaining'],
    );
    final retConsumed = parseOptInt(
      json['return_rides_consumed'] ??
          json['return_completed_rides'] ??
          allowances?['return_rides_consumed'] ??
          allowances?['return_completed_rides'],
    );
    final retReserved = parseOptInt(
      json['return_rides_reserved'] ??
          json['return_reserved_rides'] ??
          allowances?['return_rides_reserved'] ??
          allowances?['return_reserved_rides'],
    );
    final retUnconsumed = parseOptInt(
          json['return_unconsumed_remaining'] ??
              allowances?['return_unconsumed_remaining'],
        ) ??
        ((retLimit != null && retConsumed != null)
            ? (retLimit - retConsumed).clamp(0, retLimit)
            : null);
    final retAvailForBooking = parseOptInt(
          json['return_available_for_booking'] ??
              allowances?['return_available_for_booking'],
        ) ??
        ((retLimit != null && retConsumed != null && retReserved != null)
            ? (retLimit - retConsumed - retReserved).clamp(0, retLimit)
            : retRem);

    final explicitConsumed = parseOptInt(
          json['rides_consumed'] ??
              json['completed_rides'] ??
              json['consumed_rides'] ??
              allowances?['rides_consumed'] ??
              allowances?['completed_rides'],
        ) ??
        ((outConsumed != null && retConsumed != null)
            ? outConsumed + retConsumed
            : null);
    final explicitReserved = parseOptInt(
          json['rides_reserved'] ??
              json['reserved_rides'] ??
              allowances?['rides_reserved'] ??
              allowances?['reserved_rides'],
        ) ??
        ((outReserved != null && retReserved != null)
            ? outReserved + retReserved
            : null);
    final explicitUnconsumed = parseOptInt(
      json['unconsumed_rides_remaining'] ??
          json['unconsumed_balance'] ??
          allowances?['unconsumed_rides_remaining'],
    );
    final explicitAvailForBooking = parseOptInt(
      json['available_rides_for_booking'] ??
          json['available_for_booking'] ??
          allowances?['available_rides_for_booking'],
    );

    final hasAuthoritativeBreakdown = explicitConsumed != null ||
        explicitReserved != null ||
        explicitUnconsumed != null ||
        outConsumed != null ||
        retConsumed != null;

    final computedUnconsumed = explicitUnconsumed ??
        ((ridesLim != null && explicitConsumed != null)
            ? (ridesLim - explicitConsumed).clamp(0, ridesLim)
            : null);
    final computedAvailForBooking = explicitAvailForBooking ??
        ((ridesLim != null &&
                explicitConsumed != null &&
                explicitReserved != null)
            ? (ridesLim - explicitConsumed - explicitReserved).clamp(0, ridesLim)
            : ridesRem);

    final returnRouteMap = json['return_route'] is Map
        ? Map<String, dynamic>.from(json['return_route'] as Map)
        : null;

    return SubscriptionPass(
      id: parsedId,
      isRoundTrip: json['pass_type'] == 'round_trip',
      outboundRidesRemaining: outRem,
      returnRidesRemaining: retRem,
      outboundRidesLimit: outLimit,
      outboundRidesUsed: outUsed,
      outboundRidesConsumed: outConsumed,
      outboundRidesReserved: outReserved,
      outboundUnconsumedRemaining: outUnconsumed,
      outboundAvailableForBooking: outAvailForBooking,
      returnRidesLimit: retLimit,
      returnRidesUsed: retUsed,
      returnRidesConsumed: retConsumed,
      returnRidesReserved: retReserved,
      returnUnconsumedRemaining: retUnconsumed,
      returnAvailableForBooking: retAvailForBooking,
      hasAuthoritativeConsumptionBreakdown: hasAuthoritativeBreakdown,
      ridesConsumed: explicitConsumed,
      ridesReserved: explicitReserved,
      companyCancelledTrips: int.tryParse('${json['company_cancelled_trips'] ?? 0}') ?? 0,
      cardScheme: (json['payment_card'] is Map) ? (json['payment_card'] as Map)['scheme']?.toString() : null,
      cardLast4: (json['payment_card'] is Map) ? (json['payment_card'] as Map)['last4']?.toString() : null,
      unconsumedRidesRemaining: computedUnconsumed,
      availableRidesForBooking: computedAvailForBooking,
      returnPickupName: (json['return_pickup_stop'] as Map?)?['name']?.toString(),
      returnDropoffName: (json['return_dropoff_stop'] as Map?)?['name']?.toString(),
      returnRouteId: json['return_route_id']?.toString() ?? returnRouteMap?['id']?.toString(),
      returnRouteName: returnRouteMap?['name']?.toString(),
      passCode: json['pass_code']?.toString() ?? (parsedId.isNotEmpty ? parsedId : '—'),
      status: rawStatus,
      computedStatus: computed,
      isExpired: expired,
      planName: planName,
      planNameAr: planNameAr,
      planNameEn: planNameEn,
      routeName: routeName,
      fromStop: fromStopName,
      toStop: toStopName,
      selectedTime: selTime,
      tripFirstStopTime: tripFirstTime,
      tripLastStopTime: tripLastTime,
      startDate: startAt,
      expiryDate: endsAt,
      remainingRides: ridesRem,
      ridesUsed: ridesUsed,
      remainingDays: remDays,
      routeId: json['route_id']?.toString() ?? routeMap?['id']?.toString() ?? json['route']?.toString(),
      tripId: json['trip_id']?.toString() ?? tripMap?['id']?.toString(),
      plannedTripId: json['planned_trip_id']?.toString(),
      planId: json['plan_id']?.toString() ?? planMap?['id']?.toString() ?? json['plan']?.toString(),
      fromStopId: fromStopId,
      toStopId: toStopId,
      ridesLimit: ridesLim,
      subtotalPrice: subtotalPrice,
      discountAmount: discountAmount,
      totalPrice: totalPrice,
      singleRideFare: singleFare,
      discountPercent: discountPct,
      paymentStatus: payStatus,
      periodType: periodType,
      durationDays: durationDays,
      usagesCount: usagesCount,
      paymentMethod: paymentMethod,
      nextTrip: nextTrip,
      upcomingTrips: upcomingTrips,
    );
  }
}
