import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:minor_pay/services/ApiConfig.dart'; // ✅ Use your updated ApiConfig
import '../models/models.dart';

class NotificationService {
  // ✅ Get stored JWT token
  static Future<String?> _getToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('accessToken');
    } catch (e) {
      debugPrint('❌ Error getting token: $e');
      return null;
    }
  }

  // ✅ Get headers with authorization
  static Future<Map<String, String>> _getHeaders() async {
    final token = await _getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // ✅ UPDATED: Fetch parent notifications using ApiConfig
  static Future<List<ParentNotification>> fetchParentNotifications() async {
    try {
      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('📋 Fetching parent notifications from: $apiUrl/parent/notifications');

      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$apiUrl/parent/notifications'), // ✅ Dynamic URL
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      debugPrint('🔔 Notifications response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final String responseBody = response.body;
        debugPrint('📄 Notifications response body: $responseBody');

        if (responseBody.isEmpty || responseBody.trim() == '""' || responseBody.trim() == '"No notifications found"') {
          debugPrint('📭 No notifications found');
          return [];
        }

        try {
          final dynamic jsonData = jsonDecode(responseBody);

          if (jsonData is String) {
            debugPrint('📭 Response is string: $jsonData');
            return [];
          }

          if (jsonData is List) {
            final notifications = jsonData.map<ParentNotification>((json) {
              return ParentNotification.fromJson(json as Map<String, dynamic>);
            }).toList();

            debugPrint('✅ Loaded ${notifications.length} notifications');
            return notifications;
          }

          debugPrint('❌ Unexpected response format: ${jsonData.runtimeType}');
          return [];

        } catch (parseError) {
          debugPrint('❌ JSON parse error: $parseError');
          debugPrint('❌ Raw response: $responseBody');
          return [];
        }
      } else {
        debugPrint('❌ Failed to fetch notifications: ${response.statusCode}');
        debugPrint('❌ Response: ${response.body}');
        return [];
      }
    } catch (e) {
      debugPrint('❌ Error fetching notifications: $e');
      return [];
    }
  }

  // ✅ UPDATED: Mark notification as read
  static Future<bool> markAsRead(String notificationId) async {
    try {
      debugPrint('📝 Marking notification $notificationId as read...');

      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$apiUrl/parent/notifications/$notificationId/read'), // ✅ Dynamic URL
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        debugPrint('✅ Notification $notificationId marked as read');
        return true;
      } else {
        debugPrint('❌ Failed to mark notification as read: ${response.statusCode}');
        debugPrint('❌ Response: ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('❌ Error marking notification as read: $e');
      return false;
    }
  }

  // ✅ Mark multiple notifications as read
  static Future<int> markMultipleAsRead(List<String> notificationIds) async {
    int successCount = 0;

    for (final id in notificationIds) {
      final success = await markAsRead(id);
      if (success) successCount++;
    }

    debugPrint('✅ Marked $successCount/${notificationIds.length} notifications as read');
    return successCount;
  }

  // ✅ Get unread count
  static Future<int> getUnreadCount() async {
    final notifications = await fetchParentNotifications();
    return notifications.where((n) => !n.read).length;
  }

  // ✅ UPDATED: Create notification (for testing)
  static Future<bool> createNotification({
    required String message,
    String? action,
  }) async {
    try {
      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$apiUrl/parent/notifications'), // ✅ Dynamic URL
        headers: headers,
        body: jsonEncode({
          'message': message,
          'action': action,
        }),
      ).timeout(const Duration(seconds: 30));

      return response.statusCode == 201 || response.statusCode == 200;
    } catch (e) {
      debugPrint('❌ Error creating notification: $e');
      return false;
    }
  }

  // ✅ UPDATED: Delete notification
  static Future<bool> deleteNotification(String notificationId) async {
    try {
      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse('$apiUrl/parent/notifications/$notificationId'), // ✅ Dynamic URL
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      debugPrint('❌ Error deleting notification: $e');
      return false;
    }
  }

  // ✅ NEW: Fetch child notifications (bonus method)
  static Future<List<ChildNotification>> fetchChildNotifications() async {
    try {
      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('📋 Fetching child notifications from: $apiUrl/child/notifications');

      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$apiUrl/child/notifications'), // ✅ Dynamic URL
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      debugPrint('🔔 Child notifications response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final String responseBody = response.body;
        debugPrint('📄 Child notifications response body: $responseBody');

        if (responseBody.isEmpty) {
          debugPrint('📭 No child notifications found');
          return [];
        }

        try {
          final dynamic jsonData = jsonDecode(responseBody);

          // ✅ FIX: backend (ChildController /api/child/notifications) returns
          // a Map like { childName, notifications: [...], totalNotifications, unreadCount }
          // not a raw List — extract the "notifications" key.
          if (jsonData is Map<String, dynamic> && jsonData['notifications'] is List) {
            final notifications = (jsonData['notifications'] as List)
                .map<ChildNotification>((json) =>
                ChildNotification.fromJson(json as Map<String, dynamic>))
                .toList();

            debugPrint('✅ Loaded ${notifications.length} child notifications');
            return notifications;
          }

          // Keep handling a raw List too, in case the backend shape changes back.
          if (jsonData is List) {
            final notifications = jsonData.map<ChildNotification>((json) {
              return ChildNotification.fromJson(json as Map<String, dynamic>);
            }).toList();

            debugPrint('✅ Loaded ${notifications.length} child notifications');
            return notifications;
          }

          debugPrint('❌ Unexpected response format: ${jsonData.runtimeType}');
          return [];

        } catch (parseError) {
          debugPrint('❌ JSON parse error: $parseError');
          debugPrint('❌ Raw response: $responseBody');
          return [];
        }
      } else {
        debugPrint('❌ Failed to fetch child notifications: ${response.statusCode}');
        debugPrint('❌ Response: ${response.body}');
        return [];
      }
    } catch (e) {
      debugPrint('❌ Error fetching child notifications: $e');
      return [];
    }
  }

  // ✅ NEW: Mark child notification as read
  static Future<bool> markChildNotificationAsRead(String notificationId) async {
    try {
      debugPrint('📝 Marking child notification $notificationId as read...');

      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$apiUrl/child/notifications/$notificationId/read'), // ✅ Dynamic URL
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        debugPrint('✅ Child notification $notificationId marked as read');
        return true;
      } else {
        debugPrint('❌ Failed to mark child notification as read: ${response.statusCode}');
        debugPrint('❌ Response: ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('❌ Error marking child notification as read: $e');
      return false;
    }
  }

  // ✅ NEW: Get backend connection info for debugging
  static Future<String> getConnectionInfo() async {
    final apiUrl = await ApiConfig.apiUrl;
    return 'Connected to: ${ApiConfig.platformInfo}\nAPI URL: $apiUrl';
  }
}