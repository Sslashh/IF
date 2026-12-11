import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class UserLocation {
  final String countryCode;
  final String? city;
  final String? region;

  const UserLocation({
    required this.countryCode,
    this.city,
    this.region,
  });

  String get displayLabel {
    if (city != null && city!.isNotEmpty) return '$city, $countryCode';
    if (region != null && region!.isNotEmpty) return '$region, $countryCode';
    return countryCode;
  }

  Map<String, dynamic> toJson() => {
        'countryCode': countryCode,
        'city': city,
        'region': region,
      };

  factory UserLocation.fromJson(Map<String, dynamic> json) => UserLocation(
        countryCode: (json['countryCode'] ?? 'GLOBAL').toString(),
        city: json['city']?.toString(),
        region: json['region']?.toString(),
      );
}

class LocationService {
  static const String _prefKey = 'influence_feed_user_location_v1';

  Future<UserLocation?> loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return UserLocation.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearSaved() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKey);
  }

  Future<UserLocation?> detectAndSave() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }

    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 8),
      ),
    );

    final uri = Uri.parse(
      'https://api.bigdatacloud.net/data/reverse-geocode-client'
      '?latitude=${pos.latitude}&longitude=${pos.longitude}&localityLanguage=en',
    );
    final res = await http.get(uri).timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) return null;

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final countryCode = (data['countryCode'] ?? '').toString().toUpperCase();
    if (countryCode.isEmpty) return null;

    final city = (data['city'] ?? data['locality'] ?? '').toString().trim();
    final region = (data['principalSubdivision'] ?? '').toString().trim();

    final loc = UserLocation(
      countryCode: countryCode,
      city: city.isEmpty ? null : city,
      region: region.isEmpty ? null : region,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, jsonEncode(loc.toJson()));
    return loc;
  }
}
