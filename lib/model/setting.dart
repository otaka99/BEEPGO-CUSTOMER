
class Setting{

    String? currencyCode;
    String?  paymentMethod;
    bool? showAds;
    bool? allowSeatSelection;
    bool? otpRequired;
    bool? onlinePaymentsEnabled;
    bool? walletPaymentsEnabled;
    int? maxReservationsPerTrip;
    Setting({
        this.currencyCode,
        this.paymentMethod,
        this.showAds,
        this.allowSeatSelection,
        this.otpRequired,
        this.onlinePaymentsEnabled,
        this.walletPaymentsEnabled,
        this.maxReservationsPerTrip,
    });

    Map<String, dynamic> toJson() {
        return {
            'currency_code': currencyCode,
            'payment_method': paymentMethod,
            'allow_ads_in_customer_app': showAds,
            'allow_seat_selection': allowSeatSelection,
            'otp_required': otpRequired,
            'online_payments_enabled': onlinePaymentsEnabled,
            'wallet_payments_enabled': walletPaymentsEnabled,
            'max_reservations_per_trip': maxReservationsPerTrip,
        };
    }

    static bool? _parseOptionalBool(dynamic value) {
        if (value == null) return null;
        if (value is bool) return value;
        if (value is num) return value == 1;
        if (value is String) {
            final normalized = value.trim().toLowerCase();
            if (normalized == '1' || normalized == 'true') return true;
            if (normalized == '0' || normalized == 'false') return false;
        }
        return null;
    }

    static Setting fromJson(json) {
        return Setting(
            currencyCode: json['currency_code'],
            paymentMethod: json['payment_method'],
            showAds: json['allow_ads_in_customer_app']!=null? (json['allow_ads_in_customer_app'] == 1 ? true : false) : false,
            allowSeatSelection: json['allow_seat_selection']!=null? (json['allow_seat_selection'] == 1 ? true : false) : false,
            otpRequired: json['otp_required']!=null? (json['otp_required'] == 1 ? true : false) : false,
            onlinePaymentsEnabled: _parseOptionalBool(json['online_payments_enabled']),
            walletPaymentsEnabled: _parseOptionalBool(json['wallet_payments_enabled']),
            maxReservationsPerTrip: json['max_reservations_per_trip'],
        );
    }

}
