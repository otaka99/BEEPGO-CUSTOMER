
import 'package:beepgo_customer/model/reservation.dart';

class ReservationsResponse {
  List<Reservation>? items = [];

  ReservationsResponse({this.items});

  factory ReservationsResponse.fromJson(List<dynamic> list) {
    return ReservationsResponse(
        items: list.map((p) => Reservation.fromJson(p)).toList()
    );
  }
}