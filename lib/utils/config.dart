class Config {

  /// -------------------- EDIT THIS WITH YOURS -------------------------------------------------

  // Edit WEB_URL with your url. Make sure you do not add backslash('/') in the end url
  // static String webUrl = "beepgo.net/backend";
  // static String serverUrl = "https://$webUrl";

  static String webUrl = "beepgo.net/backend";
  static String serverUrl = "https://$webUrl";
  static String cdnBaseUrl = "";

  static String socketUrl = "https://beepgo.net";
  static String socketPort = "443";
  static bool liveSocketEnabled = true;
  static bool onlinePaymentsEnabled = false;

  static String googleApikey = "AIzaSyCJbLRFo-sjGCNJQ4WMYVStJ3nBobW3NTw";
  static String systemName = "BeepGo";
  static String systemVersion = "1.0.0";
  static String systemCompany = "PeoFree ltd.";
  static String developerInfo = "Developed by $systemCompany";

  static String splashScreenImage1 = "assets/images/splash_1.png";
  static String splashScreenImage2 = "assets/images/splash_2.png";
  static String splashScreenImage3 = "assets/images/splash_3.png";

  static String splashScreenText1 = "Book, track, and manage your bus trips with BeepGo.\nSmart and safe transportation app for easy booking, live tracking, and secure payments.";
  static String splashScreenText2 = "Your ride, smarter and easier.\nNever be late once more with our rides moving around the clock.";
  static String splashScreenText3 = "Smart and safe transportation.\nOur main priority is your comfort and security on every trip.";

  static String shareText = "Let's go anywhere with our smart transport app $systemName! Easy booking, live tracking, and secure payments.";

  static String credits = "Icons and several images are made by vectorjuice from www.flaticon.com. See more at https://www.freepik.com/author/vectorjuice";


  static var braintreeTokenizationKey = "sandbox_8h4vrhnn_ybjk49xt4kwxmf5s";

  static var razorpayKey = "rzp_test_ijmPq7Vbya4sX1";
  //Public Key
  static var flutterwaveKey="FLWPUBK_TEST-5cb68e5b3515230a9aa660a724fd2985-X";

  static var paytabsProfileId= "89661";
  //Mobile SDK Keys
  static var paytabsServerKey= "S6JN266GWN-JHG92J9TLH-W9TD9BZTZW";
  static var paytabsClientKey= "CGKMQ7-92MD6H-TPM6P7-9BHNKB";/*Mobile SDK Keys*/
  //2 chars iso country code
  static var paytabsMerchantCountryCode= "EG";


  static String androidInterstitialAdUnitId = "ca-app-pub-3940256099942544/1033173712";
  static String iosInterstitialAdUnitId = "ca-app-pub-3940256099942544/4411468910";

  static String buildAvatarUrl(String? avatarPath) {
    if (avatarPath == null || avatarPath.trim().isEmpty) return "";
    
    // If it's already a full URL
    if (avatarPath.startsWith("http://") || avatarPath.startsWith("https://")) {
      return avatarPath;
    }
    
    String base = cdnBaseUrl.trim().isNotEmpty
        ? cdnBaseUrl.trim()
        : serverUrl.trim();
    String path = avatarPath.trim();
    
    // Ensure base doesn't end with slash
    if (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    
    // Normalize path to remove duplicate backend segments if base ends with backend
    if (base.endsWith('/backend')) {
      if (path.startsWith('/backend/')) {
        path = path.substring(8);
      } else if (path.startsWith('backend/')) {
        path = path.substring(7);
      }
    }
    
    // Ensure path starts with exactly one slash
    if (!path.startsWith('/')) {
      path = '/$path';
    }
    
    return "$base$path";
  }

}
