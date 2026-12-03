import 'private_car_type.dart';
import 'private_car.dart';

class PrivateCarRequest {
  final int id;
  final int userId;
  final String requestType; // 'private_car' or 'contract'
  final int? privateCarTypeId;
  final int? privateCarId;
  final String status; // 'pending', 'awaiting_payment', 'confirmed', 'rejected', 'cancelled', 'completed'
  final double? adminPrice;
  final String? adminNotes;
  final String? offerSentAt;
  final String paymentStatus; // 'unpaid', 'paid'
  final String? paidAt;
  final String? paymentReference;

  // Private Car Trip Request fields
  final String? pickupAddress;
  final double? pickupLat;
  final double? pickupLng;
  final String? dropoffAddress;
  final double? dropoffLat;
  final double? dropoffLng;
  final String? tripDate;
  final String? returnDate;
  final String? tripType; // 'one_way', 'round_trip'
  final String? departureTime;
  final String? returnTime;
  final String? customerNotes;

  // Contract Request fields
  final String? contractDuration;
  final String? companyName;
  final String? contactPersonName;
  final String? contactPhone;
  final int? carsCount;
  final String? serviceArea;
  final String? contractStartDate;
  final String? contractNotes;

  final String createdAt;
  final String updatedAt;

  // Relations
  final PrivateCarType? carType;
  final PrivateCar? car;

  PrivateCarRequest({
    required this.id,
    required this.userId,
    required this.requestType,
    this.privateCarTypeId,
    this.privateCarId,
    required this.status,
    this.adminPrice,
    this.adminNotes,
    this.offerSentAt,
    required this.paymentStatus,
    this.paidAt,
    this.paymentReference,
    this.pickupAddress,
    this.pickupLat,
    this.pickupLng,
    this.dropoffAddress,
    this.dropoffLat,
    this.dropoffLng,
    this.tripDate,
    this.returnDate,
    this.tripType,
    this.departureTime,
    this.returnTime,
    this.customerNotes,
    this.contractDuration,
    this.companyName,
    this.contactPersonName,
    this.contactPhone,
    this.carsCount,
    this.serviceArea,
    this.contractStartDate,
    this.contractNotes,
    required this.createdAt,
    required this.updatedAt,
    this.carType,
    this.car,
  });

  static PrivateCarRequest fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic val, int fallback) {
      if (val == null) return fallback;
      if (val is int) return val;
      if (val is double) return val.toInt();
      if (val is String) return int.tryParse(val) ?? fallback;
      return fallback;
    }

    double? parseDouble(dynamic val) {
      if (val == null) return null;
      if (val is double) return val;
      if (val is int) return val.toDouble();
      if (val is String) return double.tryParse(val);
      return null;
    }

    String? parseString(dynamic val) {
      if (val == null) return null;
      return val.toString();
    }

    return PrivateCarRequest(
      id: parseInt(json['id'], 0),
      userId: parseInt(json['user_id'], 0),
      requestType: parseString(json['request_type'] ?? json['type']) ?? 'private_car',
      privateCarTypeId: json['private_car_type_id'] != null ? parseInt(json['private_car_type_id'], 0) : null,
      privateCarId: json['private_car_id'] != null ? parseInt(json['private_car_id'], 0) : null,
      status: parseString(json['status']) ?? 'pending',
      adminPrice: parseDouble(json['admin_price'] ?? json['offer_price'] ?? json['price'] ?? json['total_price']),
      adminNotes: parseString(json['admin_notes']),
      offerSentAt: parseString(json['offer_sent_at']),
      paymentStatus: parseString(json['payment_status']) ?? 'unpaid',
      paidAt: parseString(json['paid_at']),
      paymentReference: parseString(json['payment_reference']),
      pickupAddress: parseString(json['pickup_address']),
      pickupLat: parseDouble(json['pickup_lat']),
      pickupLng: parseDouble(json['pickup_lng']),
      dropoffAddress: parseString(json['dropoff_address']),
      dropoffLat: parseDouble(json['dropoff_lat']),
      dropoffLng: parseDouble(json['dropoff_lng']),
      tripDate: parseString(json['trip_date'] ?? json['date']),
      returnDate: parseString(json['return_date']),
      tripType: parseString(json['trip_type']),
      departureTime: parseString(json['departure_time'] ?? json['time']),
      returnTime: parseString(json['return_time']),
      customerNotes: parseString(json['customer_notes']),
      contractDuration: parseString(json['contract_duration']),
      companyName: parseString(json['company_name']),
      contactPersonName: parseString(json['contact_person_name']),
      contactPhone: parseString(json['contact_phone']),
      carsCount: json['cars_count'] != null ? parseInt(json['cars_count'], 0) : null,
      serviceArea: parseString(json['service_area']),
      contractStartDate: parseString(json['contract_start_date']),
      contractNotes: parseString(json['contract_notes']),
      createdAt: parseString(json['created_at']) ?? '',
      updatedAt: parseString(json['updated_at']) ?? '',
      carType: json['car_type'] != null && json['car_type'] is Map
          ? PrivateCarType.fromJson(Map<String, dynamic>.from(json['car_type']))
          : null,
      car: json['car'] != null && json['car'] is Map
          ? PrivateCar.fromJson(Map<String, dynamic>.from(json['car']))
          : null,
    );
  }
}
