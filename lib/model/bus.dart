import 'dart:convert';
import 'package:beepgo_customer/connection/response/trip_search_response.dart';

import 'bus_configuration.dart';


class Bus{
    int id;
    String license;
    int capacity;
    String seatConfig;
    int driverId;
    double priceFactor;
    String? vehicleType;

    BusConfiguration? busConfiguration;

    Bus(
        {required this.id,
            required this.license,
            required this.capacity,
            required this.seatConfig,
            required this.driverId,
            required this.priceFactor,
            this.vehicleType}
        )
    {
        try {
            //convert from json string seatConfig to Map<String, dynamic>
            Map<String, dynamic> jsonMap = JsonDecoder().convert(seatConfig);
            //json['rows'], json['columns'], json['seat_grid'], json['booked_seats'] from seatConfig string

            busConfiguration = BusConfiguration.fromJson(jsonMap);
        } catch (_) {
            busConfiguration = BusConfiguration(rows: 0, columns: 0, seatGrid: [], bookedSeats: []);
        }
    }

    Map<String, dynamic> toJson() {
        return {
            'id': id,
            'license': license,
            'capacity': capacity,
            'seat_config': seatConfig,
            'driver_id': driverId,
            'price_factor': priceFactor,
            'vehicle_type': vehicleType,
        };
    }

    static Bus fromJson(json) {
        if (json is! Map) {
          return Bus(id: 0, license: '', capacity: 0, seatConfig: '{"rows": 0, "columns": 0, "seat_grid": [], "booked_seats": []}', driverId: 0, priceFactor: 0.0);
        }
        String? vType;
        final rawVType = json['vehicle_type'] ?? json['vehicleType'];
        if (rawVType is Map) {
          vType = rawVType['name']?.toString() ?? rawVType['type']?.toString();
        } else if (rawVType != null) {
          vType = rawVType.toString();
        }
        return Bus(
            id: parseInt(json['id']) ?? 0,
            license: json['license']?.toString() ?? '',
            capacity: parseInt(json['capacity'] ?? json['seats_count'] ?? json['seatsCount']) ?? 0,
            seatConfig: json['seat_config']?.toString() ?? json['seatConfig']?.toString() ?? '{"rows": 0, "columns": 0, "seat_grid": [], "booked_seats": []}',
            driverId: parseInt(json['driver_id'] ?? json['driverId']) ?? 0,
            priceFactor: parseDouble(json['price_factor'] ?? json['priceFactor']) ?? 0.0,
            vehicleType: vType,
        );
    }

}
