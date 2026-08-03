import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:minor_pay/services/AuthService.dart'; // ✅ AuthService import
import 'child_analytics.dart'; // ✅ ADD THIS LINE

class ChildDashboardPage extends StatefulWidget {
  const ChildDashboardPage({Key? key}) : super(key: key);

  @override
  State<ChildDashboardPage> createState() => _ChildDashboardPageState();
}

class _ChildDashboardPageState extends State<ChildDashboardPage> {
  final AuthService _authService = AuthService(); // ✅ AuthService instance

  // Basic state variables
  Map<String, dynamic>? profile;
  Map<String, dynamic>? parentInfo;
  double? balance;
  final TextEditingController _spendAmountController = TextEditingController();
  final TextEditingController _spendDescController = TextEditingController();
  final TextEditingController _linkParentController = TextEditingController();
  final TextEditingController _requestAmountController = TextEditingController();
  final TextEditingController _requestNoteController = TextEditingController();
  List<dynamic> approvals = [];
  String message = '';
  DateTime? lastUpdated;

  // Enhanced debugging states
  bool isLoading = true;
  String debugMessage = 'Initializing dashboard...';
  String? tokenDebugInfo;
  bool hasValidToken = false;

  // Notification states
  List<Map<String, dynamic>> notifications = [];
  bool hasUnreadNotifications = false;
  Timer? notificationTimer;

  // Collapsible section states
  bool showBalance = false;
  bool showSpendSection = false;
  bool showApprovalsSection = false;

  final String baseUrl = 'http://localhost:8081/api';

  @override
  void initState() {
    super.initState();
    developer.log('Child Dashboard initState called', name: 'minorpay.dashboard');
    initializeDashboard();
  }

  @override
  void dispose() {
    notificationTimer?.cancel();
    _spendAmountController.dispose();
    _spendDescController.dispose();
    _linkParentController.dispose();
    _requestAmountController.dispose();
    _requestNoteController.dispose();
    super.dispose();
  }

  // ✅ Session expired handler
  void _handleSessionExpired() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your session has expired. Please log in again.'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 3),
        ),
      );

      _authService.logout().then((_) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/login',
              (Route<dynamic> route) => false,
        );
      });
    }
  }

  // Save notification read states to SharedPreferences
  Future<void> _saveNotificationReadStates() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final readStates = <String, bool>{};
      for (final notification in notifications) {
        final id = notification['id']?.toString();
        if (id != null) {
          readStates[id] = notification['read'] ?? false;
        }
      }
      await prefs.setString('notificationReadStates', json.encode(readStates));
      developer.log('Notification read states saved: ${readStates.length} items', name: 'minorpay.notifications');
    } catch (e) {
      developer.log('Error saving notification states: $e', name: 'minorpay.error');
    }
  }

  // Load notification read states from SharedPreferences
  Future<Map<String, bool>> _loadNotificationReadStates() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final statesJson = prefs.getString('notificationReadStates');
      if (statesJson != null) {
        final states = json.decode(statesJson) as Map<String, dynamic>;
        final result = states.map((key, value) => MapEntry(key, value as bool));
        developer.log('Loaded notification read states: ${result.length} items', name: 'minorpay.notifications');
        return result;
      }
    } catch (e) {
      developer.log('Error loading notification states: $e', name: 'minorpay.error');
    }
    return {};
  }

  // Token expiry check method
  Future<bool> isTokenExpired() async {
    try {
      final response = await _authService.authenticatedRequest('GET', '/api/child/profile');
      return response.statusCode == 403 || response.statusCode == 401;
    } on SessionExpiredException {
      return true;
    } catch (e) {
      developer.log('Token expiry check error: $e', name: 'minorpay.auth');
      return true;
    }
  }

  Future<void> initializeDashboard() async {
    try {
      setState(() {
        debugMessage = 'Checking authentication token...';
      });

      await debugTokenStorage();

      if (hasValidToken) {
        setState(() {
          debugMessage = 'Loading profile data...';
        });
        await _loadProfile();

        setState(() {
          debugMessage = 'Loading parent information...';
        });
        await _loadParentInfo();

        setState(() {
          debugMessage = 'Loading balance information...';
        });
        await _loadBalance();

        setState(() {
          debugMessage = 'Loading spend approvals...';
        });
        await _loadSpendApprovals();

        setState(() {
          debugMessage = 'Loading notifications...';
        });
        await _loadNotifications();

        startNotificationPolling();

        setState(() {
          isLoading = false;
          debugMessage = 'Dashboard loaded successfully!';
          lastUpdated = DateTime.now();
        });
      } else {
        setState(() {
          isLoading = false;
          debugMessage = 'Authentication failed - no valid token found';
        });
        showTokenErrorDialog();
      }
    } catch (e) {
      developer.log('Dashboard initialization error: $e', name: 'minorpay.error');
      setState(() {
        isLoading = false;
        debugMessage = 'Error loading dashboard: $e';
      });
    }
  }

  Future<void> debugTokenStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      developer.log('All stored keys: $keys', name: 'minorpay.debug');

      final token = await getStoredToken();
      final role = prefs.getString('userRole');

      setState(() {
        hasValidToken = token != null && token.isNotEmpty;
        tokenDebugInfo = 'Token exists: $hasValidToken, Length: ${token?.length ?? 0}, Role: $role, Keys: ${keys.join(', ')}';
      });

      developer.log('Token debug info: $tokenDebugInfo', name: 'minorpay.debug');

      if (token != null && token.length > 20) {
        developer.log('Token preview: ${token.substring(0, 20)}...', name: 'minorpay.debug');
      }
    } catch (e) {
      developer.log('Token debug error: $e', name: 'minorpay.error');
      setState(() {
        hasValidToken = false;
        tokenDebugInfo = 'Error retrieving token: $e';
      });
    }
  }

  Future<String?> getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('accessToken') ??
        prefs.getString('jwtToken') ??
        prefs.getString('authToken') ??
        prefs.getString('token');

    if (token != null) {
      developer.log('Retrieved token from key search', name: 'minorpay.auth');
    }
    return token;
  }

  // ✅ UPDATED: Load profile using AuthService with /api prefix
  Future<void> _loadProfile() async {
    try {
      final response = await _authService.authenticatedRequest('GET', '/api/child/profile');

      developer.log('Profile API response: ${response.statusCode}', name: 'minorpay.api');

      if (response.statusCode == 200) {
        setState(() {
          profile = json.decode(response.body);
        });
        developer.log('Profile loaded successfully', name: 'minorpay.api');
      } else {
        throw Exception('Failed to load profile: ${response.statusCode} - ${response.body}');
      }
    } on SessionExpiredException catch (e) {
      developer.log('Session expired: $e', name: 'minorpay.auth');
      _handleSessionExpired();
    } catch (e) {
      developer.log('Profile loading error: $e', name: 'minorpay.error');
      setState(() {
        message = 'Error loading profile: $e';
      });
    }
  }

  // ✅ UPDATED: Load parent info using AuthService with /api prefix
  Future<void> _loadParentInfo() async {
    developer.log('Fetching parent info...', name: 'minorpay.parent');
    try {
      final response = await _authService.authenticatedRequest('GET', '/api/child/parent-info');

      developer.log('Parent info API response: ${response.statusCode}', name: 'minorpay.api');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data != null && data is Map && data.isNotEmpty) {
          setState(() {
            parentInfo = Map<String, dynamic>.from(data);
          });
          developer.log('Parent linked successfully', name: 'minorpay.parent');
          return;
        }
      }
    } on SessionExpiredException catch (e) {
      developer.log('Session expired: $e', name: 'minorpay.auth');
      _handleSessionExpired();
      return;
    } catch (e) {
      developer.log('Parent info API failed: $e', name: 'minorpay.parent');
    }

    if (profile != null) {
      developer.log('Checking profile for parent information', name: 'minorpay.parent');

      final parentData = profile!['parent'] ?? profile!['parentInfo'] ?? profile!['linkedParent'];
      if (parentData != null && parentData is Map) {
        setState(() {
          parentInfo = Map<String, dynamic>.from(parentData);
        });
        developer.log('Parent info found in profile object', name: 'minorpay.parent');
        return;
      }

      if (profile!['parentId'] != null || profile!['parentName'] != null || profile!['parentUsername'] != null) {
        final extractedParent = {
          'id': profile!['parentId'],
          'name': profile!['parentName'] ?? 'Parent User',
          'username': profile!['parentUsername'] ?? 'parent1',
          'email': profile!['parentEmail'] ?? 'parent@example.com',
          'linked': true,
        };
        setState(() {
          parentInfo = extractedParent;
        });
        developer.log('Parent info extracted from profile fields', name: 'minorpay.parent');
        return;
      }
    }

    developer.log('No parent info found - child not linked to parent', name: 'minorpay.parent');
    setState(() {
      parentInfo = null;
    });
  }

  // ✅ UPDATED: Load balance using AuthService with /api prefix
  Future<void> _loadBalance() async {
    try {
      final response = await _authService.authenticatedRequest('GET', '/api/child/balance');

      developer.log('Balance API response: ${response.statusCode}', name: 'minorpay.api');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          balance = (data['balance'] as num?)?.toDouble();
          lastUpdated = DateTime.now();
        });
        developer.log('Balance loaded: $balance', name: 'minorpay.api');
      } else {
        throw Exception('Failed to load balance: ${response.statusCode} - ${response.body}');
      }
    } on SessionExpiredException catch (e) {
      developer.log('Session expired: $e', name: 'minorpay.auth');
      _handleSessionExpired();
    } catch (e) {
      developer.log('Balance loading error: $e', name: 'minorpay.error');
      setState(() {
        message = 'Error loading balance: $e';
        balance = 0.0;
        lastUpdated = DateTime.now();
      });
    }
  }

  // ✅ UPDATED: Load spend approvals using AuthService with /api prefix
  Future<void> _loadSpendApprovals() async {
    try {
      final response = await _authService.authenticatedRequest('GET', '/api/child/spend-approvals');

      developer.log('Spend approvals API response: ${response.statusCode}', name: 'minorpay.api');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        List<dynamic> approvalsData = [];

        if (data is List) {
          approvalsData = data;
        } else if (data is Map && data['approvals'] is List) {
          approvalsData = data['approvals'];
        } else if (data is Map && data['data'] is List) {
          approvalsData = data['data'];
        }

        setState(() {
          approvals = approvalsData;
        });
        developer.log('Spend approvals loaded: ${approvals.length} items', name: 'minorpay.api');
      } else {
        throw Exception('Failed to load spend approvals: ${response.statusCode} - ${response.body}');
      }
    } on SessionExpiredException catch (e) {
      developer.log('Session expired: $e', name: 'minorpay.auth');
      _handleSessionExpired();
    } catch (e) {
      developer.log('Spend approvals loading error: $e', name: 'minorpay.error');
      setState(() {
        approvals = [];
      });
    }
  }

  // ✅ UPDATED: Load notifications using AuthService with /api prefix
  Future<void> _loadNotifications() async {
    try {
      final savedReadStates = await _loadNotificationReadStates();

      final response = await _authService.authenticatedRequest('GET', '/api/child/notifications');

      developer.log('Notifications API response: ${response.statusCode}', name: 'minorpay.api');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        List<dynamic> notificationData = [];

        if (data is List) {
          notificationData = data;
        } else if (data is Map && data['notifications'] is List) {
          notificationData = data['notifications'];
        }

        final processedNotifications = notificationData.map((n) {
          final notificationMap = Map<String, dynamic>.from(n);
          final id = notificationMap['id']?.toString();
          if (id != null && savedReadStates.containsKey(id)) {
            notificationMap['read'] = savedReadStates[id];
          }
          return notificationMap;
        }).toList();

        setState(() {
          notifications = processedNotifications;
          hasUnreadNotifications = notifications.any((n) => n['read'] != true);
        });
        developer.log('Notifications loaded: ${notifications.length} items, unread: ${notifications.where((n) => n['read'] != true).length}', name: 'minorpay.api');
      }
    } on SessionExpiredException catch (e) {
      developer.log('Session expired: $e', name: 'minorpay.auth');
      _handleSessionExpired();
      return;
    } catch (e) {
      developer.log('Notifications loading error: $e', name: 'minorpay.error');
      _createFallbackNotifications();
    }

    final savedReadStates = await _loadNotificationReadStates();
    for (int i = 0; i < notifications.length; i++) {
      final id = notifications[i]['id']?.toString();
      if (id != null && savedReadStates.containsKey(id)) {
        notifications[i]['read'] = savedReadStates[id];
      }
    }
    setState(() {
      hasUnreadNotifications = notifications.any((n) => n['read'] != true);
    });
  }

  void _createFallbackNotifications() {
    if (profile == null) return;

    final userId = profile!['id']?.toString() ?? profile!['username'] ?? 'child-user';
    final now = _formatDateToISO(DateTime.now());
    final baseId = userId.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');

    final fallbackNotifications = <Map<String, dynamic>>[];

    fallbackNotifications.add({
      'id': 'welcome-$baseId',
      'type': 'WELCOME',
      'message': '🎉 Welcome ${profile!['name']}! Your GPay Minor account is active.',
      'timestamp': now,
      'read': false,
    });

    bool isParentLinked = parentInfo != null &&
        parentInfo!['id'] != null &&
        parentInfo!['name'] != null &&
        parentInfo!['username'] != null;

    if (!isParentLinked) {
      fallbackNotifications.add({
        'id': 'parent-link-$baseId',
        'type': 'ACCOUNT_LINK',
        'message': '🔗 Connect with your parent to receive money and get spending approvals!',
        'timestamp': now,
        'read': false,
      });
    } else {
      fallbackNotifications.add({
        'id': 'parent-connected-$baseId',
        'type': 'ACCOUNT_LINK',
        'message': '👨‍👩‍👧‍👦 Connected to ${parentInfo!['username'] ?? parentInfo!['name'] ?? 'your parent'}! You can now receive money.',
        'timestamp': now,
        'read': true,
      });
    }

    if (balance != null) {
      if (balance! > 100) {
        fallbackNotifications.add({
          'id': 'balance-good-$baseId',
          'type': 'BALANCE_UPDATE',
          'message': '💰 Great! You have ₹${balance!.toStringAsFixed(2)} available to spend.',
          'timestamp': now,
          'read': false,
        });
      } else if (balance! > 0) {
        fallbackNotifications.add({
          'id': 'balance-low-$baseId',
          'type': 'BALANCE_ALERT',
          'message': '⚠️ Low balance: ₹${balance!.toStringAsFixed(2)} remaining. Ask parent for more!',
          'timestamp': now,
          'read': false,
        });
      } else {
        fallbackNotifications.add({
          'id': 'balance-zero-$baseId',
          'type': 'BALANCE_ALERT',
          'message': '💸 Balance is empty. Request money from your parent to start spending!',
          'timestamp': now,
          'read': false,
        });
      }
    }

    setState(() {
      notifications = fallbackNotifications;
      hasUnreadNotifications = notifications.any((n) => n['read'] != true);
    });

    developer.log('Fallback notifications created: ${notifications.length}', name: 'minorpay.notifications');
  }

  String _formatDateToISO(DateTime dateTime) {
    return dateTime.toUtc().toIso8601String();
  }

  String _formatDateForDisplay(DateTime dateTime) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final month = months[dateTime.month - 1];
    final day = dateTime.day.toString().padLeft(2, '0');
    final year = dateTime.year.toString();
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$month $day, $year $hour:$minute';
  }

  void startNotificationPolling() {
    notificationTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (mounted) {
        _loadNotifications();
      }
    });
  }

  // ✅ UPDATED: Logout using AuthService
  Future<void> _handleLogout() async {
    developer.log('Logout initiated', name: 'minorpay.auth');
    try {
      final shouldLogout = await _showLogoutConfirmationDialog();
      if (!shouldLogout) return;

      await _authService.logout();

      developer.log('Logout completed successfully', name: 'minorpay.auth');

      if (mounted) {
        Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
          '/login',
              (Route<dynamic> route) => false,
        );
      }
    } catch (e) {
      developer.log('Logout error: $e', name: 'minorpay.error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Logout failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<bool> _showLogoutConfirmationDialog() async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Logout'),
          content: const Text('Are you sure you want to log out of your account?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    ) ?? false;
  }

  // ✅ UPDATED: Manual refresh with AuthService session handling
  Future<void> _handleManualRefresh() async {
    developer.log('Manual refresh triggered', name: 'minorpay.refresh');

    if (await isTokenExpired()) {
      developer.log('Token expired - clearing data and redirecting', name: 'minorpay.auth');
      await _authService.logout();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Session expired. Redirecting to login...'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
          '/login',
              (Route<dynamic> route) => false,
        );
      }
      return;
    }

    setState(() {
      isLoading = true;
      debugMessage = 'Refreshing dashboard...';
    });
    await initializeDashboard();
  }

  void navigateToTransactionHistory() {
    developer.log('Navigating to Child Transaction History', name: 'minorpay.navigation');
    Navigator.of(context).pushNamed('/child-transaction-history');
  }

  void showTokenErrorDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Authentication Error'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Unable to authenticate. Please log in again.'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _handleLogout();
              },
              child: const Text('Login Again'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                setState(() {
                  isLoading = false;
                });
              },
              child: const Text('Stay Here'),
            ),
          ],
        );
      },
    );
  }

  // ✅ UPDATED: Submit direct spend transaction (not approval request)
  Future<void> _submitSpendRequest() async {
    if (_spendAmountController.text.isEmpty || _spendDescController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields')),
      );
      return;
    }

    try {
      // ✅ CHANGED: Use /spend instead of /spend-request for direct transactions
      final response = await _authService.authenticatedRequest(
        'POST',
        '/api/child/spend', // ✅ DIRECT SPENDING - NO APPROVAL NEEDED
        body: json.encode({
          'amount': double.parse(_spendAmountController.text),
          'description': _spendDescController.text,
        }),
      );

      if (response.statusCode == 200) {
        Navigator.pop(context);
        _spendAmountController.clear();
        _spendDescController.clear();

        // ✅ FIXED: Use correct function names with underscores
        _loadBalance();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment completed successfully!')),
        );
        Timer(const Duration(milliseconds: 500), () {
          _loadNotifications();
        });
      } else {
        throw Exception('Payment failed: ${response.statusCode}');
      }
    } on SessionExpiredException catch (e) {
      developer.log('Session expired: $e', name: 'minorpay.auth');
      _handleSessionExpired();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  // ✅ UPDATED: Link parent account using AuthService with /api prefix
  Future<void> _linkParentAccount() async {
    if (_linkParentController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter parent username')),
      );
      return;
    }

    try {
      final response = await _authService.authenticatedRequest(
        'POST',
        '/api/child/request-parent-link?parentUsername=${_linkParentController.text}',
      );

      if (response.statusCode == 200) {
        Navigator.pop(context);
        _linkParentController.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Parent link request sent successfully!')),
        );
        Timer(const Duration(seconds: 1), () async {
          await _loadProfile();
          await _loadParentInfo();
          _loadNotifications();
        });
      } else {
        throw Exception('Failed to link parent account: ${response.statusCode}');
      }
    } on SessionExpiredException catch (e) {
      developer.log('Session expired: $e', name: 'minorpay.auth');
      _handleSessionExpired();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  // ✅ NEW: Request money from linked parent
  Future<void> _requestMoney() async {
    if (_requestAmountController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an amount')),
      );
      return;
    }

    try {
      final response = await _authService.authenticatedRequest(
        'POST',
        '/api/child/request-money',
        body: json.encode({
          'amount': double.parse(_requestAmountController.text),
          'note': _requestNoteController.text,
        }),
      );

      if (response.statusCode == 200) {
        Navigator.pop(context);
        _requestAmountController.clear();
        _requestNoteController.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Money request sent to your parent!')),
        );
        Timer(const Duration(milliseconds: 500), () {
          _loadNotifications();
        });
      } else {
        throw Exception('Failed to request money: ${response.statusCode}');
      }
    } on SessionExpiredException catch (e) {
      developer.log('Session expired: $e', name: 'minorpay.auth');
      _handleSessionExpired();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  void showRequestMoneyDialog() {
    if (parentInfo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Link a parent account first to request money')),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Request Money'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _requestAmountController,
              decoration: const InputDecoration(labelText: 'Amount ₹'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _requestNoteController,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: _requestMoney,
            child: const Text('Send Request'),
          ),
        ],
      ),
    );
  }

  // ✅ FIX: Bell now navigates straight to the notifications page (with a
  // callback so unread counts refresh on the dashboard when the user comes back)
  Future<void> showNotificationsPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => buildNotificationsPage()),
    );
    // Refresh unread state when returning from the notifications page
    if (mounted) {
      setState(() {
        hasUnreadNotifications = notifications.any((n) => n['read'] != true);
      });
    }
  }

  void showAnalyticsPage() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => buildAnalyticsPage()),
    );
  }

  Widget buildNotificationsPage() {
    return StatefulBuilder(
      builder: (context, setInnerState) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifications'),
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: () async {
                  await _loadNotifications();
                  setInnerState(() {});
                },
              ),
            ],
          ),
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.green, Colors.green.shade300],
              ),
            ),
            child: notifications.isEmpty
                ? const Center(
              child: Text(
                'No notifications',
                style: TextStyle(fontSize: 18, color: Colors.white),
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: notifications.length,
              itemBuilder: (context, index) {
                final notification = notifications[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(notification['message'] ?? 'No message'),
                    subtitle: Text('Type: ${notification['type'] ?? 'Unknown'}'),
                    trailing: notification['read'] == false
                        ? const Icon(Icons.circle, color: Colors.blue, size: 10)
                        : null,
                    onTap: () async {
                      final id = notification['id']?.toString();
                      if (id != null && notification['read'] != true) {
                        notification['read'] = true;
                        setInnerState(() {});
                        setState(() {
                          hasUnreadNotifications = notifications.any((n) => n['read'] == false);
                        });
                        await _saveNotificationReadStates();
                      }
                    },
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget buildAnalyticsPage() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.green, Colors.green.shade300],
          ),
        ),
        child: SingleChildScrollView(
          child: ChildAnalytics(
            userId: profile?['id']?.toString(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.green, Colors.green.shade300],
            ),
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
                const SizedBox(height: 20),
                Text(
                  debugMessage,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!hasValidToken) {
      return const ChildDashboardPageDebug();
    }

    final pendingApprovals = approvals.where((a) =>
    a['approved'] != true && a['approved'] != 'approved' && a['status'] != 'approved'
    ).toList();
    final approvedApprovals = approvals.where((a) =>
    a['approved'] == true || a['approved'] == 'approved' || a['status'] == 'approved'
    ).toList();

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Child Dashboard'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none),
            onPressed: showNotificationsPage,
            tooltip: 'Notifications',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _handleManualRefresh,
            tooltip: 'Refresh Dashboard',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _handleLogout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _handleManualRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildProfileBanner(),
              const SizedBox(height: 16),
              buildStatCardsRow(pendingApprovals.length),
              const SizedBox(height: 20),
              const Text(
                'Quick Actions',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              buildActionRow(
                icon: Icons.credit_card,
                label: 'Make a Payment',
                onPressed: showSpendRequestDialog,
              ),
              const SizedBox(height: 10),
              buildActionRow(
                icon: Icons.link,
                label: 'Link/View Parent Account',
                onPressed: showLinkParentDialog,
              ),
              const SizedBox(height: 10),
              buildActionRow(
                icon: Icons.attach_money,
                label: 'Request Money',
                onPressed: showRequestMoneyDialog,
              ),
              const SizedBox(height: 10),
              buildActionRow(
                icon: Icons.history,
                label: 'Transaction History',
                onPressed: navigateToTransactionHistory,
              ),
              const SizedBox(height: 10),
              buildActionRow(
                icon: Icons.analytics_outlined,
                label: 'Analytics',
                onPressed: showAnalyticsPage,
              ),
              const SizedBox(height: 20),
              buildSpendApprovalsCard(pendingApprovals, approvedApprovals),
            ],
          ),
        ),
      ),
    );
  }

  // Top banner: avatar + name + Parent Linked badge, with balance chip on the right
  Widget buildProfileBanner() {
    final name = profile?['name'] ?? 'N/A';
    final isLinked = parentInfo != null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Colors.green.shade100,
            child: const Icon(Icons.face, size: 32, color: Colors.brown),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isLinked ? Colors.green : Colors.orange,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isLinked ? Icons.check_circle : Icons.warning,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isLinked ? 'Parent Linked' : 'Not Linked',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 6, offset: const Offset(0, 2)),
              ],
            ),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Available Balance Card',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      balance != null ? '₹${balance!.toStringAsFixed(2)}' : 'Loading...',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                const Icon(Icons.savings, color: Colors.green, size: 28),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Row of three stat cards: Available Balance / Parent Status / Pending Approvals
  Widget buildStatCardsRow(int pendingCount) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: buildStatCard(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Available Balance',
              child: Text(
                balance != null ? '₹${balance!.toStringAsFixed(2)}' : 'Loading...',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green.shade700),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: buildStatCard(
              icon: Icons.family_restroom,
              title: 'Parent Status',
              child: parentInfo != null
                  ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Parent: ${parentInfo!['name'] ?? 'N/A'}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Username: ${parentInfo!['username'] ?? 'N/A'}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              )
                  : Text(
                'Not linked',
                style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: buildStatCard(
              icon: Icons.people_outline,
              title: 'Pending Approvals',
              child: Text(
                '$pendingCount',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildStatCard({required IconData icon, required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: Colors.green),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  // List-style quick action row: leading icon, label, trailing arrow
  Widget buildActionRow({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 4, offset: const Offset(0, 1)),
            ],
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.green, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              const Icon(Icons.arrow_forward, size: 16, color: Colors.black45),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildSpendApprovalsCard(List<dynamic> pendingApprovals, List<dynamic> approvedApprovals) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.people_outline, color: Colors.green),
            title: Text(
              'Pending Approvals (${pendingApprovals.length})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            subtitle: Text('${approvedApprovals.length} approved'),
            trailing: Icon(showApprovalsSection ? Icons.expand_less : Icons.expand_more),
            onTap: () {
              setState(() {
                showApprovalsSection = !showApprovalsSection;
              });
            },
          ),
          if (showApprovalsSection) ...[
            const Divider(height: 1),
            if (pendingApprovals.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text('No pending approvals'),
              )
            else
              ...pendingApprovals.map((approval) => ListTile(
                title: Text(approval['description'] ?? 'No description'),
                subtitle: Text('Amount: ₹${approval['amount']?.toString() ?? '0.00'}'),
                trailing: Chip(
                  label: Text(approval['status'] ?? 'Pending'),
                  backgroundColor: Colors.orange.shade100,
                ),
              )).toList(),
          ],
        ],
      ),
    );
  }

  void showSpendRequestDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Make Payment'), // ✅ CHANGED: From 'Request Spend Approval'
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _spendAmountController,
              decoration: const InputDecoration(labelText: 'Amount ₹'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _spendDescController,
              decoration: const InputDecoration(labelText: 'Description'),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: _submitSpendRequest,
            child: const Text('Pay Now'), // ✅ CHANGED: From 'Submit'
          ),
        ],
      ),
    );
  }

  void showLinkParentDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Link Parent Account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your parent\'s username to send a connection request:',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _linkParentController,
              decoration: const InputDecoration(labelText: 'Parent Username'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: _linkParentAccount,
            child: const Text('Send Request'),
          ),
        ],
      ),
    );
  }
}

// Debug widget for testing navigation
class ChildDashboardPageDebug extends StatelessWidget {
  const ChildDashboardPageDebug({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Child Dashboard - Debug'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.green, Colors.green.shade300],
          ),
        ),
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.child_care, size: 100, color: Colors.white),
              SizedBox(height: 20),
              Text(
                'Child Dashboard Working!',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 10),
              Text(
                'Debug mode - Flutter app is running correctly',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.white70,
                ),
              ),
              SizedBox(height: 20),
              Text(
                'Navigation successful - Token authentication bypassed',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white60,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}