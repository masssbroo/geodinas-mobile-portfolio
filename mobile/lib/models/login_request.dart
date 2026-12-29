class LoginRequest {
  final String username;
  final String password;
  final String timezone;
  final double latitude;
  final double longitude;
  final String ipAddress;
  final String platform;
  final String deviceInfo;

  LoginRequest({
    required this.username,
    required this.password,
    required this.timezone,
    required this.latitude,
    required this.longitude,
    required this.ipAddress,
    required this.platform,
    required this.deviceInfo,
  });

  Map<String, dynamic> toJson() {
    return {
      'username': username,
      'password': password,
      'timezone': timezone,
      'latitude': latitude,
      'longitude': longitude,
      'ip_address': ipAddress,
      'platform': platform,
      'device_info': deviceInfo,
    };
  }
}
