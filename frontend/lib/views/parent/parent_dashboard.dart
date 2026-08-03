import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'transfer_money_page.dart'; // ✅ ADD THIS LINE

// Import all components
import '../../models/models.dart';
import 'parent_notifications.dart';
import 'analytics_dashboard.dart';
import 'balance_inquiry.dart';
import 'approvals.dart';
import 'set_limit.dart';
import 'transfer_money.dart';
import 'LinkChild.dart';
import '../../services/AuthService.dart';

class ParentDashboardPage extends StatefulWidget {
  const ParentDashboardPage({Key? key}) : super(key: key);

  @override
  State<ParentDashboardPage> createState() => _ParentDashboardPageState();
}

class _ParentDashboardPageState extends State<ParentDashboardPage> {
  Map<String, dynamic>? profile;
  List<dynamic> children = [];
  List<dynamic> approvals = [];
  List<ParentNotification> notifications = [];
  List<dynamic> linkRequests = [];
  bool showAnalytics = false;
  bool showBalance = false;
  bool showLinkChild = false;
  bool isLoading = true;
  String errorMessage = '';

  Timer? notificationTimer;

  @override
  void initState() {
    super.initState();
    _clearNotificationCache();
    refreshAll();
  }

  @override
  void dispose() {
    notificationTimer?.cancel();
    super.dispose();
  }

  Future<String?> _getStoredToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('accessToken');
    } catch (e) {
      debugPrint('❌ Error getting token: $e');
      return null;
    }
  }

  Future<Map<String, String>> _getHeaders() async {
    final token = await _getStoredToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  void _handleSessionExpired() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your session has expired. Please log in again.'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 3),
        ),
      );
      Navigator.of(context).pushNamedAndRemoveUntil(
        '/',
            (Route<dynamic> route) => false,
      );
    }
  }

  Future<void> _clearNotificationCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((key) => key.startsWith('parentNotifications_')).toList();
      for (String key in keys) {
        await prefs.remove(key);
      }
      debugPrint('🗑️ Cleared ${keys.length} notification cache entries');
    } catch (e) {
      debugPrint('Error clearing notification cache: $e');
    }
  }

  Future<void> refreshAll() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });
    await Future.wait([
      fetchProfile(),
      fetchChildren(),
      fetchApprovals(),
      fetchLinkRequests(),
      fetchNotifications(),
    ]);
    setState(() {
      isLoading = false;
    });

    notificationTimer?.cancel();
    notificationTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      fetchNotifications();
    });
  }

  // ✅ FIXED: Use AuthService with await for profile endpoint
  Future<void> fetchProfile() async {
    try {
      final headers = await _getHeaders();
      final parentUrl = await AuthService().parentUrl;
      final response = await http.get(
        Uri.parse('$parentUrl/profile'),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      debugPrint('📊 Profile response: ${response.statusCode} - "${response.body}"');

      if (response.statusCode == 200) {
        if (response.body.isEmpty || response.body.trim() == '') {
          debugPrint('⚠️ Profile response is empty');
          return;
        }

        if (!response.body.trim().startsWith('{')) {
          debugPrint('⚠️ Profile response is not JSON: ${response.body}');
          return;
        }

        try {
          final data = jsonDecode(response.body);
          setState(() {
            profile = data;
          });
        } catch (jsonError) {
          debugPrint('❌ Profile JSON parse error: $jsonError');
        }
      } else if (response.statusCode == 401) {
        _handleSessionExpired();
      } else {
        debugPrint('❌ Profile HTTP error: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('❌ Profile fetch error: $e');
    }
  }

  // ✅ FIXED: Use AuthService with await for children endpoint
  Future<void> fetchChildren() async {
    try {
      final headers = await _getHeaders();
      final parentUrl = await AuthService().parentUrl;
      final response = await http.get(
        Uri.parse('$parentUrl/children'),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      debugPrint('👶 Children response: ${response.statusCode} - "${response.body}"');

      if (response.statusCode == 200) {
        if (response.body.isEmpty || response.body.trim() == '') {
          debugPrint('ℹ️ Children response is empty - using empty array');
          setState(() => children = []);
          return;
        }

        if (!response.body.trim().startsWith('[') && !response.body.trim().startsWith('{')) {
          debugPrint('ℹ️ Children response is string: ${response.body}');
          setState(() => children = []);
          return;
        }

        try {
          var data = jsonDecode(response.body);
          if (data is List) {
            setState(() => children = data);
          } else if (data is String) {
            debugPrint('ℹ️ Children response is string message: $data');
            setState(() => children = []);
          } else {
            debugPrint('⚠️ Unexpected children data type: ${data.runtimeType}');
            setState(() => children = []);
          }
        } catch (jsonError) {
          debugPrint('❌ Children JSON parse error: $jsonError');
          setState(() => children = []);
        }
      } else if (response.statusCode == 401) {
        _handleSessionExpired();
      } else {
        debugPrint('❌ Children HTTP error: ${response.statusCode}');
        setState(() => children = []);
      }
    } catch (e) {
      debugPrint('❌ Children fetch error: $e');
      setState(() => children = []);
    }
  }

  // ✅ FIXED: Use AuthService with await for approvals endpoint
  Future<void> fetchApprovals() async {
    try {
      final headers = await _getHeaders();
      final parentUrl = await AuthService().parentUrl;
      final response = await http.get(
        Uri.parse('$parentUrl/approval-requests'),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      debugPrint('✅ Approvals response: ${response.statusCode} - "${response.body}"');

      if (response.statusCode == 200) {
        if (response.body.isEmpty || response.body.trim() == '') {
          debugPrint('ℹ️ Approvals response is empty - using empty array');
          setState(() => approvals = []);
          return;
        }

        if (!response.body.trim().startsWith('[') && !response.body.trim().startsWith('{')) {
          debugPrint('ℹ️ Approvals response is string: ${response.body}');
          setState(() => approvals = []);
          return;
        }

        try {
          var data = jsonDecode(response.body);
          if (data is List) {
            setState(() => approvals = data);
          } else if (data is String) {
            debugPrint('ℹ️ Approvals response is string message: $data');
            setState(() => approvals = []);
          } else if (data != null && data['approvals'] is List) {
            setState(() => approvals = data['approvals']);
          } else {
            debugPrint('⚠️ Unexpected approvals data type: ${data.runtimeType}');
            setState(() => approvals = []);
          }
        } catch (jsonError) {
          debugPrint('❌ Approvals JSON parse error: $jsonError');
          debugPrint('❌ Raw response: "${response.body}"');
          setState(() => approvals = []);
        }
      } else if (response.statusCode == 401) {
        _handleSessionExpired();
      } else {
        debugPrint('❌ Approvals HTTP error: ${response.statusCode}');
        setState(() => approvals = []);
      }
    } catch (e) {
      debugPrint('❌ Approvals fetch error: $e');
      setState(() => approvals = []);
    }
  }

  // ✅ FIXED: Use AuthService with await for link requests endpoint
  Future<void> fetchLinkRequests() async {
    try {
      final headers = await _getHeaders();
      final parentUrl = await AuthService().parentUrl;
      final response = await http.get(
        Uri.parse('$parentUrl/link-requests'),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      debugPrint('🔗 Link requests response: ${response.statusCode} - "${response.body}"');

      if (response.statusCode == 200) {
        if (response.body.isEmpty || response.body.trim() == '') {
          debugPrint('ℹ️ Link requests response is empty - using empty array');
          setState(() => linkRequests = []);
          return;
        }

        if (!response.body.trim().startsWith('[') && !response.body.trim().startsWith('{')) {
          debugPrint('ℹ️ Link requests response is string: ${response.body}');
          setState(() => linkRequests = []);
          return;
        }

        try {
          var data = jsonDecode(response.body);
          if (data is List) {
            setState(() {
              linkRequests = data.where((req) => !(req['approved'] ?? false)).toList();
            });
          } else if (data is String) {
            debugPrint('ℹ️ Link requests response is string message: $data');
            setState(() => linkRequests = []);
          } else {
            debugPrint('⚠️ Unexpected link requests data type: ${data.runtimeType}');
            setState(() => linkRequests = []);
          }
        } catch (jsonError) {
          debugPrint('❌ Link requests JSON parse error: $jsonError');
          debugPrint('❌ Raw response: "${response.body}"');
          setState(() => linkRequests = []);
        }
      } else if (response.statusCode == 401) {
        _handleSessionExpired();
      } else {
        debugPrint('❌ Link requests HTTP error: ${response.statusCode}');
        setState(() => linkRequests = []);
      }
    } catch (e) {
      debugPrint('❌ Link requests fetch error: $e');
      setState(() => linkRequests = []);
    }
  }

  // ✅ FIXED: Use AuthService with await for notifications endpoint
  Future<void> fetchNotifications() async {
    if (profile == null) return;
    final userId = profile!['id'] ?? profile!['username'] ?? 'fallback-user';
    final prefs = await SharedPreferences.getInstance();
    final storageKey = 'parentNotifications_$userId';

    try {
      String? stored = prefs.getString(storageKey);
      if (stored != null && stored.isNotEmpty) {
        var existingNotifications = jsonDecode(stored);
        if (existingNotifications is List && existingNotifications.isNotEmpty) {
          setState(() {
            notifications = existingNotifications.map<ParentNotification>((n) {
              return ParentNotification(
                id: n['id'].toString(),
                message: n['message'],
                timestamp: n['timestamp'],
                read: n['read'] ?? false,
                action: n['action'],
              );
            }).toList();
          });
          return;
        }
      }
    } catch (e) {
      debugPrint('Error reading stored notifications: $e');
    }

    try {
      final headers = await _getHeaders();
      final parentUrl = await AuthService().parentUrl;
      final response = await http.get(
        Uri.parse('$parentUrl/notifications/$userId'),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      debugPrint('🔔 Notifications API response: ${response.statusCode} - "${response.body}"');

      if (response.statusCode == 200 && response.body.isNotEmpty) {
        var apiNotifications = jsonDecode(response.body);
        if (apiNotifications is List && apiNotifications.isNotEmpty) {
          await prefs.setString(storageKey, jsonEncode(apiNotifications));
          setState(() {
            notifications = apiNotifications.map<ParentNotification>((n) {
              return ParentNotification(
                id: n['id'].toString(),
                message: n['message'],
                timestamp: n['timestamp'],
                read: n['read'] ?? false,
                action: n['action'],
              );
            }).toList();
          });
          debugPrint('✅ Loaded ${notifications.length} notifications from API');
          return;
        }
      } else if (response.statusCode == 401) {
        _handleSessionExpired();
        return;
      }
    } catch (e) {
      debugPrint('Failed to fetch notifications: $e');
    }

    // ✅ FIXED: Generate fallback notifications with String IDs
    final now = DateTime.now().toIso8601String();
    final numericUserId = int.tryParse(userId.toString()) ?? 0;
    final baseId = numericUserId * 1000;

    final List<Map<String, dynamic>> fallbackNotifications = [
      {
        'id': (baseId + 1).toString(),
        'message': '🎉 Welcome to GPay Minor Parent Dashboard! Your account is ready.',
        'timestamp': now,
        'read': false,
      },
      {
        'id': (baseId + 2).toString(),
        'message': children.isEmpty
            ? '🔗 No children linked yet. Use the "Link Child Account" section.'
            : '👶 You have ${children.length} child${children.length > 1 ? "ren" : ""} linked and ready to manage.',
        'timestamp': now,
        'read': false,
      },
      {
        'id': (baseId + 3).toString(),
        'message': '✅ All systems operational. Your family\'s finances are secure.',
        'timestamp': now,
        'read': false,
      }
    ];

    await prefs.setString(storageKey, jsonEncode(fallbackNotifications));
    setState(() {
      notifications = fallbackNotifications.map<ParentNotification>((n) {
        return ParentNotification(
          id: n['id'],
          message: n['message'],
          timestamp: n['timestamp'],
          read: n['read'] ?? false,
          action: n['action'],
        );
      }).toList();
    });
    debugPrint('✅ Created ${notifications.length} fallback notifications');
  }

  void toggleAnalytics() => setState(() => showAnalytics = !showAnalytics);
  void toggleBalance() => setState(() => showBalance = !showBalance);
  void toggleLinkChild() => setState(() => showLinkChild = !showLinkChild);

  // ✅ UPDATED: Bell now navigates straight to the notifications page
  // instead of opening the overlay/dropdown popup.
  Future<void> toggleNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('All Notifications'),
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
          body: SizedBox(
            height: double.infinity,
            child: ParentNotifications(
              notifications: notifications,
              onAction: (notification) {
                debugPrint('Notification action: ${notification.action}');
              },
              onRefresh: fetchNotifications,
            ),
          ),
        ),
      ),
    );
    // Refresh unread state when returning from the notifications page
    if (mounted) {
      await fetchNotifications();
    }
  }

  void handleLogout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/');
    } catch (e) {
      debugPrint('Logout error: $e');
      Navigator.pushReplacementNamed(context, '/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingApprovalsCount = approvals.where((a) => !(a['approved'] ?? false)).length;
    final unreadNotificationsCount = notifications.where((n) => !n.read).length;
    final pendingLinkRequestsCount = linkRequests.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Parent Dashboard'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: Stack(
              children: [
                const Icon(Icons.person_add),
                if (pendingLinkRequestsCount > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.orange,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      child: Text(
                        '$pendingLinkRequestsCount',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: toggleLinkChild,
            tooltip: 'Link Child Account',
          ),

          IconButton(
            icon: Stack(
              children: [
                const Icon(Icons.notifications),
                if (unreadNotificationsCount > 0)
                  Positioned(
                    right: 2,
                    top: 2,
                    child: IgnorePointer(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: toggleNotifications,
            tooltip: 'Notifications',
          ),

          IconButton(
            icon: const Icon(Icons.analytics),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => Scaffold(
                    appBar: AppBar(
                      title: const Text('Family Analytics'),
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                    body: AnalyticsDashboard(parentId: profile?['id']?.toString()),
                  ),
                ),
              );
            },
            tooltip: 'View Analytics',
          ),
          IconButton(
            icon: const Icon(Icons.account_balance_wallet),
            onPressed: toggleBalance,
            tooltip: 'Balance Details',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: refreshAll,
            tooltip: 'Refresh All Data',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: handleLogout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: refreshAll,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with gradient background
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.blue, Colors.blue.shade300],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Profile Card
                      if (profile != null)
                        Card(
                          elevation: 8,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: LinearGradient(
                                colors: [Colors.white, Colors.blue.shade50],
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Container(
                                    width: 70,
                                    height: 70,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [Colors.blue, Colors.blue.shade300],
                                      ),
                                      borderRadius: BorderRadius.circular(35),
                                    ),
                                    child: const Icon(
                                      Icons.person,
                                      size: 35,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 20),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          profile!['name'] ?? 'Parent Name',
                                          style: const TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black87,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          profile!['email'] ?? '',
                                          style: TextStyle(
                                            fontSize: 16,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [Colors.green, Colors.green.shade300],
                                            ),
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            '💰 Balance: ₹${profile!['balance'] ?? 0}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                      const SizedBox(height: 16),

                      // Status Cards Row
                      Row(
                        children: [
                          Expanded(
                            child: _buildStatusCard(
                              'Children',
                              '${children.length}',
                              Icons.child_care,
                              children.isNotEmpty ? Colors.blue : Colors.orange,
                              children.isNotEmpty ? 'Linked' : 'No Children',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildStatusCard(
                              'Approvals',
                              '${approvals.where((a) => !(a['approved'] ?? false)).length}',
                              Icons.approval,
                              approvals.any((a) => !(a['approved'] ?? false))
                                  ? Colors.red
                                  : Colors.green,
                              approvals.any((a) => !(a['approved'] ?? false))
                                  ? 'Pending'
                                  : 'All Clear',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildStatusCard(
                              'Requests',
                              '${linkRequests.length}',
                              Icons.link,
                              linkRequests.isNotEmpty ? Colors.orange : Colors.grey,
                              linkRequests.isNotEmpty ? 'New' : 'None',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Main content area
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Link Child Section (expandable)
                    if (showLinkChild) ...[
                      Card(
                        elevation: 4,
                        child: Column(
                          children: [
                            ListTile(
                              title: Text(
                                'Link Child Account (${linkRequests.length} pending)',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              leading: const Icon(Icons.person_add, color: Colors.blue),
                              trailing: IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () => setState(() => showLinkChild = false),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: LinkChildWidget(
                                onLinkSuccess: () {
                                  fetchChildren();
                                  fetchLinkRequests();
                                  fetchNotifications();
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Balance Inquiry (expandable)
                    if (showBalance) ...[
                      const BalanceInquiry(),
                      const SizedBox(height: 16),
                    ],

                    // Children List
                    if (children.isNotEmpty) ...[
                      _buildSectionTitle('Linked Children', Icons.child_care),
                      ...children.map((child) => Card(
                        elevation: 2,
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.green.shade100,
                            child: Text(
                              (child['name']?.toString() ?? 'C')[0].toUpperCase(),
                              style: TextStyle(
                                color: Colors.green.shade700,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            child['name'] ?? 'Child Name',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text('@${child['username'] ?? 'child'}'),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade100,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '₹${child['balance'] ?? 0}',
                              style: TextStyle(
                                color: Colors.blue.shade700,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      )).toList(),
                      const SizedBox(height: 16),
                    ],

                    // Management Sections - ALWAYS SHOW WITH NAVIGATION
                    Card(
                      elevation: 4,
                      child: Column(
                        children: [
                          ListTile(
                            title: const Text(
                              'Set Child Limits',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            leading: Icon(Icons.security, color: Colors.orange),
                            trailing: const Icon(Icons.arrow_forward),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => Scaffold(
                                    appBar: AppBar(
                                      title: const Text('Set Child Limits'),
                                      backgroundColor: Colors.orange,
                                      foregroundColor: Colors.white,
                                    ),
                                    body: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Colors.orange, Colors.orange.shade300],
                                        ),
                                      ),
                                      child: SafeArea(
                                        child: SingleChildScrollView(
                                          padding: const EdgeInsets.all(16),
                                          child: SetLimit(children: children.cast<Map<String, dynamic>>()),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    Card(
                      elevation: 4,
                      child: Column(
                        children: [
                          ListTile(
                            title: const Text(
                              'Transfer Money',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            leading: Icon(Icons.send, color: Colors.green),
                            trailing: const Icon(Icons.arrow_forward),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => TransferMoneyPage(
                                    children: children.cast<Map<String, dynamic>>(),
                                    parentBalance: profile?['balance']?.toDouble(),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Approvals Section
                    _buildExpandableSection(
                      'Approval Requests (${approvals.where((a) => !(a['approved'] ?? false)).length} pending)',
                      Icons.approval,
                      SizedBox(
                        height: 400,
                        child: Approvals(
                          approvals: approvals,
                          onApprove: fetchApprovals,
                        ),
                      ),
                      approvals.any((a) => !(a['approved'] ?? false)) ? Colors.red : Colors.green,
                    ),

                    const SizedBox(height: 16),

                    // Navigation Buttons
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pushNamed(context, '/parent-transactions');
                            },
                            icon: const Icon(Icons.history),
                            label: const Text('Transaction History'),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.all(16),
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pushNamed(context, '/approvals-dashboard');
                            },
                            icon: const Icon(Icons.approval),
                            label: const Text('Approvals Dashboard'),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.all(16),
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard(String title, String count, IconData icon, Color color, String subtitle) {
    return Card(
      elevation: 4,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: color.withOpacity(0.1),
        ),
        child: Column(
          children: [
            Icon(icon, size: 32, color: color),
            const SizedBox(height: 8),
            Text(
              count,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            Text(
              subtitle,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: Colors.blue),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableSection(String title, IconData icon, Widget child, Color color) {
    return Card(
      elevation: 4,
      child: ExpansionTile(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        leading: Icon(icon, color: color),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ],
      ),
    );
  }
}