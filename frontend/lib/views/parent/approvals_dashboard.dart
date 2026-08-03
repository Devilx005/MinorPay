import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:async';
import 'package:minor_pay/services/AuthService.dart'; // ✅ AuthService import

class ApprovalsDashboard extends StatefulWidget {
  const ApprovalsDashboard({Key? key}) : super(key: key);

  @override
  State<ApprovalsDashboard> createState() => _ApprovalsDashboardState();
}

class _ApprovalsDashboardState extends State<ApprovalsDashboard> {
  final AuthService _authService = AuthService(); // ✅ AuthService instance

  List<dynamic> requests = [];
  List<dynamic> approvalHistory = [];
  bool loading = true;
  Set<String> processingIds = {};
  Map<String, dynamic>? profile;
  String activeTab = 'pending';
  Timer? _refreshTimer;

  final String backendUrl = 'http://localhost:8081/api';

  @override
  void initState() {
    super.initState();
    _initializeDashboard();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _initializeDashboard() async {
    await fetchProfile();
    await fetchRequests();
  }

  void _startAutoRefresh() {
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      fetchRequests();
    });
  }

  // ✅ Handle session expired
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

  // ✅ FIXED: Fetch profile using AuthService with /api prefix
  Future<void> fetchProfile() async {
    try {
      final res = await _authService.authenticatedRequest('GET', '/api/parent/profile'); // ✅ FIXED: Added /api prefix

      if (res.statusCode == 200) {
        setState(() => profile = jsonDecode(res.body));
      }
    } on SessionExpiredException catch (e) {
      debugPrint('Session expired: $e');
      _handleSessionExpired();
    } catch (err) {
      debugPrint('❌ Failed to fetch profile: $err');
    }
  }

  // ✅ FIXED: Fetch requests using AuthService with /api prefix
  Future<void> fetchRequests() async {
    try {
      debugPrint('🔄 Fetching approval requests...');
      setState(() => loading = true);

      final res = await _authService.authenticatedRequest('GET', '/api/parent/approval-requests'); // ✅ FIXED: Added /api prefix

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        List<dynamic> requestsData = [];

        if (data is List) {
          requestsData = data;
        } else if (data['requests'] is List) {
          requestsData = data['requests'];
        } else if (data['data'] is List) {
          requestsData = data['data'];
        }

        debugPrint('✅ Processed requests data: ${requestsData.length}');

        final approved = requestsData.where((r) => r['approved'] == true).toList();
        final pending = requestsData.where((r) => r['approved'] != true).toList();

        setState(() {
          requests = requestsData;
          approvalHistory = approved;
        });

        debugPrint('📊 Approval breakdown: ${requestsData.length} total, ${pending.length} pending, ${approved.length} approved');
      }
    } on SessionExpiredException catch (e) {
      debugPrint('Session expired: $e');
      _handleSessionExpired();
    } catch (err) {
      debugPrint('❌ Failed to fetch approval requests: $err');
      setState(() {
        requests = [];
        approvalHistory = [];
      });
    } finally {
      setState(() => loading = false);
    }
  }

  // ✅ FIXED: Handle approval action using AuthService with /api prefix
  Future<void> handleApprovalAction(String requestId, String action) async {
    if (processingIds.contains(requestId)) {
      debugPrint('⏳ Already processing request: $requestId');
      return;
    }

    setState(() {
      processingIds.add(requestId);
    });

    try {
      debugPrint('🔄 ${action == 'approve' ? 'Approving' : 'Rejecting'} request: $requestId');

      final endpoint = action == 'approve'
          ? '/api/parent/approve-spending/$requestId' // ✅ FIXED: Added /api prefix
          : '/api/parent/reject-spending/$requestId'; // ✅ FIXED: Added /api prefix

      final response = await _authService.authenticatedRequest('POST', endpoint);

      if (response.statusCode == 200) {
        debugPrint('✅ Request ${action}ed successfully');
        await fetchRequests(); // Immediate refresh

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Request ${action == 'approve' ? 'approved' : 'rejected'} successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } on SessionExpiredException catch (e) {
      debugPrint('Session expired: $e');
      _handleSessionExpired();
    } catch (err) {
      debugPrint('❌ Failed to $action request: $err');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Failed to $action request'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        processingIds.remove(requestId);
      });
    }
  }

  List<dynamic> get pendingRequests {
    return requests.where((request) => request['approved'] != true).toList();
  }

  // ✅ Logout using AuthService
  void _handleLogout() async {
    await _authService.logout();
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount = pendingRequests.length;
    final approvedCount = approvalHistory.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Approvals Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: fetchRequests,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: Column(
        children: [
          // Stats Cards
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Card(
                    color: pendingCount > 0 ? Colors.orange.shade100 : Colors.green.shade100,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(
                            '$pendingCount',
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                          ),
                          const Text('Pending Requests'),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Card(
                    color: Colors.blue.shade100,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(
                            '$approvedCount',
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                          ),
                          const Text('Approved'),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Tabs
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => setState(() => activeTab = 'pending'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: activeTab == 'pending' ? Colors.blue : Colors.grey.shade300,
                    ),
                    child: Text(
                      'Pending ($pendingCount)',
                      style: TextStyle(
                        color: activeTab == 'pending' ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => setState(() => activeTab = 'history'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: activeTab == 'history' ? Colors.blue : Colors.grey.shade300,
                    ),
                    child: Text(
                      'History ($approvedCount)',
                      style: TextStyle(
                        color: activeTab == 'history' ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Content
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : activeTab == 'pending'
                ? _buildPendingRequests()
                : _buildApprovalHistory(),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingRequests() {
    if (pendingRequests.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 64, color: Colors.green),
            SizedBox(height: 16),
            Text(
              'No pending approval requests',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: pendingRequests.length,
      itemBuilder: (context, index) {
        final request = pendingRequests[index];
        final requestId = request['id']?.toString() ?? '';
        final isProcessing = processingIds.contains(requestId);

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      child: Text(
                        (request['childName']?.toString() ?? 'C')[0].toUpperCase(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            request['childName']?.toString() ?? 'Child',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text('₹${request['amount'] ?? 0}'),
                        ],
                      ),
                    ),
                    if (isProcessing)
                      const CircularProgressIndicator()
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.red),
                            onPressed: () => handleApprovalAction(requestId, 'reject'),
                          ),
                          IconButton(
                            icon: const Icon(Icons.check, color: Colors.green),
                            onPressed: () => handleApprovalAction(requestId, 'approve'),
                          ),
                        ],
                      ),
                  ],
                ),
                if (request['description'] != null) ...[
                  const SizedBox(height: 8),
                  Text(request['description'].toString()),
                ],
                const SizedBox(height: 8),
                Text(
                  '🕒 ${request['timestamp'] != null ? DateTime.tryParse(request['timestamp'])?.toLocal().toString().split('.')[0] ?? 'Just now' : 'Just now'}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildApprovalHistory() {
    if (approvalHistory.isEmpty) {
      return const Center(
        child: Text('Approved requests will appear here'),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: approvalHistory.length,
      itemBuilder: (context, index) {
        final request = approvalHistory[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.green,
              child: Icon(Icons.check, color: Colors.white),
            ),
            title: Text(request['childName']?.toString() ?? 'Child'),
            subtitle: Text(request['description']?.toString() ?? 'No description'),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('₹${request['amount'] ?? 0}'),
                const Text('✅ Approved', style: TextStyle(color: Colors.green)),
              ],
            ),
          ),
        );
      },
    );
  }
}
