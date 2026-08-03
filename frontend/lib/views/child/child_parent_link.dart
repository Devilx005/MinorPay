import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:minor_pay/services/ApiConfig.dart'; // ✅ Import your ApiConfig

class ChildParentLink extends StatefulWidget {
  final VoidCallback? onLinkSuccess;

  const ChildParentLink({Key? key, this.onLinkSuccess}) : super(key: key);

  @override
  State<ChildParentLink> createState() => _ChildParentLinkState();
}

class _ChildParentLinkState extends State<ChildParentLink> {
  final TextEditingController _parentUsernameController = TextEditingController();
  String message = '';
  bool loading = false;
  bool isLinked = false;
  Map<String, dynamic>? currentParent;

  // ❌ REMOVED: final String backendUrl = 'http://localhost:8081/api';
  // ✅ NOW: Using ApiConfig for dynamic URLs

  @override
  void initState() {
    super.initState();
    checkExistingLink();
  }

  @override
  void dispose() {
    _parentUsernameController.dispose();
    super.dispose();
  }

  Future<String?> _getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken');
  }

  Future<void> checkExistingLink() async {
    try {
      final token = await _getStoredToken();
      if (token == null) return;

      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('🔧 ChildParentLink checking existing link: $apiUrl');

      final res = await http.get(
        Uri.parse('$apiUrl/child/parent-info'), // ✅ Dynamic URL
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      debugPrint('📊 Parent info check response: ${res.statusCode}');

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        debugPrint('👥 Parent info data: $data');

        if (data != null && data['name'] != null) {
          setState(() {
            isLinked = true;
            currentParent = data;
          });
        }
      }
    } catch (err) {
      debugPrint('❌ Check existing link error: $err');
      setState(() => isLinked = false);
    }
  }

  Future<void> requestLink() async {
    final parentUsername = _parentUsernameController.text.trim();

    if (parentUsername.isEmpty) {
      setState(() => message = '❌ Please enter parent username');
      return;
    }

    setState(() {
      loading = true;
      message = '';
    });

    try {
      final token = await _getStoredToken();
      if (token == null) {
        setState(() {
          message = '❌ Authentication required';
          loading = false;
        });
        return;
      }

      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('🔗 Requesting parent link to: $parentUsername');
      debugPrint('🔧 Using API URL: $apiUrl');

      final res = await http.post(
        Uri.parse('$apiUrl/child/request-parent-link?parentUsername=$parentUsername'), // ✅ Dynamic URL
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      debugPrint('📊 Link request response: ${res.statusCode}');
      debugPrint('📊 Link request body: ${res.body}');

      if (res.statusCode == 200) {
        setState(() => message = '✅ ${res.body}');
        _parentUsernameController.clear();

        // Check if linking was successful after a delay
        Future.delayed(const Duration(seconds: 1), () async {
          await checkExistingLink();
          if (widget.onLinkSuccess != null) {
            widget.onLinkSuccess!();
          }
        });
      } else {
        final errorData = jsonDecode(res.body);
        if (res.statusCode == 404) {
          setState(() => message = '❌ Parent username not found. Check spelling and try again.');
        } else if (res.statusCode == 400) {
          setState(() => message = '❌ ${errorData['message'] ?? 'Invalid parent account'}');
        } else if (res.statusCode == 409) {
          setState(() => message = '❌ ${errorData['message'] ?? 'Already linked to a parent'}');
        } else {
          setState(() => message = '❌ ${errorData['message'] ?? 'Failed to send link request'}');
        }
      }
    } catch (err) {
      debugPrint('❌ Link request failed: $err');
      setState(() => message = '❌ Failed to send link request. Please try again.');
    } finally {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLinked && currentParent != null) {
      return Card(
        elevation: 4,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: LinearGradient(
              colors: [Colors.green.shade50, Colors.green.shade100],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: Colors.green.shade600,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'Parent Account Linked',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Colors.green.shade100,
                            child: Icon(
                              Icons.person,
                              color: Colors.green.shade600,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Parent: ${currentParent!['name']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                'Username: @${currentParent!['username']}',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: Colors.green.shade600,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'You can now receive money and request spending approvals from your parent!',
                                style: TextStyle(
                                  color: Colors.green.shade700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // ✅ DEBUG INFO
                      const SizedBox(height: 8),
                      Text(
                        'Connected to live backend: ${ApiConfig.platformInfo}',
                        style: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Icon(
                  Icons.link,
                  color: Colors.orange.shade600,
                  size: 28,
                ),
                const SizedBox(width: 12),
                const Text(
                  'Connect with Parent',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Connect your account to your parent\'s GPay Minor account',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),

            // Username Field
            TextField(
              controller: _parentUsernameController,
              decoration: InputDecoration(
                labelText: 'Parent Username',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.person),
                hintText: 'Enter your parent\'s username',
                enabled: !loading,
                errorText: message.startsWith('❌') && message.contains('username') ?
                message.substring(2) : null,
              ),
              onSubmitted: (_) => requestLink(),
            ),
            const SizedBox(height: 24),

            // Submit Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: loading ? null : requestLink,
                icon: loading
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
                    : const Icon(Icons.send),
                label: Text(loading ? 'Sending Request...' : 'Send Connection Request'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade600,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),

            // Message Display
            if (message.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: message.startsWith('✅')
                      ? Colors.green.shade50
                      : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: message.startsWith('✅')
                        ? Colors.green.shade300
                        : Colors.red.shade300,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      message.startsWith('✅') ? Icons.check_circle : Icons.error,
                      color: message.startsWith('✅')
                          ? Colors.green.shade700
                          : Colors.red.shade700,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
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
                ),
              ),
            ],

            // Help Instructions
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '📋 Instructions:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '1. Ask your parent for their GPay Minor username\n'
                        '2. Enter the username exactly as they provided\n'
                        '3. Your parent will receive a connection request\n'
                        '4. Once they approve, you\'ll be linked automatically',
                    style: TextStyle(
                      color: Colors.blue.shade600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            // ✅ DEBUG INFO SECTION
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.cloud,
                    color: Colors.grey.shade600,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Connected to live backend: ${ApiConfig.platformInfo}',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
