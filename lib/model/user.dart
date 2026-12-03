
import 'package:beepgo_customer/connection/response/trip_search_response.dart';
import 'driver_data.dart';

class DbUser{

    int? id, role;
    String? name, email, uid, fcmToken, avatar;
    double? wallet;
    String? address, telNumber;
    DriverData? driverData;


    DbUser(
        {this.id,
            this.name,
            this.email,
            this.uid,
            this.fcmToken,
            this.role,
            this.avatar,
            this.wallet,
            this.address,
            this.telNumber,
            this.driverData }
        );

    Map<String, dynamic> toJson() {
        return {
            'id': id,
            'name': name,
            'email': email,
            'uid': uid,
            'fcm_token': fcmToken,
            'role':role,
            'avatar':avatar,
            'wallet':wallet,
            'address': address,
            'tel_number': telNumber,
            'driver_information': driverData!=null? driverData!.toJson():null,
        };
    }

    static DbUser fromJson(json) {
        if (json is! Map) return DbUser();
        return DbUser(
            id: parseInt(json['id']),
            name: json['name']?.toString(),
            email: json['email']?.toString(),
            uid: json['uid']?.toString(),
            role: parseInt(json['role']),
            avatar: json['avatar']?.toString(),
            wallet: parseDouble(json['wallet']) ?? 0.0,
            fcmToken: json['fcm_token']?.toString(),
            address: json['address']?.toString(),
            telNumber: json['tel_number']?.toString(),
            driverData: (json['driver_information'] is Map) ? DriverData.fromJson(json['driver_information']) : null,
        );
    }

}
