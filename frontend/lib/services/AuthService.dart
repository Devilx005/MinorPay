import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer' as developer;
import 'package:minor_pay/services/ApiConfig.dart'; // Your updated ApiConfig with async URLs

class AuthService {
  // Singleton pattern for easy access
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  // Use async getters for URLs now
  Future<String> get baseUrl async => await ApiConfig.baseUrl;
  Future<String> get apiUrl async => await ApiConfig.apiUrl;
  Future<String> get authUrl async => await ApiConfig.authUrl;
  Future<String> get parentUrl async => await ApiConfig.parentUrl;
  Future<String> get childUrl async => await ApiConfig.childUrl;
  Future<String> get transactionUrl async => await ApiConfig.transactionUrl;
  Future<String> get notificationUrl async => await ApiConfig.notificationUrl;
  String get platformInfo => ApiConfig.platformInfo;

  void printConfig() {
    ApiConfig.printDebugInfo();
  }

  Future<String?> getAccessToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('accessToken');
    } catch (e) {
      developer.log('❌ Error getting access token: $e', name: 'AuthService');
      return null;
    }
  }

  Future<String?> getRefreshToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('refreshToken');
    } catch (e) {
      developer.log('❌ Error getting refresh token: $e', name: 'AuthService');
      return null;
    }
  }

  Future<bool> isAuthenticated() async {
    final token = await getAccessToken();
    return token != null && token.isNotEmpty;
  }

  Future<String?> getUserRole() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('role');
    } catch (e) {
      developer.log('❌ Error getting user role: $e', name: 'AuthService');
      return null;
    }
  }

  Future<Map<String, dynamic>?> getUserInfo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return {
        'id': prefs.getString('userId'),
        'name': prefs.getString('userName'),
        'username': prefs.getString('username'),
        'email': prefs.getString('userEmail'),
        'role': prefs.getString('role'),
        'balance': prefs.getDouble('userBalance'),
      };
    } catch (e) {
      developer.log('❌ Error getting user info: $e', name: 'AuthService');
      return null;
    }
  }

  Future<bool> refreshToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedRefreshToken = prefs.getString('refreshToken');

      if (storedRefreshToken == null) {
        developer.log('No refresh token available', name: 'AuthService');
        return false;
      }

      final url = await authUrl;
      developer.log('🔄 Refreshing token using: $url/refresh', name: 'AuthService');

      final response = await http.post(
        Uri.parse('$url/refresh'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'refreshToken': storedRefreshToken}),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        final newAccessToken = body['accessToken'] as String?;
        final newRefreshToken = body['refreshToken'] as String?;

        if (newAccessToken != null) {
          await prefs.setString('accessToken', newAccessToken);
          if (newRefreshToken != null) {
            await prefs.setString('refreshToken', newRefreshToken);
          }
          developer.log('✅ Access token refreshed successfully', name: 'AuthService');
          return true;
        }
      }

      developer.log('❌ Failed to refresh access token: ${response.statusCode}', name: 'AuthService');
      return false;
    } catch (e) {
      developer.log('❌ Error refreshing token: $e', name: 'AuthService');
      return false;
    }
  }

  Future<http.Response> authenticatedRequest(
      String method,
      String endpoint, {
        Map<String, String>? headers,
        Object? body,
      }) async {
    final base = await baseUrl;
    final fullUrl = endpoint.startsWith('http') ? endpoint : '$base$endpoint';
    developer.log('🌐 Platform: $platformInfo', name: 'AuthService');
    developer.log('🔗 Request URL: $fullUrl', name: 'AuthService');

    final prefs = await SharedPreferences.getInstance();
    String? accessToken = prefs.getString('accessToken');

    Map<String, String> requestHeaders = {
      'Content-Type': 'application/json',
      if (accessToken != null) 'Authorization': 'Bearer $accessToken',
      ...?headers,
    };

    final url = Uri.parse(fullUrl);

    late http.Response response;

    try {
      final requestBody = body != null
          ? (body is String ? body : json.encode(body))
          : null;

      switch (method.toUpperCase()) {
        case 'POST':
          response = await http.post(url, headers: requestHeaders, body: requestBody)
              .timeout(const Duration(seconds: 30));
          break;
        case 'PUT':
          response = await http.put(url, headers: requestHeaders, body: requestBody)
              .timeout(const Duration(seconds: 30));
          break;
        case 'DELETE':
          response = await http.delete(url, headers: requestHeaders)
              .timeout(const Duration(seconds: 30));
          break;
        case 'GET':
        default:
          response = await http.get(url, headers: requestHeaders)
              .timeout(const Duration(seconds: 30));
      }

      developer.log('📡 Response: ${response.statusCode} for $method $endpoint', name: 'AuthService');

      if (response.statusCode == 401 || response.statusCode == 403) {
        developer.log('🔐 Access denied (${response.statusCode}). Attempting token refresh.', name: 'AuthService');

        if (await refreshToken()) {
          accessToken = prefs.getString('accessToken');
          if (accessToken == null) {
            throw SessionExpiredException('Failed to retrieve new access token.');
          }

          requestHeaders['Authorization'] = 'Bearer $accessToken';

          switch (method.toUpperCase()) {
            case 'POST':
              response = await http.post(url, headers: requestHeaders, body: requestBody)
                  .timeout(const Duration(seconds: 30));
              break;
            case 'PUT':
              response = await http.put(url, headers: requestHeaders, body: requestBody)
                  .timeout(const Duration(seconds: 30));
              break;
            case 'DELETE':
              response = await http.delete(url, headers: requestHeaders)
                  .timeout(const Duration(seconds: 30));
              break;
            case 'GET':
            default:
              response = await http.get(url, headers: requestHeaders)
                  .timeout(const Duration(seconds: 30));
          }

          developer.log('🔄 Retry after refresh: ${response.statusCode}', name: 'AuthService');

          if (response.statusCode == 401 || response.statusCode == 403) {
            throw SessionExpiredException('Session expired. Please log in again.');
          }
        } else {
          throw SessionExpiredException('Session expired. Please log in again.');
        }
      }

      return response;
    } catch (e) {
      developer.log('❌ Request failed: $e', name: 'AuthService');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> login(String username, String password) async {
    try {
      developer.log('🔐 Attempting login for: $username', name: 'AuthService');
      final url = await authUrl;
      developer.log('🔗 Login endpoint: $url/login', name: 'AuthService');

      final response = await http.post(
        Uri.parse('$url/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'password': password,
        }),
      ).timeout(const Duration(seconds: 30));

      developer.log('📊 Login response: ${response.statusCode}', name: 'AuthService');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        final prefs = await SharedPreferences.getInstance();
        if (data['accessToken'] != null) {
          await prefs.setString('accessToken', data['accessToken']);
        }
        if (data['refreshToken'] != null) {
          await prefs.setString('refreshToken', data['refreshToken']);
        }

        if (data['user'] != null) {
          final user = data['user'];
          await prefs.setString('role', user['role'] ?? '');
          await prefs.setString('userId', user['id']?.toString() ?? '');
          await prefs.setString('userName', user['name']?.toString() ?? '');
          await prefs.setString('userEmail', user['email']?.toString() ?? '');
          await prefs.setString('username', user['username']?.toString() ?? '');

          if (user['balance'] != null) {
            await prefs.setDouble('userBalance', (user['balance'] as num).toDouble());
          }
        }

        developer.log('✅ Login successful', name: 'AuthService');
        return {'success': true, 'data': data};
      } else {
        final errorData = jsonDecode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'Login failed'
        };
      }
    } catch (e) {
      developer.log('❌ Login error: $e', name: 'AuthService');
      final base = await baseUrl;
      return {
        'success': false,
        'message': 'Network error: Backend not reachable at $base'
      };
    }
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String username,
    required String email,
    required String password,
    required String role,
  }) async {
    try {
      developer.log('📝 Attempting registration for: $username', name: 'AuthService');
      final url = await authUrl;

      final response = await http.post(
        Uri.parse('$url/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'username': username,
          'email': email,
          'password': password,
          'role': role,
        }),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'message': 'Registration successful'};
      } else {
        final errorData = jsonDecode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'Registration failed'
        };
      }
    } catch (e) {
      developer.log('❌ Registration error: $e', name: 'AuthService');
      final base = await baseUrl;
      return {
        'success': false,
        'message': 'Network error: Backend not reachable at $base'
      };
    }
  }

  Future<Map<String, dynamic>> forgotPassword(String email) async {
    try {
      developer.log('📧 Requesting password reset for: $email', name: 'AuthService');
      final url = await authUrl;

      final response = await http.post(
        Uri.parse('$url/forgot-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email}),
      ).timeout(const Duration(seconds: 30));

      developer.log('📊 Forgot password response: ${response.statusCode}', name: 'AuthService');

      if (response.statusCode == 200) {
        return {'success': true, 'message': 'Password reset email sent successfully'};
      } else {
        final errorData = jsonDecode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'Failed to send reset email'
        };
      }
    } catch (e) {
      developer.log('❌ Forgot password error: $e', name: 'AuthService');
      final base = await baseUrl;
      return {
        'success': false,
        'message': 'Network error: Backend not reachable at $base'
      };
    }
  }

  Future<void> logout() async {
    try {
      final accessToken = await getAccessToken();
      if (accessToken != null) {
        final url = await authUrl;
        try {
          await http.post(
            Uri.parse('$url/logout'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          ).timeout(const Duration(seconds: 10));
        } catch (e) {
          developer.log('⚠️ Server logout failed: $e', name: 'AuthService');
        }
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      developer.log('🚪 User logged out and tokens cleared.', name: 'AuthService');
    } catch (e) {
      developer.log('❌ Logout error: $e', name: 'AuthService');
    }
  }

  Future<bool> testConnection() async {
    try {
      final base = await baseUrl;
      developer.log('🧪 Testing connection to: $base', name: 'AuthService');

      final testEndpoints = [
        '$base/actuator/health',
        '$base/api/auth/test',
        '$base',
      ];

      for (String endpoint in testEndpoints) {
        try {
          developer.log('🧪 Testing endpoint: $endpoint', name: 'AuthService');

          final response = await http.get(
            Uri.parse(endpoint),
            headers: {'Content-Type': 'application/json'},
          ).timeout(const Duration(seconds: 8));

          developer.log('📡 Test response: ${response.statusCode} for $endpoint', name: 'AuthService');

          if (response.statusCode == 200) {
            developer.log('✅ Connection test successful via: $endpoint', name: 'AuthService');
            return true;
          }
        } catch (e) {
          developer.log('❌ Test failed for $endpoint: $e', name: 'AuthService');
        }
      }

      developer.log('❌ All connection tests failed', name: 'AuthService');
      return false;
    } catch (e) {
      developer.log('❌ Connection test error: $e', name: 'AuthService');
      return false;
    }
  }

  Future<void> printAuthState() async {
    developer.log('🔍 AUTH STATE DEBUG:', name: 'AuthService');
    ApiConfig.printDebugInfo();
    developer.log('Has Access Token: ${await getAccessToken() != null}', name: 'AuthService');
    developer.log('Has Refresh Token: ${await getRefreshToken() != null}', name: 'AuthService');
    developer.log('Is Authenticated: ${await isAuthenticated()}', name: 'AuthService');
    final userInfo = await getUserInfo();
    developer.log('User Info: $userInfo', name: 'AuthService');
  }
}

class SessionExpiredException implements Exception {
  final String message;
  SessionExpiredException(this.message);
  @override
  String toString() => message;
}
