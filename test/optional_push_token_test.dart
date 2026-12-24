import 'dart:convert';

import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  for (final pushToken in [null, '', 'push-token']) {
    for (final login in [true, false]) {
      final action = login ? 'loginViaToken' : 'createCustomer';
      test('$action with push token "$pushToken"', () async {
        final api = AllApis();
        final result = await http.runWithClient(
          () => login
              ? api.loginViaToken('identity', 'device', pushToken)
              : api.createUser('name', 'identity', 'device', pushToken),
          () => MockClient((request) async {
            expect(request.url.path, endsWith('/api/auth/$action'));
            expect(jsonDecode(request.body), {
              if (!login) 'name': 'name',
              'token': 'identity',
              'device_name': 'device',
              if (pushToken != null && pushToken.isNotEmpty)
                'fcm_token': pushToken,
            });
            return http.Response('{"token":"session"}', 200);
          }),
        );
        expect(result?.token, 'session');
      });
    }
  }
}
