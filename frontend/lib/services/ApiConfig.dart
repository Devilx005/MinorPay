import 'dart:io';
import 'package:flutter/foundation.dart';

class ApiConfig {
  // 🎛️ SMART TOGGLE: Switch between local dev and live production
  static const bool USE_PRODUCTION = true; // 👈 Change this to switch environments

  static Future<String> get baseUrl async {
    if (USE_PRODUCTION) {
      // 🚀 LIVE PRODUCTION - Your Render backend
      debugPrint('🌍 PRODUCTION MODE - Using live Render backend');
      return 'https://minorpay.onrender.com';
    }

    // 🛠️ LOCAL DEVELOPMENT - Your localhost backend
    if (kIsWeb) {
      debugPrint('🌐 DEV MODE - Web Browser - Using localhost:8081');
      return 'http://localhost:8081';
    } else if (Platform.isAndroid) {
      debugPrint('📱 DEV MODE - Android Device - Using localhost:8081');
      return 'http://localhost:8081';
    } else if (Platform.isIOS) {
      debugPrint('🍎 DEV MODE - iOS - Using localhost:8081');
      return 'http://localhost:8081';
    } else if (Platform.isWindows) {
      debugPrint('🖥️ DEV MODE - Windows Desktop - Using localhost:8081');
      return 'http://localhost:8081';
    } else if (Platform.isMacOS) {
      debugPrint('🍎 DEV MODE - macOS Desktop - Using localhost:8081');
      return 'http://localhost:8081';
    } else if (Platform.isLinux) {
      debugPrint('🐧 DEV MODE - Linux Desktop - Using localhost:8081');
      return 'http://localhost:8081';
    } else {
      debugPrint('❓ DEV MODE - Unknown Platform - Using localhost:8081');
      return 'http://localhost:8081';
    }
  }

  static Future<String> get apiUrl async {
    final base = await baseUrl;
    return '$base/api';
  }

  static Future<String> get authUrl async {
    final url = await apiUrl;
    return '$url/auth';
  }

  static Future<String> get parentUrl async {
    final url = await apiUrl;
    return '$url/parent';
  }

  static Future<String> get childUrl async {
    final url = await apiUrl;
    return '$url/child';
  }

  static Future<String> get transactionUrl async {
    final url = await apiUrl;
    return '$url/transactions';
  }

  static Future<String> get notificationUrl async {
    final url = await apiUrl;
    return '$url/notifications';
  }

  static String get platformInfo {
    if (kIsWeb) return 'Web Browser';
    if (Platform.isAndroid) return 'Android Device';
    if (Platform.isIOS) return 'iOS';
    if (Platform.isWindows) return 'Windows Desktop';
    if (Platform.isMacOS) return 'macOS Desktop';
    if (Platform.isLinux) return 'Linux Desktop';
    return 'Unknown Platform';
  }

  static Future<void> printDebugInfo() async {
    debugPrint('🔧 ===== MINORPAY API CONFIG =====');
    debugPrint('🌐 Platform: $platformInfo');
    debugPrint('⚙️ Environment: ${USE_PRODUCTION ? "PRODUCTION 🚀" : "DEVELOPMENT 🛠️"}');
    debugPrint('🔗 Base URL: ${await baseUrl}');
    debugPrint('📡 API URL: ${await apiUrl}');
    debugPrint('🔐 Auth URL: ${await authUrl}');
    debugPrint('===============================');
  }

  // 🎯 Quick environment switchers
  static String get currentEnvironment => USE_PRODUCTION ? "PRODUCTION" : "DEVELOPMENT";
  static String get currentBackend => USE_PRODUCTION
      ? "Render (Live)"
      : "Localhost (Dev)";
}
