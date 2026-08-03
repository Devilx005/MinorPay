import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import '../../models/models.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../services/AuthService.dart';

class ParentNotifications extends StatefulWidget {
  final List<ParentNotification> notifications;
  final Function(ParentNotification)? onAction;
  final VoidCallback? onRefresh;

  const ParentNotifications({
    Key? key,
    required this.notifications,
    this.onAction,
    this.onRefresh,
  }) : super(key: key);

  @override
  State<ParentNotifications> createState() => _ParentNotificationsState();
}

class _ParentNotificationsState extends State<ParentNotifications> {
  String? expandedId;
  String filter = 'all';
  Set<String> processingIds = {};

  // Fix: async getter for backend URL
  Future<String> get backendUrl async => await AuthService().apiUrl;

  Future<String?> _getStoredToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('accessToken');
    } catch (e) {
      debugPrint('❌ Error getting token: $e');
      return null;
    }
  }

  Future<void> markAsRead(ParentNotification notification) async {
    if (notification.read) return;

    try {
      final token = await _getStoredToken();
      if (token == null) {
        debugPrint('❌ No token available for marking as read');
        return;
      }

      final url = await AuthService().notificationUrl;
      debugPrint('📝 Marking notification ${notification.id} as read...');
      debugPrint('🔗 Using endpoint: $url/mark-read/${notification.id}');

      final response = await http.post(
        Uri.parse('$url/mark-read/${notification.id}'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        debugPrint('✅ Notification ${notification.id} marked as read successfully');
        setState(() {
          notification.read = true;
        });
        if (widget.onRefresh != null) widget.onRefresh!();
      } else {
        debugPrint('❌ Failed to mark notification as read: ${response.statusCode}');
        debugPrint('❌ Response: ${response.body}');
      }
    } catch (e) {
      debugPrint('❌ Error marking notification as read: $e');
    }
  }

  Future<void> markAllAsRead() async {
    final unreadNotifications = widget.notifications.where((n) => !n.read).toList();

    if (unreadNotifications.isEmpty) return;

    try {
      final token = await _getStoredToken();
      if (token == null) {
        debugPrint('❌ No token available for marking all as read');
        return;
      }

      debugPrint('📝 Marking ${unreadNotifications.length} notifications as read...');

      for (final notification in unreadNotifications) {
        try {
          final url = await AuthService().notificationUrl;
          final response = await http.post(
            Uri.parse('$url/mark-read/${notification.id}'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          ).timeout(const Duration(seconds: 20));

          if (response.statusCode == 200) {
            debugPrint('✅ Notification ${notification.id} marked as read');
            notification.read = true;
          } else {
            debugPrint('❌ Failed to mark notification ${notification.id} as read: ${response.statusCode}');
          }
        } catch (e) {
          debugPrint('❌ Error marking notification ${notification.id}: $e');
        }
      }

      setState(() {});
      if (widget.onRefresh != null) widget.onRefresh!();
    } catch (e) {
      debugPrint('❌ Error marking all notifications as read: $e');
    }
  }

  List<ParentNotification> get filteredNotifications {
    switch (filter) {
      case 'unread':
        return widget.notifications.where((n) => !n.read).toList();
      case 'actions':
        return widget.notifications.where((n) => n.action != null && n.action!.isNotEmpty).toList();
      case 'transfers':
        return widget.notifications.where((n) {
          final text = n.message.toLowerCase();
          return text.contains('transfer') || text.contains('money') || text.contains('₹');
        }).toList();
      default:
        return widget.notifications;
    }
  }

  String _formatDate(String timestamp) {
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
      return 'Recent';
    }
  }

  Map<String, dynamic> _getNotificationStyle(String message) {
    final text = message.toLowerCase();
    if (text.contains('approval') || text.contains('request')) {
      return {'icon': Icons.approval, 'color': Colors.orange, 'category': 'Approval'};
    }
    if (text.contains('transfer') || text.contains('money') || text.contains('₹')) {
      return {'icon': Icons.account_balance_wallet, 'color': Colors.green, 'category': 'Transfer'};
    }
    if (text.contains('child') || text.contains('linked')) {
      return {'icon': Icons.child_care, 'color': Colors.blue, 'category': 'Children'};
    }
    if (text.contains('welcome') || text.contains('ready')) {
      return {'icon': Icons.celebration, 'color': Colors.purple, 'category': 'Welcome'};
    }
    if (text.contains('alert') || text.contains('warning')) {
      return {'icon': Icons.warning, 'color': Colors.red, 'category': 'Alert'};
    }
    return {'icon': Icons.notifications, 'color': Colors.grey, 'category': 'General'};
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = widget.notifications.where((n) => !n.read).length;
    final actionableCount = widget.notifications.where((n) => n.action != null && n.action!.isNotEmpty).length;
    final filteredNotifs = filteredNotifications;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.blue.shade50, Colors.blue.shade100],
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(12),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Parent Notifications',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                    Text(
                      '$unreadCount unread • $actionableCount actionable • ${widget.notifications.length} total',
                      style: TextStyle(
                        color: Colors.blue.shade600,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      'API: ${AuthService().platformInfo}',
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
                      fontSize: 11,
                    ),
                  ),
                ),
              if (widget.onRefresh != null)
                IconButton(
                  onPressed: widget.onRefresh,
                  icon: Icon(Icons.refresh, color: Colors.blue.shade700),
                  iconSize: 20,
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('All (${widget.notifications.length})'),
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
                  label: Text('Actions ($actionableCount)'),
                  selected: filter == 'actions',
                  onSelected: (_) => setState(() => filter = 'actions'),
                  selectedColor: Colors.red.shade100,
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Transfers'),
                  selected: filter == 'transfers',
                  onSelected: (_) => setState(() => filter = 'transfers'),
                  selectedColor: Colors.green.shade100,
                ),
              ],
            ),
          ),
        ),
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
                  filter == 'all'
                      ? 'No notifications yet'
                      : filter == 'unread'
                      ? 'All caught up!'
                      : filter == 'actions'
                      ? 'No actions required'
                      : 'No transfer notifications',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Parent notifications will appear here when your children make requests or when system updates occur.',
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
              final shouldTruncate = notification.message.length > 100;
              final isProcessing = processingIds.contains(notification.id);

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                elevation: notification.read ? 1 : 4,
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
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: (style['color'] as Color).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                style['icon'],
                                color: style['color'],
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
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
                                            fontWeight: FontWeight.w600,
                                            color: style['color'],
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        _formatDate(notification.timestamp),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade500,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    (!isExpanded && shouldTruncate)
                                        ? '${notification.message.substring(0, 100)}...'
                                        : notification.message,
                                    style: TextStyle(
                                      fontWeight: notification.read ? FontWeight.normal : FontWeight.w500,
                                      color: notification.read ? Colors.grey.shade700 : Colors.black87,
                                      height: 1.3,
                                    ),
                                  ),
                                  if (shouldTruncate)
                                    TextButton(
                                      onPressed: () {
                                        setState(() {
                                          expandedId = isExpanded ? null : notification.id;
                                        });
                                      },
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
                                        minimumSize: const Size(0, 32),
                                      ),
                                      child: Text(
                                        isExpanded ? 'Show less' : 'Read more',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.blue.shade600,
                                        ),
                                      ),
                                    ),
                                  if (notification.action != null && notification.action!.isNotEmpty && isExpanded)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: ElevatedButton(
                                        onPressed: isProcessing
                                            ? null
                                            : () {
                                          setState(() {
                                            processingIds.add(notification.id);
                                          });

                                          if (widget.onAction != null) {
                                            widget.onAction!(notification);
                                          }

                                          Future.delayed(const Duration(seconds: 1), () {
                                            if (mounted) {
                                              setState(() {
                                                processingIds.remove(notification.id);
                                              });
                                            }
                                          });
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: (style['color'] as Color),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                        ),
                                        child: isProcessing
                                            ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                            : Text(
                                          notification.action!,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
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
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
