import 'dart:io';

import 'package:animated_splash_screen/animated_splash_screen.dart';
import 'package:beepgo_customer/utils/config.dart';
import 'package:beepgo_customer/widgets.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:icon_badge/icon_badge.dart';
import 'package:unicons/unicons.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;

import 'firebase_options.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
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
import 'gui/screens/notifications_screen.dart';
import 'gui/screens/sign_in_screen.dart';

import 'gui/screens/subscription_entry_choice_screen.dart';
import 'gui/screens/my_journey_screen.dart';
import 'gui/screens/support/ticket_detail_screen.dart';
import 'gui/screens/support/support_home_screen.dart';
import 'gui/screens/refund_request_details_screen.dart';
import 'gui/screens/refund_requests_list_screen.dart';

import 'gui/widgets/custom_app_bar.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'gui/widgets/my_interstitial_ad.dart';
import 'model/push_notification.dart';

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}

void showNotification(PushNotification notification) {
  showSimpleNotification(
    Text(
      notification.title!,
      style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppTheme.colorSecondary),
    ),
    subtitle: Text(
      notification.body!,
      style: const TextStyle(fontSize: 14, color: AppTheme.darkGrey),
    ),
    background: Colors.white,
    leading: const ClipRRect(
      borderRadius: BorderRadius.all(Radius.circular(20)),
      child: CircleAvatar(
        backgroundImage: AssetImage("assets/images/notification.png"),
        backgroundColor: AppTheme.lightGrey,
      ),
    ),
    duration: const Duration(seconds: 4),
  );

  ThisApplicationViewModel thisAppModel =
  serviceLocator<ThisApplicationViewModel>();
  thisAppModel.addNewUnseenNotification(notification);
}

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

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

  if (title != null || body != null) {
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
  if (!Platform.isIOS) {
    MobileAds.instance.initialize();
  }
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
    runApp(ScreenUtilInit(
      designSize: const Size(1440/4, 3120/4),
      minTextAdapt: false,
      splitScreenMode: false,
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
    ));
  });
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  MyAppState createState() => MyAppState();
}

class MyAppState extends State<MyApp> {
  ThisApplicationViewModel thisAppModel =
  serviceLocator<ThisApplicationViewModel>();

  Future<Widget> loadFromFuture() async {
    bool doNotShowLanding = false;
    try {
      await Future.delayed(const Duration(milliseconds: 800));
      doNotShowLanding = await Tools.getDonotShow();
      await thisAppModel.initPlatformState().timeout(const Duration(seconds: 3));
      await thisAppModel.isUserLoggedIn().timeout(const Duration(seconds: 4));
    } catch (e) {
      if (kDebugMode) {
        print("Splash screen initialization error: $e");
      }
    }
    return MainApp(doNotShowLanding);
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig().init(context);
    return AnimatedSplashScreen.withScreenFunction(
      splash: getSplashScreen(),
      centered: true,
      splashIconSize: SizeConfig.screenHeight,
      screenFunction: () async {
        return loadFromFuture();
      },
    );
  }

  Widget getSplashScreen() {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF082C69), // Navy primary
            Color(0xFF061B40), // Dark navy
            Color(0xFF041030), // Deepest navy
          ],
          stops: [0.0, 0.55, 1.0],
        ),
      ),
      child: Stack(
        children: [
          // ── Decorative background circles ───────────────────
          Positioned(
            top: -80,
            right: -80,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFF5A114).withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            bottom: -120,
            left: -60,
            child: Container(
              width: 350,
              height: 350,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.04),
              ),
            ),
          ),
          Positioned(
            top: 200,
            left: -40,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFF5A114).withValues(alpha: 0.04),
              ),
            ),
          ),

          // ── Main content ─────────────────────────────────────
          SafeArea(
            child: Column(
              children: [
                // Top spacer — takes ~30% of screen
                const Spacer(flex: 30),

                // ── Logo — centered in high-contrast box ────
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 16.h),
                  margin: EdgeInsets.symmetric(horizontal: 40.w),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(color: Colors.white),
                  ),
                  child: Image.asset(
                    'assets/images/beepgo_logo.png',
                    width: SizeConfig.screenWidth! * 0.65,
                    fit: BoxFit.contain,
                  ),
                ),

                const SizedBox(height: 32),

                // ── Tagline ──────────────────────────────────────
                Text(
                  isRtl ? 'رحلتك أذكى وأسهل' : 'Your ride, smarter and easier',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    
                    letterSpacing: 0.3,
                  ),
                ),

                const SizedBox(height: 8),

                // ── Sub-tagline ──────────────────────────────────
                Text(
                  isRtl ? 'تنقل ذكي وآمن' : 'Smart and safe transportation',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFB8C8E8),
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    
                    letterSpacing: 0.2,
                  ),
                ),

                // Middle spacer
                const Spacer(flex: 40),

                // ── Gold progress indicator ──────────────────────
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFF5A114)),
                    backgroundColor: Color(0x33F5A114),
                  ),
                ),

                const SizedBox(height: 10),

                // ── Preparing text ───────────────────────────────
                Text(
                  isRtl ? 'جاري تجهيز رحلتك القادمة...' : 'Preparing your next journey...',
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 12,
                    
                    letterSpacing: 0.3,
                  ),
                ),

                const Spacer(flex: 10),

                // ── Bottom brand line ─────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFFF5A114),
                        size: 14,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'BeepGo · Powered by PeoFree ltd.',
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 11,
                          
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MainApp extends StatefulWidget {
  final bool? doNotShowLanding;
  const MainApp(this.doNotShowLanding, {Key? key}) : super(key: key);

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

    return OverlaySupport(
      child: MaterialApp(
          navigatorKey: appNavigatorKey,
          debugShowCheckedModeBanner: false,
          title: Config.systemName,
          theme: customizeAppTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: _locale,
          home: startScreen),
    );
  }

  customizeAppTheme() {
    final isArabic = _locale?.languageCode == 'ar';
    final baseTheme = ThemeData(
      fontFamily: AppTheme.fontName,
      colorScheme: const ColorScheme.light().copyWith(
        primary: AppTheme.veryLightPrimary,
      ),
      dividerTheme: const DividerThemeData(
        color: AppTheme.lightGrey,
        thickness: 1,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        labelStyle: TextStyle(
          color: AppTheme.veryLightPrimary,
        ),
        hintStyle: TextStyle(
          color: AppTheme.veryLightPrimary,
        ),
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(
            color: AppTheme.veryLightPrimary,
          ),
        ),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(
            color: AppTheme.veryLightPrimary,
          ),
        ),
      ),
    );

    if (isArabic) {
      try {
        return baseTheme.copyWith(
          textTheme: GoogleFonts.cairoTextTheme(baseTheme.textTheme),
        );
      } catch (e) {
        return baseTheme;
      }
    }
    return baseTheme;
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
    const SubscriptionEntryChoiceScreen(isTab: true),
    const MyJourneyScreen(),
    const SizedBox.shrink(),
    const MoreScreen()
  ];
  PageController? _pageController;

  void setIndex(int index) {
    setState(() {
      _currentIndex = index;
      _pageController?.jumpToPage(index);
    });
  }

  @override
  void dispose() {
    super.dispose();
    MyInterstitialAd.dispose();
  }

  int _currentIndex = 0;
  bool _isExitDialogShowing = false;

  void _showExitDialog(BuildContext context) {
    if (_isExitDialogShowing) return;
    _isExitDialogShowing = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          title: Text(translation(context)?.exitTitle ?? "Exit BeepGo?"),
          content: Text(translation(context)?.exitMessage ?? "Are you sure you want to close the app?"),
          actions: <Widget>[
            TextButton(
              child: Text(translation(context)?.stay ?? "Stay"),
              onPressed: () {
                _isExitDialogShowing = false;
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: Text(translation(context)?.exit ?? "Exit", style: const TextStyle(color: Colors.red)),
              onPressed: () {
                _isExitDialogShowing = false;
                Navigator.of(context).pop();
                SystemNavigator.pop();
              },
            ),
          ],
        );
      },
    ).then((_) {
      _isExitDialogShowing = false;
    });
  }

  @override
  void initState() {
    super.initState();
    MyInterstitialAd.createInterstitialAd();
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

      showNotification(notification);
      showNotificationDialog(context, notification);
      thisAppModel.getNotificationsEndpoint();
      final type = message.data["type"]?.toString();
      if (type == "trip_cancelled" || type == "trip_rescheduled") {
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
        appBar: (_currentIndex == 0 || _currentIndex == 1 || _currentIndex == 2 || _currentIndex == 3) ? null : _getAppBar(),
        body: SizedBox.expand(
          child: PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
                MyInterstitialAd.showInterstitialAd();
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
      translation(context)?.carBooking ?? 'Car Booking',
      translation(context)?.more ?? 'More',
    ];
    final icons = [
      UniconsLine.estate,
      Icons.card_membership_rounded,
      UniconsLine.ticket,
      Icons.directions_car_rounded,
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
                  badgeColor: AppTheme.colorSecondary,
                  itemColor: Colors.white,
                  hideZero: true,
                  right: 0,
                );
              } else if (index == 3) {
                final isRtl = Directionality.of(context) == TextDirection.rtl;
                iconWidget = Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    iconWidget,
                    Positioned(
                      top: -6.h,
                      right: isRtl ? null : -12.w,
                      left: isRtl ? -12.w : null,
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                        decoration: BoxDecoration(
                          color: AppTheme.colorSecondary,
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          isRtl ? 'قريباً' : 'Soon',
                          style: TextStyle(
                            fontSize: 7.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (index == 3) {
                      _showCarBookingComingSoonSheet(context);
                      return;
                    }
                    setState(() {
                      _currentIndex = index;
                      MyInterstitialAd.showInterstitialAd();
                    });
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
                          color: isActive
                              ? AppTheme.primary.withValues(alpha: 0.10)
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

  void _showCarBookingComingSoonSheet(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          padding: EdgeInsets.fromLTRB(24.w, 16.h, 24.w, 28.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Grab handle
              Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
              SizedBox(height: 20.h),
              // Icon with circular container
              Container(
                width: 64.r,
                height: 64.r,
                decoration: BoxDecoration(
                  color: AppTheme.colorSecondary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.directions_car_rounded,
                  color: AppTheme.colorSecondary,
                  size: 32.sp,
                ),
              ),
              SizedBox(height: 12.h),
              // Badge pill
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: AppTheme.colorSecondary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Text(
                  isRtl ? 'قريباً' : 'Coming Soon',
                  style: TextStyle(
                    color: AppTheme.colorSecondary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.sp,
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                translation(context)?.carBooking ?? (isRtl ? 'حجز سيارة خاصة' : 'Private Car Booking'),
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8.h),
              Text(
                isRtl
                    ? 'خدمة حجز السيارات الخاصة قيد التطوير حالياً وستكون متاحة قريباً في تحديث قادم.'
                    : 'Private car booking service is currently under development and will be available soon in an upcoming update.',
                style: TextStyle(
                  fontSize: 13.sp,
                  color: AppTheme.normalGrey,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 24.h),
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    isRtl ? 'حسناً' : 'Got it',
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _getAppBar() {
    return const CustomAppBar();
  }
}


