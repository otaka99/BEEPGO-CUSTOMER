import 'package:beepgo_customer/utils/tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cleanAddress drops map plus codes and postal codes', () {
    expect(Tools.cleanAddress('32HV+W8Q، كرداسة، محافظة الجيزة 3650402'), 'كرداسة، محافظة الجيزة');
    expect(Tools.cleanAddress('Cairo Governorate, 29QW+VX5'), 'Cairo Governorate');
    expect(Tools.cleanAddress('أبو رواش / السلاب'), 'أبو رواش / السلاب');
    expect(Tools.cleanAddress('29QW+VX5'), isNull);
    expect(Tools.cleanAddress(null), isNull);
  });
}
