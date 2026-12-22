import 'dart:io';
import 'package:beepgo_customer/utils/push_preference.dart';
import 'dart:math' as math;

import 'package:animated_splash_screen/animated_splash_screen.dart';
import 'package:beepgo_customer/utils/config.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:icon_badge/icon_badge.dart';
import 'package:unicons/unicons.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;

import 'firebase_options.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_splash.dart';
import 'package:beepgo_customer/gui/screens/waitlist_request_screen.dart';
import 'package:beepgo_customer/gui/screens/shuttle_discovery_screen.dart';
import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/utils/size_config.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/utils/time_utils.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/gui/screens/more_screen.dart';
import 'package:overlay_support/overlay_support.dart';
import 'package:provider/provider.dart';
import 'gui/languages/l10n/app_localizations.dart';
import 'gui/languages/language_constants.dart';
import 'gui/screens/home_screen.dart';
import 'gui/screens/landing_pages_screen.dart';
import 'gui/screens/regular_subscription_my_subscriptions_screen.dart';
import 'gui/screens/language_select_screen.dart';
import 'gui/screens/notifications_screen.dart';
import 'gui/screens/sign_in_screen.dart';

import 'gui/screens/subscription_discovery_screen.dart';
import 'gui/screens/my_journey_screen.dart';
import 'gui/screens/track_bus_screen.dart';
import 'gui/screens/support/ticket_detail_screen.dart';
import 'gui/screens/support/support_home_screen.dart';
import 'gui/screens/refund_request_details_screen.dart';
import 'gui/screens/refund_requests_list_screen.dart';

import 'gui/widgets/custom_app_bar.dart';
import 'gui/widgets/in_app_banner.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'model/push_notification.dart';

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}

void showNotification(PushNotification notification, {VoidCallback? onTap}) async {
  // customer turned notifications off (More → Notifications)
  if (!await PushPreference.isEnabled()) return;
  InAppBanner.show(
    title: notification.title ?? '',
    message: notification.body,
    type: InAppBannerType.notification,
    duration: const Duration(seconds: 5),
    onTap: onTap,
  );

  ThisApplicationViewModel thisAppModel =
  serviceLocator<ThisApplicationViewModel>();
  thisAppModel.addNewUnseenNotification(notification);
}

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

// Navigator of the inner MaterialApp (MainApp); the outer splash app forwards Back to it.
// same navigator as appNavigatorKey (in-app banners and auth redirects use one key)
final GlobalKey<NavigatorState> mainNavigatorKey = appNavigatorKey;

const AndroidNotificationChannel beepgoSupportChannel = AndroidNotificationChannel(
  'beepgo_support_v1',
  'BeepGo Support & Alerts',
  description: 'Notifications for tickets, refunds and support',
  importance: Importance.max,
  sound: RawResourceAndroidNotificationSound('beepgo_notification'),
  playSound: true,
);

/////////////////////////////////////////////////////////////////
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  if (kDebugMode) {
    print("Handling a background message: ${message.data["body"] ?? message.notification?.body}");
  }

  const AndroidNotificationDetails androidPlatformChannelSpecifics =
  AndroidNotificationDetails(
    'beepgo_support_v1', 'BeepGo Support & Alerts',
    channelDescription: 'Notifications for tickets, refunds and support',
    icon: '@mipmap/launcher_icon',
    sound: RawResourceAndroidNotificationSound('beepgo_notification'),
    playSound: true,
    importance: Importance.max,
    priority: Priority.high,
  );

  const NotificationDetails platformChannelSpecifics =
  NotificationDetails(android: androidPlatformChannelSpecifics);

  final title = message.notification?.title ?? message.data["title"];
  final body = message.notification?.body ?? message.data["body"];

  if ((title != null || body != null) && await PushPreference.isEnabled()) {
    try {
      await flutterLocalNotificationsPlugin.show(
        0,
        title,
        body,
        platformChannelSpecifics,
      );
    } catch (e) {
      if (kDebugMode) {
        print("Background notification show error: $e");
      }
    }
  }
}
////////////////////////////////////////////////////////////////////
Future<void> main() async {
  HttpOverrides.global = MyHttpOverrides();
  setupServiceLocator();
  WidgetsFlutterBinding.ensureInitialized();
  TimeUtils.init();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Initialize Local Notifications safely
  try {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/launcher_icon');
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings();
    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );
    await flutterLocalNotificationsPlugin.initialize(initializationSettings);

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(beepgoSupportChannel);
  } catch (e) {
    if (kDebugMode) {
      print("Local notifications init error: $e");
    }
  }

  ///////////////////////////////////////////////////////////
  try {
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    FirebaseMessaging.instance.requestPermission();
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  } catch (e) {
    if (kDebugMode) {
      print("Firebase setup error: $e");
    }
  }
  ///////////////////////////////////////////////////////////
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [SystemUiOverlay.bottom]);

  ThisApplicationViewModel thisAppModel =
  serviceLocator<ThisApplicationViewModel>();

  try {
    String? token = await FirebaseMessaging.instance.getToken().timeout(const Duration(seconds: 4));
    if (kDebugMode) {
      print("FirebaseMessaging token $token");
    }
    if (token != null) {
      thisAppModel.firebaseToken = token;
    }
  } catch (e) {
    if (kDebugMode) {
      print("Error fetching token: $e");
    }
  }

  FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
    thisAppModel.firebaseToken = newToken;
  });

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])
      .then((_) {
    runApp(PhoneWidthFrame(child: ScreenUtilInit(
      designSize: const Size(1440/4, 3120/4),
      minTextAdapt: true,
      splitScreenMode: false,
      // .sp follows the smaller screen axis and is capped, so text keeps the
      // same weight on small phones, large phones and tablets
      fontSizeResolver: (fontSize, instance) =>
          fontSize * math.min(instance.scaleWidth, instance.scaleHeight).clamp(0.9, 1.2),
      builder: (context, child) {
        return MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: thisAppModel),
            ],
            child: const MaterialApp(
              debugShowCheckedModeBanner: false,
              home: MyApp(),
            ));
      }
    )));
  });
}

/// Tablets and other wide screens: the app keeps a phone-width column centred on a
/// navy background instead of stretching. ScreenUtil sits below this, so all sizes
/// are computed for the column width.
class PhoneWidthFrame extends StatelessWidget {
  final Widget child;
  static const double maxWidth = 480;

  const PhoneWidthFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final media = MediaQueryData.fromView(View.of(context));
    if (media.size.width <= 600) return child;
    final width = maxWidth.clamp(0.0, media.size.width).toDouble();
    return ColoredBox(
      color: const Color(0xFF061B40),
      child: Center(
        child: SizedBox(
          width: width,
          child: MediaQuery(
            data: media.copyWith(size: Size(width, media.size.height)),
            child: child,
          ),
        ),
      ),
    );
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  MyAppState createState() => MyAppState();
}

class MyAppState extends State<MyApp> {
  ThisApplicationViewModel thisAppModel =
  serviceLocator<ThisApplicationViewModel>();

  // Splash runs before the saved locale is applied, so read it directly (Arabic by default)
  bool _isArabicSplash = true;

  @override
  void initState() {
    super.initState();
    getLocale().then((locale) {
      if (mounted) {
        setState(() {
          _isArabicSplash = locale.languageCode == ARABIC;
        });
      }
    });
  }

  Future<Widget> loadFromFuture() async {
    bool doNotShowLanding = false;
    bool languageChosen = true;
    try {
      await Future.delayed(const Duration(milliseconds: 800));
      doNotShowLanding = await Tools.getDonotShow();
      languageChosen = await hasChosenLanguage();
      await thisAppModel.initPlatformState().timeout(const Duration(seconds: 3));
      await thisAppModel.isUserLoggedIn().timeout(const Duration(seconds: 4));
    } catch (e) {
      if (kDebugMode) {
        print("Splash screen initialization error: $e");
      }
    }
    // MainApp runs its own MaterialApp inside this outer one. Without this the
    // outer route reports "nothing to pop" to Android (predictive back) and Back
    // closes the app from any screen. Forward Back to the inner navigator so its
    // screens (and the home PopScope) handle it; leave the app only if none does.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final innerNavigator = mainNavigatorKey.currentState;
        if (innerNavigator == null) {
          SystemNavigator.pop();
          return;
        }
        innerNavigator.maybePop().then((handled) {
          if (!handled) SystemNavigator.pop();
        });
      },
      child: MainApp(doNotShowLanding, languageChosen: languageChosen),
    );
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig().init(context);
    return AnimatedSplashScreen.withScreenFunction(
      splash: getSplashScreen(),
      backgroundColor: AppTheme.darkPrimary,
      centered: true,
      splashIconSize: SizeConfig.screenHeight,
      screenFunction: () async {
        return loadFromFuture();
      },
    );
  }

  Widget getSplashScreen() {
    return BeepGoSplash(isRtl: _isArabicSplash);
  }
}

class MainApp extends StatefulWidget {
  final bool? doNotShowLanding;
  /// false on first launch: the language screen comes before onboarding
  final bool languageChosen;
  const MainApp(this.doNotShowLanding, {Key? key, this.languageChosen = true}) : super(key: key);

  @override
  State<MainApp> createState() => _MainAppState();

  static void setLocale(BuildContext context, Locale newLocale) {
    _MainAppState? state = context.findAncestorStateOfType<_MainAppState>();
    state?.setLocale(newLocale);
  }
  static bool isRtl(BuildContext context){
    return Directionality.of(context)==TextDirection.rtl;
  }
}

class _MainAppState extends State<MainApp> {
  Locale? _locale;

  setLocale(Locale locale) {
    Tools.displayLocale = locale.languageCode;
    setState(() {
      _locale = locale;
    });
  }

  @override
  void initState() {
    getLocale().then((locale) {
      setState(() {
        if (kDebugMode) {
          print("locale ${locale.languageCode}");
        }
        _locale = locale;
        Tools.displayLocale = locale.languageCode;
      });
    });
    super.initState();
  }

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();
    Widget startScreen;
    if (widget.doNotShowLanding == true) {
      if (thisAppModel.isLoggedIn == true) {
        startScreen = MyHomePage();
      } else {
        startScreen = const SignInScreen(null);
      }
    } else {
      startScreen = const LandingPagesScreen();
    }
    if (!widget.languageChosen) {
      startScreen = LanguageSelectScreen(next: startScreen);
    }

    return OverlaySupport(
      child: MaterialApp(
          navigatorKey: appNavigatorKey,
          debugShowCheckedModeBanner: false,
          title: Config.systemName,
          theme: customizeAppTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: appLocales,
          locale: _locale,
          // Respect the user's text size, within limits the layouts can hold
          builder: (context, child) => MediaQuery.withClampedTextScaling(
                minScaleFactor: 0.9,
                maxScaleFactor: 1.2,
                child: child!,
              ),
          home: startScreen),
    );
  }

  customizeAppTheme() {
    // BeepGo brand theme: navy primary, gold accent, one font (Cairo) for every
    // language, and consistent shapes so default widgets match the custom screens.
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppTheme.primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppTheme.primary,
      onPrimary: Colors.white,
      secondary: AppTheme.gold,
      onSecondary: Colors.white,
      surface: Colors.white,
      onSurface: AppTheme.darkGrey,
      error: AppTheme.error,
    );
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    // one typeface everywhere: component text styles below are Cairo too (a plain TextStyle
    // there would fall back to the system font for app bar titles, buttons, tabs and fields)
    final buttonText = GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w700);

    final baseTheme = ThemeData(
      useMaterial3: true,
      fontFamily: GoogleFonts.cairo().fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppTheme.backgroundColor,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.cairo(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.gold,
          // white text on gold (brand choice)
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppTheme.lightGrey,
          elevation: 0,
          minimumSize: const Size(64, 50),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 50),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.primary,
          side: const BorderSide(color: AppTheme.gold, width: 1.4),
          minimumSize: const Size(64, 50),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppTheme.primary,
          textStyle: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppTheme.lightGrey),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: const Color(0xFFE8EEF8),
        side: const BorderSide(color: AppTheme.lightGrey),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700, color: AppTheme.darkGrey),
        secondaryLabelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700, color: AppTheme.primary),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppTheme.darkGrey,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppTheme.gold,
        linearTrackColor: AppTheme.veryLightGrey,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppTheme.primary,
        unselectedLabelColor: AppTheme.normalGrey,
        indicatorColor: AppTheme.primary,
        dividerColor: Colors.transparent,
        labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w800),
        unselectedLabelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w600),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppTheme.primary : null),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppTheme.primary : null),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppTheme.primary : AppTheme.veryLightPrimary),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AppTheme.primary,
        titleTextStyle: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.darkGrey),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppTheme.gold,
        foregroundColor: Colors.white,
      ),
      dividerTheme: const DividerThemeData(
        color: AppTheme.lightGrey,
        thickness: 1,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppTheme.primary,
        selectionHandleColor: AppTheme.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        labelStyle: GoogleFonts.cairo(color: AppTheme.normalGrey),
        floatingLabelStyle: GoogleFonts.cairo(color: AppTheme.primary, fontWeight: FontWeight.w700),
        hintStyle: GoogleFonts.cairo(color: AppTheme.veryLightPrimary),
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: AppTheme.primary, width: 1.6),
        ),
        enabledBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: AppTheme.lightGrey),
        ),
      ),
    );

    // Cairo covers Arabic and Latin, so both languages share one typeface
    try {
      return baseTheme.copyWith(
        textTheme: GoogleFonts.cairoTextTheme(baseTheme.textTheme).apply(
          bodyColor: AppTheme.darkGrey,
          displayColor: AppTheme.darkGrey,
        ),
      );
    } catch (e) {
      return baseTheme;
    }
  }
}

class MyHomePage extends StatefulWidget {
  static final GlobalKey<MyHomePageState> homeKey = GlobalKey<MyHomePageState>();
  MyHomePage({Key? key}) : super(key: homeKey);

  @override
  MyHomePageState createState() => MyHomePageState();
}

class MyHomePageState extends State<MyHomePage> {
  ThisApplicationViewModel thisAppModel =
  serviceLocator<ThisApplicationViewModel>();
  int notificationCounter = 1;

  String title = Config.systemName;
  final List<Widget> _children = [
    const HomeTab(),
    // the Subscriptions tab opens the fixed-route subscriptions directly (flexible is not offered yet)
    const SubscriptionDiscoveryScreen(isTab: true),
    const MyJourneyScreen(),
    const MoreScreen()
  ];
  PageController? _pageController;

  void setIndex(int index) {
    if (index == 2) MyJourneyScreen.opened.value++;
    setState(() {
      _currentIndex = index;
      _pageController?.jumpToPage(index);
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  int _currentIndex = 0;
  DateTime? _lastBackPressAt;

  void _showExitDialog(BuildContext context) {
    // Press back twice to leave instead of a blocking confirm dialog.
    final now = DateTime.now();
    if (_lastBackPressAt != null && now.difference(_lastBackPressAt!) < const Duration(seconds: 2)) {
      InAppBanner.dismiss();
      SystemNavigator.pop();
      return;
    }
    _lastBackPressAt = now;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    InAppBanner.show(
      title: isArabic ? 'اضغط رجوع مرة أخرى للخروج' : 'Press back again to exit',
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void initState() {
    super.initState();
    //////////////////////////////////////////////////
    initAndRegisterNotification();
    ////////////////////////////////////////////////////////////////
    _pageController = PageController();
    if (kDebugMode) {
      print("loading ...");
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        thisAppModel.getFavoritesEndpoint();
        thisAppModel.getReservationsEndpoint();
        thisAppModel.getPaymentsEndpoint();
        thisAppModel.getNotificationsEndpoint();
      });
    });
  }

  void initAndRegisterNotification() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      PushNotification notification = PushNotification(
          title: message.notification?.title ?? message.data["title"],
          body: message.notification?.body ?? message.data["body"],
          id: message.data["id"]);

      showNotification(notification, onTap: () => _routeNotificationMessage(message));
      thisAppModel.getNotificationsEndpoint();
      final trackedId = thisAppModel.trackedReservationId;
      if (trackedId != null) {
        thisAppModel.refreshReservationDetailsQuietly(trackedId);
      }
      final type = message.data["type"]?.toString();
      const tripUpdates = ["trip_cancelled", "trip_rescheduled", "bus_nearby", "bus_arrived", "passenger_boarded"];
      if (tripUpdates.contains(type)) {
        thisAppModel.getReservationsEndpoint();
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _routeNotificationMessage(message);
    });

    FirebaseMessaging.instance.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        _routeNotificationMessage(message);
      }
    });
  }

  void _routeNotificationMessage(RemoteMessage message) {
    thisAppModel.isUserLoggedIn().then((_) {
      if (thisAppModel.isLoggedIn == true && mounted) {
        thisAppModel.getNotificationsEndpoint();
        final type = message.data["type"]?.toString() ?? "";
        final complaintIdStr = message.data["complaint_id"] ?? message.data["ticket_id"];
        final refundIdStr = message.data["refund_request_id"] ?? message.data["refund_id"];

        if (type == "ticket" || type == "ticket_update" || complaintIdStr != null) {
          final ticketId = int.tryParse(complaintIdStr?.toString() ?? "");
          if (ticketId != null) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => TicketDetailScreen(ticketId: ticketId)),
            );
            return;
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const SupportHomeScreen()),
            );
            return;
          }
        } else if (type == "refund" || type == "refund_request" || refundIdStr != null) {
          final refundId = int.tryParse(refundIdStr?.toString() ?? "");
          if (refundId != null) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => RefundRequestDetailsScreen(requestId: refundId)),
            );
            return;
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const RefundRequestsListScreen()),
            );
            return;
          }
        }

        // Waitlist: "your trips are available" / reminders open the request with its countdown
        final waitlistIdStr = message.data["waitlist_request_id"];
        if (type == "subscription_waitlist" && waitlistIdStr != null && thisAppModel.apiToken != null) {
          final requestId = int.tryParse(waitlistIdStr.toString());
          if (requestId != null) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => WaitlistRequestScreen(api: WaitlistApi(thisAppModel.apiToken!), requestId: requestId)),
            );
            return;
          }
        }

        // B-04: "your seat is waiting" opens that route's booking on the held day
        if (type == "seat_alert") {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ShuttleDiscoveryScreen(
                openRouteId: int.tryParse(message.data["route_id"]?.toString() ?? ""),
                openDate: message.data["planned_date"]?.toString(),
              ),
            ),
          );
          return;
        }

        // A-10: "your subscription ends soon" opens My Subscriptions (renew from there)
        if (type == "subscription_renewal") {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const RegularSubscriptionMySubscriptionsScreen()),
          );
          return;
        }

        // "the driver is near / arrived" opens the tracking of the booking at that stop
        if (type == "bus_nearby" || type == "bus_arrived") {
          final reservationId = int.tryParse(message.data["reservation_id"]?.toString() ?? "");
          if (reservationId != null) {
            thisAppModel.getReservationsEndpoint();
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => TrackBusScreen(reservationId: reservationId)),
            );
            return;
          }
        }

        if (type == "trip_cancelled" || type == "trip_rescheduled") {
          thisAppModel.getReservationsEndpoint();
        }

        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const NotificationsScreen()),
        );
      }
    });
  }

  @override
  Widget build(context) {
    SizeConfig().init(context);

    return Consumer<ThisApplicationViewModel>(
      builder: (context, thisApplicationViewModel, child) {
        return _buildFirstScreen(context, thisApplicationViewModel);
      },
    );
  }

  Widget _buildFirstScreen(
      BuildContext context, ThisApplicationViewModel thisApplicationViewModel) {

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (navigator.canPop()) {
          navigator.pop(result);
          return;
        }
        if (_currentIndex != 0) {
          setState(() {
            _currentIndex = 0;
            _pageController?.jumpToPage(0);
          });
          return;
        }
        _showExitDialog(context);
      },
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        // No AppBar — Home, Subscriptions, Trips and Wallet tabs manage their own headers.
        appBar: (_currentIndex == 0 || _currentIndex == 1 || _currentIndex == 2) ? null : _getAppBar(),
        body: SizedBox.expand(
          child: PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            children: _children,
          ),
        ),
        bottomNavigationBar: _buildBeepGoNavBar(thisApplicationViewModel),
      ),
    );
  }

  // ── BeepGo Bottom Navigation Bar ──────────────────────────────────────────
  Widget _buildBeepGoNavBar(ThisApplicationViewModel vm) {
    final labels = [
      translation(context)?.home ?? 'Home',
      translation(context)?.subscriptions ?? 'Subscriptions',
      translation(context)?.myJourney ?? 'My Journey',
      translation(context)?.more ?? 'More',
    ];
    final icons = [
      UniconsLine.estate,
      Icons.card_membership_rounded,
      UniconsLine.ticket,
      UniconsLine.ellipsis_h,
    ];

    final isSixTabs = icons.length > 5;
    final iconSize = isSixTabs ? 18.sp : 22.sp;
    final fontSize = isSixTabs ? 8.5.sp : 10.sp;
    final activeHorizontalPadding = isSixTabs ? 6.w : 12.w;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          )
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64.h,
          child: Row(
            children: List.generate(icons.length, (index) {
              final isActive = _currentIndex == index;
              IconData iconData = icons[index];

              // Badge for Trips tab (index 2)
              Widget iconWidget = Icon(
                iconData,
                color: isActive ? AppTheme.primary : AppTheme.normalGrey,
                size: iconSize,
              );
              if (index == 2 && vm.activeReservations.isNotEmpty) {
                iconWidget = IconBadge(
                  icon: Icon(UniconsLine.ticket,
                      color: isActive ? AppTheme.primary : AppTheme.normalGrey,
                      size: iconSize),
                  itemCount: vm.activeReservations.length,
                  // navy on the active pill, gold otherwise; the number is always white
                  badgeColor: isActive ? AppTheme.primary : AppTheme.colorSecondary,
                  itemColor: Colors.white,
                  hideZero: true,
                  right: 0,
                );
              }

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() {
                      _currentIndex = index;
                    });
                    if (index == 2) MyJourneyScreen.opened.value++;
                    _pageController?.jumpToPage(index);
                  },
                  child: Column(
                     mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeInOut,
                        padding: EdgeInsets.symmetric(
                            horizontal: isActive ? activeHorizontalPadding : 0,
                            vertical: 4.h),
                        decoration: BoxDecoration(
                          // selected tab: light grey pill with a navy icon (selected states are never gold)
                          color: isActive
                              ? const Color(0xFFEEF1F6)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                        child: iconWidget,
                      ),
                      SizedBox(height: 2.h),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          labels[index],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: fontSize,
                            fontWeight: isActive
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: isActive
                                ? AppTheme.primary
                                : AppTheme.normalGrey,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _getAppBar() {
    return const CustomAppBar();
  }
}


