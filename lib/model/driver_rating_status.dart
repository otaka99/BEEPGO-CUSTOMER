class DriverRating {
  final int? id;
  final int? reservationId;
  final int rating;
  final String? comment;
  final String? createdAt;

  DriverRating({
    this.id,
    this.reservationId,
    required this.rating,
    this.comment,
    this.createdAt,
  });

  factory DriverRating.fromJson(Map<String, dynamic> json) {
    return DriverRating(
      id: json['id'] != null ? int.tryParse(json['id'].toString()) : null,
      reservationId: json['reservation_id'] != null
          ? int.tryParse(json['reservation_id'].toString())
          : null,
      rating: int.tryParse(json['rating'].toString()) ?? 0,
      comment: json['comment']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'reservation_id': reservationId,
      'rating': rating,
      'comment': comment,
      'created_at': createdAt,
    };
  }
}

class DriverRatingStatus {
  final bool success;
  final bool canRate;
  final bool alreadyRated;
  final String? reason;
  final DriverRating? existingRating;

  DriverRatingStatus({
    required this.success,
    required this.canRate,
    required this.alreadyRated,
    this.reason,
    this.existingRating,
  });

  factory DriverRatingStatus.fromJson(Map<String, dynamic> json) {
    DriverRating? ratingObj;
    if (json['existing_rating'] is Map) {
      ratingObj = DriverRating.fromJson(
          Map<String, dynamic>.from(json['existing_rating']));
    } else if (json['rating'] is Map) {
      ratingObj =
          DriverRating.fromJson(Map<String, dynamic>.from(json['rating']));
    }

    return DriverRatingStatus(
      success: json['success'] == true,
      canRate: json['can_rate'] == true,
      alreadyRated: json['already_rated'] == true,
      reason: json['reason']?.toString(),
      existingRating: ratingObj,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'can_rate': canRate,
      'already_rated': alreadyRated,
      'reason': reason,
      'existing_rating': existingRating?.toJson(),
    };
  }
}
