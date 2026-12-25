import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/connection/response/auth_response.dart';
import 'package:beepgo_customer/gui/widgets/sign_up_widget.dart';
import 'package:beepgo_customer/model/loading_state.dart';
import 'package:beepgo_customer/model/user.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/auth.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements Auth {
  bool emailInUse = false;
  String? signInError;
  int signIns = 0;

  @override
  Future<String?> createUser(String? email, String? password) async {
    if (emailInUse) throw const AuthFailureException('email-already-in-use', 'in use');
    return 'new-login';
  }

  @override
  Future<String?> signIn(String email, String password) async {
    signIns++;
    if (signInError != null) throw AuthFailureException(signInError!, 'refused');
    return 'old-login';
  }

  @override
  Future<void> signOut() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeApis extends AllApis {
  int? existingRole; // null = the login has no BeepGo account
  Object? createError;
  final List<String?> created = [];

  @override
  Future<AuthResponse?> loginViaToken(
      String token, String deviceName, String? firebaseToken) async {
    if (existingRole == null) throw AccountNotFoundException('not found');
    return AuthResponse(user: DbUser(id: 1, role: existingRole), token: 'server');
  }

  @override
  Future<AuthResponse?> createUser(
      String name, String token, String deviceName, String? firebaseToken,
      {String? phone, String? phoneVerificationToken}) async {
    created.add('$token/$phone/$phoneVerificationToken');
    if (createError != null) throw createError!;
    return AuthResponse(user: DbUser(id: 2, role: 1, name: name), token: 'server');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FormModel extends ChangeNotifier implements ThisApplicationViewModel {
  String? sentEmail;
  @override
  LoadingState? signUpLoadingState = LoadingState();

  @override
  Future<String?> signUp(String? name, String? email, String? password,
      {String? phone, String? phoneVerificationToken}) async {
    sentEmail = email;
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('valid emails are accepted, spaces and hidden marks are removed', () {
    for (final email in [
      'name@gmail.com', 'name@gmail.com ', ' name@gmail.com', 'name@gmail.com\u200f',
      'name+a@gmail.com', 'name_x@hotmail.com', 'name-x@yahoo.com', 'n@mail.co.uk', 'n@my-site.com',
    ]) {
      expect(AppTheme.isValidEmail(email), isTrue, reason: '[$email]');
    }
    expect(AppTheme.cleanEmail(' name@gmail.com\u200f '), 'name@gmail.com');
    for (final email in ['', null, 'name', 'name@', 'name@gmail', 'na me@gmail.com', '@gmail.com', 'a@b@c.com']) {
      expect(AppTheme.isValidEmail(email), isFalse, reason: '[$email]');
    }
  });

  testWidgets('the form sends the email without the space the keyboard added', (tester) async {
    tester.view.physicalSize = const Size(1200, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await serviceLocator.reset();
    final model = _FormModel();
    serviceLocator.registerSingleton<ThisApplicationViewModel>(model);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(393, 852),
      builder: (_, _) => MaterialApp(
        // the test font is much wider than the app's font
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(0.5)),
          child: child!,
        ),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: SignUpForm(null, verifiedPhone: '01000000000', phoneVerificationToken: 'x'),
          ),
        ),
      ),
    ));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Test Name');
    await tester.enterText(fields.at(1), 'name_x@gmail.com ');
    await tester.enterText(fields.at(3), 'Passw0rd!');
    await tester.enterText(fields.at(4), 'Passw0rd!');
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.byType(ElevatedButton).first);
    await tester.pump();
    expect(model.sentEmail, 'name_x@gmail.com');
  });

  group('sign up', () {
    late _FakeAuth auth;
    late _FakeApis apis;
    late ThisApplicationViewModel vm;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'), (_) async => ['wifi']);
      await serviceLocator.reset();
      auth = _FakeAuth();
      apis = _FakeApis();
      serviceLocator.registerSingleton<Auth>(auth);
      serviceLocator.registerSingleton<AllApis>(apis);
      vm = ThisApplicationViewModel();
      vm.deviceData = {'model': 'test-device'};
      vm.signInLoadingState = LoadingState();
      vm.signUpLoadingState = LoadingState();
    });

    Future<String?> signUp() => vm.signUp('Name', 'name@gmail.com', 'Passw0rd!',
        phone: '01000000000', phoneVerificationToken: 'phone-token');

    test('a new email registers as before', () async {
      expect(await signUp(), 'server');
      expect(apis.created, ['new-login/01000000000/phone-token']);
      expect(auth.signIns, 0);
    });

    test('a half finished registration is completed', () async {
      auth.emailInUse = true;
      expect(await signUp(), 'server');
      expect(apis.created, ['old-login/01000000000/phone-token']);
      expect(vm.signUpLoadingState!.loadError, isNot(1));
    });

    test('an existing customer is signed in, not registered again', () async {
      auth.emailInUse = true;
      apis.existingRole = 1;
      expect(await signUp(), 'server');
      expect(apis.created, isEmpty);
    });

    test("a captain's login is never registered as a customer", () async {
      auth.emailInUse = true;
      apis.existingRole = 2;
      expect(await signUp(), isNull);
      expect(apis.created, isEmpty);
      expect(vm.signUpLoadingState!.loadError, 1);
      expect(vm.signUpLoadingState!.error, isNotEmpty);
    });

    test('a wrong password says the email is already registered', () async {
      auth.emailInUse = true;
      auth.signInError = 'invalid-credential';
      expect(await signUp(), isNull);
      expect(apis.created, isEmpty);
      expect(vm.signUpLoadingState!.error, contains('مسجل بالفعل'));
    });

    test('the button works again after the server refuses', () async {
      apis.createError = Exception('refused by server');
      expect(await signUp(), isNull);
      expect(vm.signUpLoadingState!.inLoading(), isFalse);
      expect(vm.signUpLoadingState!.error, 'refused by server');
    });
  });
}
