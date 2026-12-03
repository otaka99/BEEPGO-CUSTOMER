import 'package:flutter/material.dart';

class PrivateCar {
  final int id;
  final int? privateCarTypeId;
  final dynamic carType; // Can be a PrivateCarType or Map
  final String? nameEn;
  final String? nameAr;
  final String? model;
  final String? year;
  final int? capacity;
  final String? image;
  final String? imageUrl;
  final bool isActive;
  final String? status; // available or active status

  PrivateCar({
    required this.id,
    this.privateCarTypeId,
    this.carType,
    this.nameEn,
    this.nameAr,
    this.model,
    this.year,
    this.capacity,
    this.image,
    this.imageUrl,
    this.isActive = true,
    this.status,
  });

  String getLocalizedName(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    if (isRtl) {
      return nameAr ?? nameEn ?? '';
    }
    return nameEn ?? nameAr ?? '';
  }

  String get resolvedImageUrl {
    String? path = imageUrl;
    if (path == null || path.trim().isEmpty) {
      path = image;
    }
    if (path == null || path.trim().isEmpty) {
      return '';
    }
    path = path.trim();

    if (path.startsWith('http://') || path.startsWith('https://')) {
      if (path.contains('/backend/backend/')) {
        path = path.replaceAll('/backend/backend/', '/backend/');
      }
      return path;
    }
    if (path.startsWith('/backend/storage/cars/')) {
      return 'https://beepgo.net$path';
    }
    if (path.startsWith('backend/storage/cars/')) {
      return 'https://beepgo.net/$path';
    }
    if (path.startsWith('/storage/cars/')) {
      return 'https://beepgo.net/backend$path';
    }
    if (path.startsWith('storage/cars/')) {
      return 'https://beepgo.net/backend/$path';
    }

    return 'https://beepgo.net/backend/storage/cars/$path';
  }

  String getSubtitle(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    String? yearStr;
    if (year != null && year!.trim().isNotEmpty) {
      yearStr = year!.trim();
    }

    String? passengerStr;
    if (model != null && model!.trim().isNotEmpty) {
      final count = model!.trim();
      passengerStr = isRtl ? "$count ركاب" : "$count passengers";
    }

    if (yearStr != null && passengerStr != null) {
      return "$yearStr · $passengerStr";
    } else if (yearStr != null) {
      return yearStr;
    } else if (passengerStr != null) {
      return passengerStr;
    }
    return "";
  }

  static PrivateCar fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic val, int fallback) {
      if (val == null) return fallback;
      if (val is int) return val;
      if (val is double) return val.toInt();
      if (val is String) return int.tryParse(val) ?? fallback;
      return fallback;
    }

    bool parseBool(dynamic val, bool fallback) {
      if (val == null) return fallback;
      if (val is bool) return val;
      if (val is int) return val == 1;
      if (val is String) {
        final lower = val.toLowerCase();
        return lower == 'true' || lower == '1' || lower == 'yes' || lower == 'active';
      }
      return fallback;
    }

    String? parseString(dynamic val) {
      if (val == null) return null;
      return val.toString();
    }

    String? rawImage = parseString(json['image']);
    String? rawImageUrl = parseString(json['image_url']);
    String? rawPhoto = parseString(json['photo']);
    String? rawPath = parseString(json['path']);
    String? rawFilename = parseString(json['filename']);

    String? finalImage = rawImage ?? rawPhoto ?? rawPath ?? rawFilename;

    return PrivateCar(
      id: parseInt(json['id'], 0),
      privateCarTypeId: json['private_car_type_id'] != null 
          ? parseInt(json['private_car_type_id'], 0)
          : (json['car_type_id'] != null ? parseInt(json['car_type_id'], 0) : null),
      carType: json['car_type'],
      nameEn: parseString(json['name_en'] ?? json['name']),
      nameAr: parseString(json['name_ar']),
      model: parseString(json['model']),
      year: parseString(json['year']),
      capacity: json['capacity'] != null ? parseInt(json['capacity'], 0) : null,
      image: finalImage,
      imageUrl: rawImageUrl,
      isActive: parseBool(json['is_active'] ?? json['active'], true),
      status: parseString(json['status'] ?? json['available']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'private_car_type_id': privateCarTypeId,
      'car_type': carType,
      'name_en': nameEn,
      'name_ar': nameAr,
      'model': model,
      'year': year,
      'capacity': capacity,
      'image': image,
      'image_url': imageUrl,
      'is_active': isActive ? 1 : 0,
      'status': status,
    };
  }
}
