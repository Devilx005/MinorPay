// link_child_widget.dart
import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:minor_pay/services/ApiConfig.dart'; // ✅ Import your ApiConfig

class LinkChildWidget extends StatefulWidget {
  final VoidCallback? onLinkSuccess;

  const LinkChildWidget({Key? key, this.onLinkSuccess}) : super(key: key);

  @override
  State<LinkChildWidget> createState() => _LinkChildWidgetState();
}

class _LinkChildWidgetState extends State<LinkChildWidget> {
  final TextEditingController _usernameController = TextEditingController();
  String message = '';
  List<Map<String, dynamic>> requests = [];
  String? processing;
  bool isLoading = false;

  // ❌ REMOVED: final String baseUrl = 'http://localhost:8081/api';
  // ✅ NOW: Using ApiConfig for dynamic URLs

  @override
  void initState() {
    super.initState();
    fetchRequests();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<Map<String, String>> _getAuthHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<void> handleLink() async {
    setState(() => message = '');

    if (_usernameController.text.trim().isEmpty) {
      setState(() => message = '❌ Please enter a valid child username.');
      return;
    }

    setState(() => isLoading = true);

    try {
      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('🔗 Linking child using API URL: $apiUrl');

      final headers = await _getAuthHeaders();
      final response = await http.post(
        Uri.parse('$apiUrl/parent/link-child'), // ✅ Dynamic URL
        headers: headers,
        body: jsonEncode({
          'childUsername': _usernameController.text.trim(),
        }),
      );

      debugPrint('📊 Link child response: ${response.statusCode}');

      if (response.statusCode == 200) {
        setState(() {
          message = '✅ Child linked successfully!';
          _usernameController.clear();
        });

        Timer(const Duration(milliseconds: 500), () {
          fetchRequests();
          if (widget.onLinkSuccess != null) {
            widget.onLinkSuccess!();
          }
        });
      } else {
        final errorData = jsonDecode(response.body);
        final errorMsg = errorData['message'] ?? errorData.toString();
        debugPrint('❌ Link child failed: $errorMsg');
        setState(() => message = '❌ $errorMsg');
      }
    } catch (err) {
      developer.log('❌ Failed to link child: $err', name: 'minor_pay.link');
      setState(() => message = '❌ Failed to link child.');
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> fetchRequests() async {
    try {
      developer.log('🔄 Fetching link requests...', name: 'minor_pay.link');

      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('📊 Fetching link requests using API URL: $apiUrl');

      final headers = await _getAuthHeaders();
      final response = await http.get(
        Uri.parse('$apiUrl/parent/link-requests'), // ✅ Dynamic URL
        headers: headers,
      );

      debugPrint('📊 Link requests response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        developer.log('📝 Link requests response: $data', name: 'minor_pay.link');

        List<Map<String, dynamic>> allRequests = [];
        if (data is List) {
          allRequests = data.cast<Map<String, dynamic>>();

          // Debug logging for each request
          for (int i = 0; i < allRequests.length; i++) {
            final req = allRequests[i];
            developer.log('📝 Request ${i + 1}: $req', name: 'minor_pay.link');
            developer.log('  - ID: ${req['id']}, approved: ${req['approved']}', name: 'minor_pay.link');
            if (req['child'] != null) {
              developer.log('  - child.username: "${req['child']['username']}"', name: 'minor_pay.link');
            }
          }
        }

        // Filter out approved requests (only show pending)
        final pendingRequests = allRequests.where((req) => !(req['approved'] ?? false)).toList();
        developer.log('🔄 Filtered: ${allRequests.length} total → ${pendingRequests.length} pending', name: 'minor_pay.link');

        setState(() {
          requests = pendingRequests;
        });
      } else {
        throw Exception('Failed to fetch requests: ${response.statusCode}');
      }
    } catch (err) {
      developer.log('❌ Failed to fetch link requests: $err', name: 'minor_pay.link');
      setState(() => requests = []);
    }
  }

  Future<void> handleApprove(int requestId) async {
    setState(() {
      processing = requestId.toString();
      message = '';
    });

    try {
      developer.log('🔄 Approving request ID: $requestId...', name: 'minor_pay.link');

      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('✅ Approving request using API URL: $apiUrl');

      final headers = await _getAuthHeaders();
      final response = await http.post(
        Uri.parse('$apiUrl/parent/approve-link-request/$requestId'), // ✅ Dynamic URL
        headers: headers,
      );

      debugPrint('📊 Approve request response: ${response.statusCode}');

      if (response.statusCode == 200) {
        developer.log('✅ Approval response: ${response.body}', name: 'minor_pay.link');
        setState(() {
          message = '✅ Request approved successfully!';
          // Immediately remove approved request from UI
          requests = requests.where((req) => req['id'] != requestId).toList();
        });

        developer.log('🔄 Removed request $requestId from UI. Remaining: ${requests.length}', name: 'minor_pay.link');

        // Refresh after approval to update badge
        Timer(const Duration(seconds: 1), () {
          developer.log('🔄 Refreshing to update badge...', name: 'minor_pay.link');
          fetchRequests();

          // Call parent refresh to update badge
          if (widget.onLinkSuccess != null) {
            Timer(const Duration(milliseconds: 500), () {
              widget.onLinkSuccess!();
            });
          }
        });
      } else {
        throw Exception('Approval failed: ${response.statusCode}');
      }
    } catch (err) {
      developer.log('❌ Approval failed: $err', name: 'minor_pay.link');
      final errorMsg = 'Failed to approve request';
      setState(() => message = '❌ $errorMsg');
    } finally {
      setState(() => processing = null);
    }
  }

  Future<void> handleReject(int requestId) async {
    setState(() {
      processing = requestId.toString();
      message = '';
    });

    try {
      developer.log('🔄 Rejecting request $requestId...', name: 'minor_pay.link');

      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('❌ Rejecting request using API URL: $apiUrl');

      final headers = await _getAuthHeaders();
      final response = await http.delete(
        Uri.parse('$apiUrl/parent/reject-link-request/$requestId'), // ✅ Dynamic URL
        headers: headers,
      );

      debugPrint('📊 Reject request response: ${response.statusCode}');

      if (response.statusCode == 200) {
        developer.log('✅ Rejection response: ${response.body}', name: 'minor_pay.link');
        setState(() {
          message = '✅ Request rejected.';
          // Immediately remove rejected request from UI
          requests = requests.where((req) => req['id'] != requestId).toList();
        });

        Timer(const Duration(seconds: 1), () {
          fetchRequests();
          if (widget.onLinkSuccess != null) {
            widget.onLinkSuccess!();
          }
        });
      } else {
        throw Exception('Rejection failed: ${response.statusCode}');
      }
    } catch (err) {
      developer.log('❌ Rejection failed: $err', name: 'minor_pay.link');
      setState(() => message = '❌ Failed to reject request');
    } finally {
      setState(() => processing = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Link Child Account',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            // Direct Link Section
            TextField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: 'Child Username',
                hintText: 'Enter child username to link directly',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person_add),
              ),
            ),
            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isLoading ? null : handleLink,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: isLoading
                    ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
                    : const Text('Link Child'),
              ),
            ),

            const SizedBox(height: 24),

            // Pending Requests Section
            const Text(
              'Pending Link Requests',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            // ✅ DEBUG INFO SECTION
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.cloud,
                    color: Colors.grey.shade600,
                    size: 12,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Live backend: ${ApiConfig.platformInfo}',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),

            if (requests.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Center(
                  child: Column(
                    children: [
                      Icon(Icons.inbox, size: 48, color: Colors.grey),
                      SizedBox(height: 8),
                      Text(
                        'No pending link requests',
                        style: TextStyle(color: Colors.grey),
                      ),
                      Text(
                        'All requests have been processed',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              )
            else
              Column(
                children: requests.map((request) {
                  final requestId = request['id'];
                  final childInfo = request['child'];
                  final childUsername = childInfo?['username'] ?? 'Unknown';
                  final childName = childInfo?['name'] ?? 'Unknown Child';
                  final isProcessing = processing == requestId.toString();

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Colors.orange,
                        child: Icon(Icons.child_care, color: Colors.white),
                      ),
                      title: Text(childName),
                      subtitle: Text('Username: $childUsername'),
                      trailing: isProcessing
                          ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                          : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => handleApprove(requestId),
                            icon: const Icon(Icons.check_circle),
                            color: Colors.green,
                            tooltip: 'Approve',
                          ),
                          IconButton(
                            onPressed: () => handleReject(requestId),
                            icon: const Icon(Icons.cancel),
                            color: Colors.red,
                            tooltip: 'Reject',
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),

            // Message Display
            if (message.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: message.startsWith('✅')
                      ? Colors.green.shade50
                      : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: message.startsWith('✅')
                        ? Colors.green.shade200
                        : Colors.red.shade200,
                  ),
                ),
                child: Text(
                  message,
                  style: TextStyle(
                    color: message.startsWith('✅')
                        ? Colors.green.shade700
                        : Colors.red.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
