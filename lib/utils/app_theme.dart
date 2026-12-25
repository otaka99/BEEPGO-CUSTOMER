import 'package:flutter/material.dart';

//App colors and theme
class AppTheme {



  AppTheme._();

  static const Color veryLightPrimary = Color(0xFF94A3B8);
  static const Color lightPrimary = Color(0xFF1E3A8A);
  static const Color primary = Color(0xFF082C69);
  static const Color darkPrimary = Color(0xFF061B40);

  static const Color colorSecondary = Color(0xFFF5A114);
  static const Color lightColorSecondary = Color(0xFFFCD34D);

  static const Color backgroundColor = Color(0xFFF7F8FC);
  static const Color cardBackground = Colors.white;

  static const Color veryLightGrey = Color(0xFFF1F5F9);
  static const Color lightGrey = Color(0xFFE2E8F0);
  // #5B6B82 keeps secondary text at 4.5:1+ on white and on the page background
  static const Color normalGrey = Color(0xFF5B6B82);
  static const Color darkGrey = Color(0xFF081A38);

  // BeepGo brand semantic colors
  static const Color success = Color(0xFF16A36D);
  static const Color error = Color(0xFFDC4C64);
  static const Color gold = Color(0xFFF5A114);
  static const Color navy = Color(0xFF082C69);
  static const Color darkNavy = Color(0xFF061B40);

  static const String fontName = "Cairo";


  static const TextStyle menuItem = TextStyle( // h4 -> display1
    fontWeight: FontWeight.bold,
    fontSize: 18,
    letterSpacing: 0.4,
    height: 0.9,
    color: Colors.black,
  );

  static TextStyle headlineBig = const TextStyle(
    color: primary,
    fontSize: 35,
    fontWeight: FontWeight.w700,
  );
  static TextStyle textGreySmall = const TextStyle(
    color: AppTheme.normalGrey,
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );
  static TextStyle textPrimarySmallBold = const TextStyle(
    color: AppTheme.primary,
    fontSize: 14,
    fontWeight: FontWeight.w700,
  );
  static TextStyle textGreyMedium = const TextStyle(
    color: AppTheme.normalGrey,
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );
  static TextStyle textGreyLarge = const TextStyle(
    color: AppTheme.normalGrey,
    fontSize: 20,
    fontWeight: FontWeight.w700,
  );

  static TextStyle textWhiteSmall = const TextStyle(
    color: Colors.white,
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );

  static TextStyle textWhiteMedium = const TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );


  static TextStyle textWhiteLarge = const TextStyle(
    color: Colors.white,
    fontSize: 20,
    fontWeight: FontWeight.w700,
  );
  static TextStyle textDarkBlueSmall = const TextStyle(
    color: AppTheme.primary,
    fontSize: 14,
    fontWeight: FontWeight.w700,
  );

  static TextStyle textDarkBlueSmallLight = const TextStyle(
    color: AppTheme.primary,
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );

  static TextStyle textDarkBlueMedium = const TextStyle(
    color: AppTheme.primary,
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );
  static TextStyle textDarkBlueLarge = const TextStyle(
    color: AppTheme.primary,
    fontSize: 20,
    fontWeight: FontWeight.w700,
  );
  static TextStyle textDarkBlueXL = const TextStyle(
    color: AppTheme.primary,
    fontSize: 24,
    fontWeight: FontWeight.w700,
  );
  static TextStyle textdarkPrimaryLarge = const TextStyle(
    color: AppTheme.darkPrimary,
    fontSize: 20,
    fontWeight: FontWeight.w700,
  );
  static TextStyle textdarkPrimaryXL = const TextStyle(
    color: AppTheme.darkPrimary,
    fontSize: 38,
    fontWeight: FontWeight.w700,
  );
  static TextStyle textlightPrimaryMedium = const TextStyle(
    color: AppTheme.lightPrimary,
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );

  static TextStyle textSecondaryMedium = const TextStyle(
    color: AppTheme.lightPrimary,
    fontSize: 14,
    fontWeight: FontWeight.w700,
  );

  static TextStyle bold24Grey90 = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 24,
    color: AppTheme.darkGrey,
  );

  static TextStyle bold20Grey40 = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 20,
    color: AppTheme.normalGrey,
  );


  static TextStyle menu = const TextStyle(
    fontSize: 18,
    color: AppTheme.darkPrimary,
  );

  static TextStyle bold20Black = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 20,
    color: Colors.black,
  );

  static TextStyle bold14Grey60 = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 14,
    letterSpacing: 0.27,
    color: AppTheme.normalGrey,
  );

  static TextStyle normal14Grey40 = const TextStyle(
    fontSize: 14,
    letterSpacing: 0.27,
    color: AppTheme.normalGrey,
  );

  static TextStyle normal14Grey20 = const TextStyle(
    fontSize: 14,
    letterSpacing: 0.27,
    color: AppTheme.lightGrey,
  );

  static TextStyle bold16Black = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 16,
    letterSpacing: 0.27,
    color: Colors.black,
  );


  static TextStyle bold14Black = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 14,
    letterSpacing: 0.27,
    color: Colors.black,
  );

  static TextStyle bold14DarkBlue = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 14,
    letterSpacing: 0.27,
    color: AppTheme.primary,
  );

  static TextStyle bold14Grey20 = const TextStyle(
    fontSize: 14,
    letterSpacing: 0.27,
    color: AppTheme.lightGrey,
  );

  static TextStyle title = const TextStyle(
    color: AppTheme.primary,
    fontSize: 24,
    fontWeight: FontWeight.w700,
  );

  static TextStyle bold20DarkBlue = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 20,
    color: AppTheme.primary,
    height: 1.5,
  );

  static TextStyle bold20Primary = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 20,
    letterSpacing: 0.18,
    color: AppTheme.primary,
  );

  static TextStyle bold18Green = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 18,
    letterSpacing: 0.18,
    color: Colors.green,
  );


  static TextStyle bold14Secondary = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 14,
    letterSpacing: 0.18,
    color: colorSecondary,
  );

  static TextStyle bold16Secondary = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 16,
    letterSpacing: 0.18,
    color: colorSecondary,
  );

  static TextStyle coloredGreenSubTitle = const TextStyle(
    fontSize: 14,
    letterSpacing: 0.18,
    color: Colors.green,
  );

  static const TextStyle coloredRedTitle = TextStyle( // h6 -> title
    fontWeight: FontWeight.bold,
    fontSize: 18,
    letterSpacing: 0.18,
    color: AppTheme.colorSecondary,
  );

  static const TextStyle coloredRedTitle2 = TextStyle( // h6 -> title
    fontWeight: FontWeight.w500,
    fontSize: 14,
    color: AppTheme.colorSecondary,
  );

  static TextStyle subtitle = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 13,
    color: Colors.black,
    //line spacing
    height: 2.0,
  );

  static const TextStyle coloredSubtitle = TextStyle( // subtitle2 -> subtitle
    fontWeight: FontWeight.normal,
    fontSize: 14,
    color: Colors.black,
  );


  static const TextStyle redColoredSubtitle = TextStyle( // subtitle2 -> subtitle
    fontWeight: FontWeight.normal,
    fontSize: 13,
    color: AppTheme.colorSecondary,
  );

  static const TextStyle subtitle2 = TextStyle( // subtitle2 -> subtitle
    fontSize: 12,
    letterSpacing: -0.04,
    color: darkGrey,
  );


  static const TextStyle paragraph = TextStyle( // body1 -> body2
    fontWeight: FontWeight.w400,
    fontSize: 14,
    letterSpacing: 0.2,
    color: Colors.black,
  );


  static TextStyle caption = const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 18,
    letterSpacing: 0.2,
    color: darkGrey, // was colorAccent
  );

  static TextStyle captionGray = const TextStyle(
    fontWeight: FontWeight.normal,
    fontSize: 12,
    letterSpacing: 0.2,
    color: normalGrey, // was colorAccent
  );


  static const TextStyle captionWhite = TextStyle( // Caption -> caption
    fontWeight: FontWeight.bold,
    fontSize: 18,
    letterSpacing: 0.2,
    color: Colors.white, // was colorAccent
  );

  static const TextStyle subCaptionSecondary = TextStyle( // Caption -> caption
    fontWeight: FontWeight.w500,
    fontSize: 16,
    letterSpacing: 0.2,
    color: colorSecondary, // was colorAccent
  );

  static const TextStyle subCaption2 = TextStyle( // Caption -> caption
    fontWeight: FontWeight.w500,
    fontSize: 14,
    color: darkGrey, // was colorAccent
  );

  static const appBarTextTheme = TextTheme(

    titleLarge: TextStyle(
      color:Colors.black,
      fontSize: 20.0,
    ),
  );

  // Form Error
  static final RegExp emailValidatorRegExp = RegExp(
      r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$");

  // phone keyboards add a space after a suggested email, and Arabic keyboards can add
  // invisible direction marks; Firebase refuses both
  static final RegExp _invisibleMarks =
      RegExp(r"[\u200B-\u200F\u202A-\u202E\u2060-\u2069\uFEFF]");
  static String cleanEmail(String? value) =>
      (value ?? '').replaceAll(_invisibleMarks, '').trim();
  static bool isValidEmail(String? value) =>
      emailValidatorRegExp.hasMatch(cleanEmail(value));

  static final RegExp phoneNumberValidatorRegExp = RegExp(r"^(?:[+0]9)?[0-9]{10}$");
  static const String kEmailNullError = "Please enter your email";
  static const String kInvalidEmailError = "Please enter a valid Email";
  static const String kPassNullError = "Please enter your password";
  static const String kConfirmPassNullError = "Please confirm your password";
  static const String kShortPassError = "Password is too short";
  static const String kMatchPassError = "Passwords don't match";
  static const String kNameNullError = "Please enter your user name";
  static const String kPhoneNumberNullError = "Please enter your phone number";
  static const String kInvalidPhoneNumberError = "Please enter a valid phone number";
  static const String kAddressNullError = "Please enter your address";
  static const String kIterestsNullError = "Please enter your interests";

  static const String kNumberNullError = "Please enter a number";
  static const String kInvalidNumberError = "Please enter a valid number";

  static List countries = ["CA", "PUW", "JFK", "NYL", "LAS"];


}


