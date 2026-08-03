import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import '../../models/models.dart';
import 'dart:convert';
import 'package:minor_pay/services/ApiConfig.dart'; // ✅ UPDATED: Use ApiConfig instead of AuthService

class ChildNotifications extends StatefulWidget {
  final List<ChildNotification> notifications;
  final String userId;
  final VoidCallback? onRefresh;
  final Function(List<ChildNotification>)? onNotificationUpdate;

  const ChildNotifications({
    Key? key,
    required this.notifications,
    required this.userId,
    this.onRefresh,
    this.onNotificationUpdate,
  }) : super(key: key);

  @override
  State<ChildNotifications> createState() => _ChildNotificationsState();
}

class _ChildNotificationsState extends State<ChildNotifications> {
  String? expandedId;
  String filter = 'all';
  late List<ChildNotification> localNotifications;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initializeNotifications();
  }

  @override
  void didUpdateWidget(ChildNotifications oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.notifications != widget.notifications && oldWidget.userId == widget.userId) {
      _initializeNotifications();
    }
  }

  // ✅ Get stored JWT token
  Future<String?> _getStoredToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      return token;
    } catch (e) {
      debugPrint('❌ Error getting token: $e');
      return null;
    }
  }

  // ✅ Initialize notifications with proper type handling
  void _initializeNotifications() async {
    try {
      final storedNotifications = await _loadNotificationsFromStorage();
      final storedReadStates = <String, bool>{};

      if (storedNotifications != null) {
        for (final stored in storedNotifications) {
          if (stored['id'] != null) {
            storedReadStates[stored['id']] = stored['read'] ?? false;
          }
        }
      }

      localNotifications = widget.notifications.map((n) {
        return ChildNotification(
          id: n.id,
          message: n.message,
          timestamp: n.timestamp,
          read: storedReadStates[n.id] ?? n.read,
        );
      }).toList();

      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }

    } catch (e) {
      debugPrint('❌ Error initializing notifications: $e');
      localNotifications = widget.notifications.map((n) => ChildNotification(
        id: n.id,
        message: n.message,
        timestamp: n.timestamp,
        read: n.read,
      )).toList();

      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    }
  }

  Future<List<Map<String, dynamic>>?> _loadNotificationsFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storageKey = 'childNotifications_${widget.userId}';
      final stored = prefs.getString(storageKey);

      if (stored != null) {
        final List<dynamic> notifications = jsonDecode(stored);
        return notifications.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      debugPrint('❌ Error loading notifications from storage: $e');
    }
    return null;
  }

  Future<void> _saveNotificationsToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storageKey = 'childNotifications_${widget.userId}';

      final notificationsToStore = localNotifications.map((n) => {
        'id': n.id,
        'message': n.message,
        'timestamp': n.timestamp,
        'read': n.read,
      }).toList();

      await prefs.setString(storageKey, jsonEncode(notificationsToStore));
      debugPrint('✅ Saved ${notificationsToStore.length} notifications to storage');

    } catch (e) {
      debugPrint('❌ Error saving notifications to storage: $e');
    }
  }

  // ✅ UPDATED: Mark as read with backend sync using ApiConfig
  Future<void> markAsRead(ChildNotification notification) async {
    if (notification.read) return;

    try {
      final token = await _getStoredToken();
      if (token == null) {
        debugPrint('❌ No token available for marking child notification as read');
        // Fallback: Still update locally if no token
        setState(() {
          notification.read = true;
          final index = localNotifications.indexWhere((n) => n.id == notification.id);
          if (index != -1) {
            localNotifications[index].read = true;
          }
        });
        await _saveNotificationsToStorage();
        return;
      }

      // ✅ UPDATED: Use ApiConfig for dynamic URLs
      final notificationUrl = await ApiConfig.notificationUrl;
      debugPrint('📝 Marking child notification ${notification.id} as read...');
      debugPrint('🔗 Using endpoint: $notificationUrl/mark-read/${notification.id}');

      final response = await http.post(
        Uri.parse('$notificationUrl/mark-read/${notification.id}'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        debugPrint('✅ Child notification ${notification.id} marked as read in backend');

        setState(() {
          notification.read = true;
          final index = localNotifications.indexWhere((n) => n.id == notification.id);
          if (index != -1) {
            localNotifications[index].read = true;
          }
        });

        await _saveNotificationsToStorage();

        if (widget.onNotificationUpdate != null) {
          widget.onNotificationUpdate!(List.from(localNotifications));
        }

      } else {
        debugPrint('❌ Failed to mark child notification as read: ${response.statusCode}');
        debugPrint('❌ Response: ${response.body}');

        // Fallback: Update locally even if backend fails
        setState(() {
          notification.read = true;
          final index = localNotifications.indexWhere((n) => n.id == notification.id);
          if (index != -1) {
            localNotifications[index].read = true;
          }
        });
        await _saveNotificationsToStorage();
      }

    } catch (e) {
      debugPrint('❌ Error marking child notification as read: $e');

      // Fallback: Update locally even if network fails
      setState(() {
        notification.read = true;
        final index = localNotifications.indexWhere((n) => n.id == notification.id);
        if (index != -1) {
          localNotifications[index].read = true;
        }
      });
      await _saveNotificationsToStorage();
    }
  }

  // ✅ UPDATED: Mark all as read with backend sync using ApiConfig
  Future<void> markAllAsRead() async {
    final unreadNotifications = localNotifications.where((n) => !n.read).toList();
    if (unreadNotifications.isEmpty) return;

    try {
      final token = await _getStoredToken();
      if (token == null) {
        debugPrint('❌ No token available for marking all child notifications as read');
        setState(() {
          for (var notification in localNotifications) {
            notification.read = true;
          }
        });
        await _saveNotificationsToStorage();
        return;
      }

      debugPrint('📝 Marking ${unreadNotifications.length} child notifications as read...');

      // ✅ UPDATED: Use ApiConfig for dynamic URLs
      final notificationUrl = await ApiConfig.notificationUrl;

      for (final notification in unreadNotifications) {
        try {
          final response = await http.post(
            Uri.parse('$notificationUrl/mark-read/${notification.id}'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          ).timeout(const Duration(seconds: 20));

          if (response.statusCode == 200) {
            debugPrint('✅ Child notification ${notification.id} marked as read');
            notification.read = true;
          } else {
            debugPrint('❌ Failed to mark child notification ${notification.id} as read: ${response.statusCode}');
            notification.read = true; // Fallback
          }
        } catch (e) {
          debugPrint('❌ Error marking child notification ${notification.id}: $e');
          notification.read = true; // Fallback
        }
      }

      setState(() {});
      await _saveNotificationsToStorage();

      if (widget.onNotificationUpdate != null) {
        widget.onNotificationUpdate!(List.from(localNotifications));
      }

    } catch (e) {
      debugPrint('❌ Error marking all child notifications as read: $e');
      setState(() {
        for (var notification in localNotifications) {
          notification.read = true;
        }
      });
      await _saveNotificationsToStorage();
    }
  }

  List<ChildNotification> get filteredNotifications {
    if (!_isInitialized) return [];

    switch (filter) {
      case 'unread':
        return localNotifications.where((n) => !n.read).toList();
      case 'payments':
        return localNotifications.where((n) {
          final text = n.message.toLowerCase();
          return text.contains('money') || text.contains('₹') ||
              text.contains('approved') || text.contains('rejected');
        }).toList();
      default:
        return localNotifications;
    }
  }

  String _formatDate(String? timestamp) {
    if (timestamp == null) return '';
    try {
      final date = DateTime.parse(timestamp);
      final now = DateTime.now();
      final diff = now.difference(date);

      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays == 1) return 'Yesterday';
      if (diff.inDays < 7) return '${diff.inDays} days ago';

      return '${date.month}/${date.day}/${date.year}';
    } catch (e) {
      return '';
    }
  }

  Map<String, dynamic> _getNotificationStyle(String message) {
    final text = message.toLowerCase();
    if (text.contains('money') || text.contains('₹') || text.contains('received')) {
      return {'icon': '💰', 'color': const Color(0xFF10b981), 'category': 'Payment'};
    }
    if (text.contains('approved') || text.contains('accepted')) {
      return {'icon': '✅', 'color': const Color(0xFF10b981), 'category': 'Approved'};
    }
    if (text.contains('rejected') || text.contains('denied')) {
      return {'icon': '❌', 'color': const Color(0xFFef4444), 'category': 'Declined'};
    }
    if (text.contains('balance') || text.contains('low')) {
      return {'icon': '⚠️', 'color': const Color(0xFFf59e0b), 'category': 'Alert'};
    }
    if (text.contains('parent') || text.contains('linked')) {
      return {'icon': '👥', 'color': const Color(0xFF3b82f6), 'category': 'Account'};
    }
    if (text.contains('welcome') || text.contains('hello')) {
      return {'icon': '🎉', 'color': const Color(0xFF8b5cf6), 'category': 'Welcome'};
    }
    return {'icon': '📢', 'color': const Color(0xFF6b7280), 'category': 'General'};
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    final unreadCount = localNotifications.where((n) => !n.read).length;
    final filteredNotifs = filteredNotifications;

    return Column(
      children: [
        // Header with stats
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(12),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Child Notifications',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                    Text(
                      '$unreadCount unread • ${localNotifications.length} total',
                      style: TextStyle(
                        color: Colors.blue.shade600,
                        fontSize: 12,
                      ),
                    ),
                    // ✅ UPDATED: Show current API info using ApiConfig
                    Text(
                      'API: ${ApiConfig.platformInfo}',
                      style: TextStyle(
                        color: Colors.blue.shade500,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              if (unreadCount > 0)
                TextButton(
                  onPressed: markAllAsRead,
                  child: Text(
                    'Mark all read',
                    style: TextStyle(
                      color: Colors.blue.shade700,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Filter chips
        Container(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: Text('All (${localNotifications.length})'),
                        selected: filter == 'all',
                        onSelected: (_) => setState(() => filter = 'all'),
                        selectedColor: Colors.blue.shade100,
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text('Unread ($unreadCount)'),
                        selected: filter == 'unread',
                        onSelected: (_) => setState(() => filter = 'unread'),
                        selectedColor: Colors.orange.shade100,
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Payments'),
                        selected: filter == 'payments',
                        onSelected: (_) => setState(() => filter = 'payments'),
                        selectedColor: Colors.green.shade100,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Notifications list
        Expanded(
          child: filteredNotifs.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.notifications_none,
                  size: 64,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 16),
                Text(
                  filter == 'all' ? 'No notifications' :
                  filter == 'unread' ? 'All caught up!' : 'No payment notifications',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  filter == 'all' ? 'New notifications will appear here' :
                  filter == 'unread' ? 'You have read all notifications' : 'Payment updates will show here',
                  style: TextStyle(color: Colors.grey.shade500),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
              : ListView.builder(
            itemCount: filteredNotifs.length,
            itemBuilder: (context, index) {
              final notification = filteredNotifs[index];
              final isExpanded = expandedId == notification.id;
              final style = _getNotificationStyle(notification.message);
              final shouldTruncate = notification.message.length > 120;

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                elevation: notification.read ? 1 : 3,
                color: notification.read ? Colors.white : Colors.blue.shade50,
                child: InkWell(
                  onTap: () async {
                    setState(() {
                      expandedId = isExpanded ? null : notification.id;
                    });
                    await markAsRead(notification);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Icon
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: (style['color'] as Color).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Center(
                                child: Text(
                                  style['icon'],
                                  style: const TextStyle(fontSize: 16),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),

                            // Content
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Category badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: (style['color'] as Color).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      style['category'],
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: style['color'],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),

                                  // Message
                                  Text(
                                    (!isExpanded && shouldTruncate)
                                        ? '${notification.message.substring(0, 120)}...'
                                        : notification.message,
                                    style: TextStyle(
                                      fontWeight: notification.read ? FontWeight.normal : FontWeight.w500,
                                      color: notification.read ? Colors.grey.shade700 : Colors.black87,
                                    ),
                                  ),

                                  // Show more/less
                                  if (shouldTruncate)
                                    TextButton(
                                      onPressed: () async {
                                        setState(() {
                                          expandedId = isExpanded ? null : notification.id;
                                        });
                                        await markAsRead(notification);
                                      },
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 0),
                                        minimumSize: const Size(0, 32),
                                      ),
                                      child: Text(
                                        isExpanded ? 'Show less' : 'Click to read more',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.blue.shade600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),

                            // Read indicator
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: notification.read ? Colors.transparent : Colors.blue,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),

                        // Timestamp
                        if (notification.timestamp != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 44, top: 8),
                            child: Text(
                              _formatDate(notification.timestamp),
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // Footer
        if (widget.onRefresh != null)
          Container(
            padding: const EdgeInsets.all(12),
            child: TextButton(
              onPressed: widget.onRefresh,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.refresh, size: 16),
                  SizedBox(width: 4),
                  Text('Refresh'),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
