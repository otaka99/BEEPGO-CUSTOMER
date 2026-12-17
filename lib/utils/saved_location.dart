import 'package:shared_preferences/shared_preferences.dart';

/// The customer's chosen location for "nearest routes", kept on the device so the
/// route lists remember it after leaving the screen (and when GPS is off or slow).
class SavedLocation {
  final double latitude;
  final double longitude;
  final String? label;

  const SavedLocation(this.latitude, this.longitude, this.label);

  static const _lat = 'route_location_lat';
  static const _lng = 'route_location_lng';
  static const _label = 'route_location_label';

  static Future<SavedLocation?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lat = prefs.getDouble(_lat);
      final lng = prefs.getDouble(_lng);
      if (lat == null || lng == null) return null;
      return SavedLocation(lat, lng, prefs.getString(_label));
    } catch (_) {
      return null; // storage unavailable: fall back to GPS
    }
  }

  static Future<void> save(double latitude, double longitude, String? label) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_lat, latitude);
    await prefs.setDouble(_lng, longitude);
    if (label != null && label.trim().isNotEmpty) {
      await prefs.setString(_label, label.trim());
    } else {
      await prefs.remove(_label);
    }
  }
}
