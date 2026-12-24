class PayResponse {
  double? newWalletBalance;
  bool? success;
  String? message;
  int? reservationId;
  PayResponse({this.newWalletBalance, this.success, this.message, this.reservationId});

  factory PayResponse.fromJson(Map<String, dynamic> json) {
    return PayResponse(
        newWalletBalance: json['new_wallet_balance'] != null ? double.parse(json['new_wallet_balance'].toString()) : null,
        success: json['success'],
        message: json['message'],
        reservationId: json['reservation_id'] != null ? int.tryParse(json['reservation_id'].toString()) : null
    );
  }
}