import 'package:flutter/material.dart';

class PrivateCarType {
  final int id;
  final String? nameEn;
  final String? nameAr;
  final String? descriptionEn;
  final String? descriptionAr;
  final bool isActive;
  final int sortOrder;
  final String? image;
  final String? imageUrl;

  PrivateCarType({
    required this.id,
    this.nameEn,
    this.nameAr,
    this.descriptionEn,
    this.descriptionAr,
    this.isActive = true,
    this.sortOrder = 0,
    this.image,
    this.imageUrl,
  });

  String getLocalizedName(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    if (isRtl) {
      return nameAr ?? nameEn ?? '';
    }
    return nameEn ?? nameAr ?? '';
  }

  String getLocalizedDescription(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    if (isRtl) {
      return descriptionAr ?? descriptionEn ?? '';
    }
    return descriptionEn ?? descriptionAr ?? '';
  }

  static PrivateCarType fromJson(Map<String, dynamic> json) {
    // Helper to safely parse int
    int parseInt(dynamic val, int fallback) {
      if (val == null) return fallback;
      if (val is int) return val;
      if (val is double) return val.toInt();
      if (val is String) return int.tryParse(val) ?? fallback;
      return fallback;
    }

    // Helper to safely parse bool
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

    return PrivateCarType(
      id: parseInt(json['id'], 0),
      nameEn: json['name_en']?.toString(),
      nameAr: json['name_ar']?.toString(),
      descriptionEn: json['description_en']?.toString(),
      descriptionAr: json['description_ar']?.toString(),
      isActive: parseBool(json['is_active'], true),
      sortOrder: parseInt(json['sort_order'], 0),
      image: json['image']?.toString(),
      imageUrl: json['image_url']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name_en': nameEn,
      'name_ar': nameAr,
      'description_en': descriptionEn,
      'description_ar': descriptionAr,
      'is_active': isActive ? 1 : 0,
      'sort_order': sortOrder,
      'image': image,
      'image_url': imageUrl,
    };
  }
}
