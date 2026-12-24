
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:beepgo_customer/utils/time_utils.dart';

class Tools {

  static double getScreenHeight(BuildContext context) {
    return MediaQuery
        .of(context)
        .size
        .height;
  }

  static String toLatinDigits(String input) {
    const Map<String, String> easternToWestern = {
      '٠': '0',
      '١': '1',
      '٢': '2',
      '٣': '3',
      '٤': '4',
      '٥': '5',
      '٦': '6',
      '٧': '7',
      '٨': '8',
      '٩': '9',
    };
    return input.split('').map((char) => easternToWestern[char] ?? char).join('');
  }

  static String getFormattedDateOnly(int dateTime, Locale _locale) {
    DateFormat newFormat = DateFormat("dd MMMM yyyy", _locale.languageCode);
    return toLatinDigits(newFormat.format(DateTime.fromMillisecondsSinceEpoch(dateTime)));
  }

  static Future<bool> getDonotShow() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool donotShow = (prefs.getBool('donotShow') ?? false);
    return donotShow;
  }

  static double calculateDistance(lat1, lon1, lat2, lon2){
    var p = 0.017453292519943295;
    var c = cos;
    var a = 0.5 - c((lat2 - lat1) * p)/2 +
        c(lat1 * p) * c(lat2 * p) *
            (1 - c((lon2 - lon1) * p))/2;
    return 12742 * asin(sqrt(a));
  }

  static LatLngBounds createBounds(List<LatLng> positions) {
    final southwestLat = positions.map((p) => p.latitude).reduce((value, element) => value < element ? value : element); // smallest
    final southwestLon = positions.map((p) => p.longitude).reduce((value, element) => value < element ? value : element);
    final northeastLat = positions.map((p) => p.latitude).reduce((value, element) => value > element ? value : element); // biggest
    final northeastLon = positions.map((p) => p.longitude).reduce((value, element) => value > element ? value : element);
    return LatLngBounds(
        southwest: LatLng(southwestLat, southwestLon),
        northeast: LatLng(northeastLat, northeastLon)
    );
  }

  /// Customer-facing text for a failed request: no raw "Exception: ..." chains,
  /// timeouts and lost connections get their own plain message.
  static String friendlyError(Object e, [String? localeCode]) {
    final ar = (localeCode ?? displayLocale) == 'ar';
    final raw = e.toString().replaceAll('Exception: ', '').trim();
    final low = raw.toLowerCase();
    if (low.contains('time out') || low.contains('timeout') || low.contains('timed out')) {
      return ar ? 'الخادم يستغرق وقتاً أطول من المعتاد. حاول مرة أخرى بعد قليل.' : 'The server is taking longer than usual. Please try again shortly.';
    }
    if (low.contains('socketexception') || low.contains('failed host lookup') || low.contains('connection')) {
      return ar ? 'تعذّر الاتصال. تأكد من اتصالك بالإنترنت وحاول مرة أخرى.' : 'Could not connect. Check your internet connection and try again.';
    }
    final hasArabic = RegExp(r'[؀-ۿ]').hasMatch(raw);
    if (raw.isEmpty || (ar && !hasArabic) || raw.length > 160) {
      return ar ? 'حدث خطأ غير متوقع. حاول مرة أخرى.' : 'Something went wrong. Please try again.';
    }
    return raw;
  }

  /// Address for display: drops Google plus codes ("32HV+W8Q، ") and postal codes at the end.
  static String? cleanAddress(String? address) {
    if (address == null) return null;
    var s = address.trim();
    // plus codes anywhere in the text, then postal codes, then leftover separators
    s = s.replaceAll(RegExp(r'[23456789CFGHJMPQRVWX]{4,8}\+[23456789CFGHJMPQRVWX]{2,3}'), '');
    s = s.replaceAll(RegExp(r'\b\d{5,7}\b'), '');
    s = s.replaceAll(RegExp(r'(\s*[،,]\s*)+'), '، ');
    s = s.replaceAll(RegExp(r'^[،,\s]+|[،,\s]+$'), '');
    return s.isEmpty ? null : s;
  }

  /// Display language for helpers that have no BuildContext (kept in sync by MainApp).
  static String displayLocale = 'ar';

  /// Any "HH:mm[:ss]" — alone or after a date — as a 12-hour time ("4:50 م" / "4:50 PM").
  /// Text that is already 12-hour is returned unchanged.
  static String to12h(dynamic value, [String? localeCode]) {
    if (value == null) return '';
    // no "~" approximation marks: every time shown in the app is already an estimate
    final s = value.toString().replaceAll('~', '').trim();
    if (s.isEmpty) return '';
    if (RegExp(r'\d\s*(AM|PM|am|pm|ص|م)(?!\S)').hasMatch(s)) return s;
    final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(s);
    if (m == null) return s;
    final prefix = s.substring(0, m.start).trim();
    final t = formatTimeLocalized('${m.group(1)}:${m.group(2)}', localeCode ?? displayLocale);
    return prefix.isEmpty ? t : '$prefix $t';
  }

  static String formatEstimatedTime(dynamic timeValue) {
    if (timeValue == null) return "";
    // shown without a "~" mark: all trip times are estimates already
    return to12h(timeValue);
  }

  static String formatTimeLocalized(dynamic timeValue, String localeCode) {
    if (timeValue == null) return "";
    
    int hours = 0;
    int minutes = 0;

    final parsedEgypt = TimeUtils.parseBackendEgyptTime(timeValue);
    if (parsedEgypt != null) {
      hours = parsedEgypt.hour;
      minutes = parsedEgypt.minute;
    } else if (timeValue is DateTime) {
      hours = timeValue.hour;
      minutes = timeValue.minute;
    } else {
      String s = timeValue.toString().trim();
      if (s.isEmpty) return "";
      
      bool isPm = s.toUpperCase().contains("PM");
      bool isAm = s.toUpperCase().contains("AM");
      
      String cleanTime = s.replaceAll(RegExp(r'[a-zA-Z\s]'), '');
      var parts = cleanTime.split(':');
      if (parts.length >= 2) {
        hours = int.tryParse(parts[0]) ?? 0;
        minutes = int.tryParse(parts[1]) ?? 0;
        
        if (isPm && hours < 12) {
          hours += 12;
        } else if (isAm && hours == 12) {
          hours = 0;
        }
      } else {
        return toLatinDigits(s);
      }
    }
    
    int displayHours = hours % 12;
    if (displayHours == 0) {
      displayHours = 12;
    }
    
    String amPm;
    if (localeCode == 'ar') {
      amPm = (hours >= 12) ? 'م' : 'ص';
    } else {
      amPm = (hours >= 12) ? 'PM' : 'AM';
    }
    
    String minuteStr = minutes < 10 ? '0$minutes' : '$minutes';
    return toLatinDigits("$displayHours:$minuteStr $amPm");
  }

  static String? formatPrice(dynamic first, [dynamic second, String? namedLocale]) {
    dynamic priceVal;
    String activeLocale = 'en';

    if (second is String) {
      priceVal = first;
      activeLocale = second;
    } else if (second is num) {
      priceVal = second;
      activeLocale = namedLocale ?? 'en';
    } else {
      if (first is num) {
        priceVal = first;
      } else {
        priceVal = null;
      }
      activeLocale = namedLocale ?? 'en';
    }

    if (priceVal == null) {
      return null;
    }

    double? price;
    if (priceVal is num) {
      price = priceVal.toDouble();
    } else {
      price = double.tryParse(priceVal.toString());
    }

    if (price == null) {
      return null;
    }

    // thousands separators (8,948,995.62); small amounts unchanged (80.00)
    final String formattedValue = NumberFormat('#,##0.00', 'en').format(price);
    if (activeLocale == 'ar') {
      return toLatinDigits("$formattedValue جنيه");
    } else {
      return toLatinDigits("EGP $formattedValue");
    }
  }

  static double? parseLatLng(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static int? parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static double? parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static bool parseBool(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value.toString().toLowerCase();
    return text == 'true' || text == '1' || text == 'yes';
  }

  static const Map<String, String> _arabicPlaceMap = {
    'giza': 'الجيزة',
    'cairo': 'القاهرة',
    'al haram': 'الهرم',
    'el haram': 'الهرم',
    'haram': 'الهرم',
    'king faisal st': 'شارع فيصل',
    'faisal st': 'شارع فيصل',
    'faisal': 'فيصل',
    'boulaq al dakrour': 'بولاق الدكرور',
    'bulaq al dakrour': 'بولاق الدكرور',
    'kafr nassar': 'كفر نصار',
    'kafr tohormos': 'كفر طهرمس',
    'khatem el-morsaleen': 'خاتم المرسلين',
    'al omraneyah': 'العمرانية',
    'el omraniya': 'العمرانية',
    'dokki': 'الدقي',
    'mohandessin': 'المهندسين',
    'agouza': 'العجوزة',
    '6th of october': '6 أكتوبر',
    'sheikh zayed': 'الشيخ زايد',
    'nasr city': 'مدينة نصر',
    'maadi': 'المعادي',
    'heliopolis': 'مصر الجديدة',
    'new cairo': 'التجمع',
    'fifth settlement': 'التجمع الخامس',
  };

  static String formatDisplayAddress(String? address, BuildContext context) {
    final String localeCode = Localizations.localeOf(context).languageCode;
    return AddressDisplayFormatter.short(address, localeCode: localeCode);
  }

  static AddressUiModel buildAddressUi({
    required String? name,
    required String? address,
    required BuildContext context,
  }) {
    final String cleanName = (name ?? '').trim();
    final String rawAddress = (address ?? '').trim();

    // 1. Determine Title
    String title = cleanName;
    if (title.isEmpty) {
      if (rawAddress.isNotEmpty) {
        final parts = rawAddress.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        if (parts.isNotEmpty) {
          title = parts.first;
        }
      }
    }
    if (title.isEmpty) {
      title = Localizations.localeOf(context).languageCode == 'ar' ? 'محطة' : 'Station';
    }

    // 2. Determine Subtitle (formatted display address)
    String subtitle = '';
    if (rawAddress.isNotEmpty) {
      subtitle = formatDisplayAddress(rawAddress, context);
    }
    if (subtitle.isEmpty) {
      subtitle = Localizations.localeOf(context).languageCode == 'ar' ? 'الجيزة' : 'Giza';
    }

    // 3. Compact Address
    String compactAddress = '$title, $subtitle';
    if (Localizations.localeOf(context).languageCode == 'ar') {
      compactAddress = '$title، $subtitle';
    }

    return AddressUiModel(
      title: title,
      subtitle: subtitle,
      compactAddress: compactAddress,
      fullAddress: rawAddress,
    );
  }

  static String formatNumber(dynamic value, BuildContext context) {
    if (value == null) return "";
    
    String text = "";
    if (value is int) {
      text = value.toString();
    } else if (value is double) {
      if (value.truncateToDouble() == value) {
        text = value.toInt().toString();
      } else {
        String str = value.toString();
        if (str.contains('.')) {
          var parts = str.split('.');
          if (parts[1].length > 2) {
            str = value.toStringAsFixed(2);
          }
        }
        if (str.contains('.')) {
          while (str.endsWith('0')) {
            str = str.substring(0, str.length - 1);
          }
          if (str.endsWith('.')) {
            str = str.substring(0, str.length - 1);
          }
        }
        text = str;
      }
    } else {
      text = value.toString();
    }
    
    return toLatinDigits(text);
  }
}

class AddressDisplayFormatter {
  static String short(String? address, {required String localeCode}) {
    if (address == null || address.isEmpty) return '';

    final bool isArabic = localeCode == 'ar';

    // Split by comma
    List<String> parts = address.split(',').map((e) => e.trim()).toList();
    List<String> cleanedParts = [];

    for (var part in parts) {
      if (part.isEmpty) continue;

      // Remove leading numbers followed by space (e.g. "26 King Faisal St" -> "King Faisal St")
      part = part.replaceFirst(RegExp(r'^\d+\s+'), '');

      // Discard postal codes (numbers >= 4 digits)
      if (RegExp(r'^\d{4,}$').hasMatch(part)) {
        continue;
      }

      // Discard country names
      final lowerPart = part.toLowerCase();
      if (lowerPart == 'egypt' || lowerPart == 'جمهورية مصر العربية' || lowerPart == 'مصر') {
        continue;
      }

      // Clean redundant words
      String cleaned = part;
      if (isArabic) {
        cleaned = cleaned
            .replaceAll(RegExp(r'\bجمهورية مصر العربية\b', caseSensitive: false), '')
            .replaceAll(RegExp(r'\bمصر\b', caseSensitive: false), '')
            .replaceAll(RegExp(r'\bمحافظة\b', caseSensitive: false), '')
            .trim();
      } else {
        cleaned = cleaned
            .replaceAll(RegExp(r'\begypt governorate\b', caseSensitive: false), '')
            .replaceAll(RegExp(r'\bgovernorate\b', caseSensitive: false), '')
            .replaceAll(RegExp(r'\begypt\b', caseSensitive: false), '')
            .trim();
      }

      if (cleaned.isEmpty) continue;

      // Filter out POI details like plaza, flat, tower if address has 4+ parts
      if (parts.length >= 4) {
        final lowerClean = cleaned.toLowerCase();
        final venueKeywords = [
          'building', 'plaza', 'floor', 'flat', 'apartments', 'mall', 'tower',
          'مبنى', 'شقة', 'برج', 'عمارة', 'بلازا', 'مول', 'دكان', 'محل', 'فيلا'
        ];
        bool isVenue = false;
        for (var vk in venueKeywords) {
          if (lowerClean.contains(vk)) {
            isVenue = true;
            break;
          }
        }
        if (isVenue) continue;
      }

      // Map common terms/names
      if (isArabic) {
        String mapped = cleaned;
        final cleanLower = cleaned.toLowerCase();
        if (Tools._arabicPlaceMap.containsKey(cleanLower)) {
          mapped = Tools._arabicPlaceMap[cleanLower]!;
        } else {
          for (var entry in Tools._arabicPlaceMap.entries) {
            final reg = RegExp(r'\b' + RegExp.escape(entry.key) + r'\b', caseSensitive: false);
            if (reg.hasMatch(mapped)) {
              mapped = mapped.replaceAll(reg, entry.value);
            }
          }
        }
        // Explicitly map "ش فيصل" to "شارع فيصل"
        if (mapped == 'ش فيصل') {
          mapped = 'شارع فيصل';
        }
        cleanedParts.add(mapped);
      } else {
        String mapped = cleaned;
        mapped = mapped.replaceAll(RegExp(r'\bking faisal st\b', caseSensitive: false), 'Faisal St');
        cleanedParts.add(mapped);
      }
    }

    if (cleanedParts.isEmpty) return address;

    // Apply heuristic for long addresses
    if (cleanedParts.length > 3) {
      final firstPart = cleanedParts.first.toLowerCase();
      final streetKeywords = [
        'st', 'street', 'rd', 'road', 'ave', 'avenue', 'lane', 'ln',
        'court', 'ct', 'boulevard', 'blvd', 'way', 'شارع', 'طريق', 'ميدان', 'ش'
      ];
      bool hasStreetKeyword = false;
      for (var kw in streetKeywords) {
        if (isArabic) {
          if (firstPart.contains(kw)) {
            hasStreetKeyword = true;
            break;
          }
        } else {
          if (RegExp(r'\b' + RegExp.escape(kw) + r'\b').hasMatch(firstPart)) {
            hasStreetKeyword = true;
            break;
          }
        }
      }

      if (!hasStreetKeyword) {
        cleanedParts.removeAt(0);
      }
    }

    final separator = isArabic ? '، ' : ', ';
    return cleanedParts.join(separator);
  }
}

class AddressUiModel {
  final String title;
  final String subtitle;
  final String compactAddress;
  final String fullAddress;

  AddressUiModel({
    required this.title,
    required this.subtitle,
    required this.compactAddress,
    required this.fullAddress,
  });
}

class SelectedPlaceDisplayNameResolver {
  static String resolve(dynamic placemark) {
    if (placemark == null) return '';
    try {
      final name = placemark.name?.toString().trim() ?? '';
      final subLocality = placemark.subLocality?.toString().trim() ?? '';
      final thoroughfare = placemark.thoroughfare?.toString().trim() ?? '';
      final street = placemark.street?.toString().trim() ?? '';
      final locality = placemark.locality?.toString().trim() ?? '';
      final subAdministrativeArea = placemark.subAdministrativeArea?.toString().trim() ?? '';
      final administrativeArea = placemark.administrativeArea?.toString().trim() ?? '';

      bool isUsefulName(String n) {
        if (n.isEmpty) return false;
        if (RegExp(r'^\d+$').hasMatch(n)) return false;
        if (n.toLowerCase() == street.toLowerCase()) return false;
        if (n.toLowerCase() == thoroughfare.toLowerCase()) return false;
        if (n.toLowerCase() == locality.toLowerCase()) return false;
        if (n.toLowerCase() == administrativeArea.toLowerCase()) return false;
        return true;
      }

      if (isUsefulName(name)) {
        return name;
      }
      if (subLocality.isNotEmpty && !RegExp(r'^\d+$').hasMatch(subLocality)) {
        return subLocality;
      }
      if (thoroughfare.isNotEmpty) {
        if (subLocality.isNotEmpty) {
          return "$thoroughfare, $subLocality";
        }
        return thoroughfare;
      }
      if (street.isNotEmpty && !RegExp(r'^\d+$').hasMatch(street)) {
        return street;
      }
      if (locality.isNotEmpty) {
        return locality;
      }
      if (subAdministrativeArea.isNotEmpty) {
        return subAdministrativeArea;
      }
      if (administrativeArea.isNotEmpty) {
        return administrativeArea;
      }
    } catch (_) {}
    return '';
  }
}
