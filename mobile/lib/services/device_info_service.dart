import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geolocator/geolocator.dart';
import 'package:network_info_plus/network_info_plus.dart';

class DeviceInfoService {

  // 1. Ambil Zona Waktu
  static Future<String> getTimezone() async {
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      return tzInfo.toString();
    } catch (e) {
      return 'Asia/Jakarta'; // Fallback default
    }
  }

  // 2. Ambil Koordinat GPS
  static Future<Map<String, String>?> getCurrentPosition() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }

      Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      return {
        'latitude': position.latitude.toString(),
        'longitude': position.longitude.toString()
      };
    } catch (e) {
      return null;
    }
  }

  // 3. Ambil IP Address
  static Future<String> getLocalIpAddress() async {
    try {
      final ip = await NetworkInfo().getWifiIP();
      return ip ?? 'Unknown';
    } catch (e) {
      return 'Unknown';
    }
  }

  // 4. Ambil Tipe/Merek HP
  static Future<String> getDeviceInfo() async {
    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        return 'Web Browser'; // Cegah crash pemanggilan Platform di Web
      } else if (Platform.isAndroid) {
        AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
        return '${androidInfo.brand} ${androidInfo.model}'; // Cth: samsung SM-G998B
      } else if (Platform.isIOS) {
        IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
        return '${iosInfo.name} ${iosInfo.systemVersion}'; // Cth: iPhone 13.1
      }
    } catch (e) {
      return 'Unknown Device';
    }
    return 'Unknown Device';
  }

  // 5. Deteksi Platform OS
  static String getPlatform() {
    if (kIsWeb) {
      return 'web';
    } else if (Platform.isAndroid) {
      return 'android';
    } else if (Platform.isIOS) {
      return 'ios';
    }
    return 'unknown';
  }
}