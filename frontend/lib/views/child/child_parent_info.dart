import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:minor_pay/services/ApiConfig.dart'; // ✅ Import your ApiConfig

class ChildParentInfo extends StatefulWidget {
  const ChildParentInfo({Key? key}) : super(key: key);

  @override
  State<ChildParentInfo> createState() => _ChildParentInfoState();
}

class _ChildParentInfoState extends State<ChildParentInfo> {
  Map<String, dynamic>? parent;
  bool loading = true;
  String? error;

  // ❌ REMOVED: final String backendUrl = 'http://localhost:8081/api';
  // ✅ NOW: Using ApiConfig for dynamic URLs

  @override
  void initState() {
    super.initState();
    fetchParentInfo();
  }

  Future<String?> _getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken');
  }

  Future<void> fetchParentInfo() async {
    try {
      setState(() {
        loading = true;
        error = null;
      });

      final token = await _getStoredToken();
      if (token == null) {
        setState(() {
          error = 'Authentication required';
          loading = false;
        });
        return;
      }

      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('🔧 ChildParentInfo using API URL: $apiUrl');

      final res = await http.get(
        Uri.parse('$apiUrl/child/parent-info'), // ✅ Dynamic URL
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      // Enhanced debug logs
      debugPrint('📊 Parent info API response code: ${res.statusCode}');
      debugPrint('📊 Parent info API response body: ${res.body}');

      if (res.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(res.body);

        if (data['hasParent'] == true) {
          setState(() {
            parent = data;
            error = null;
            loading = false;
          });
          debugPrint('✅ Parent linked and info loaded successfully');
        } else {
          setState(() {
            parent = null;
            error = 'No parent linked to your account';
            loading = false;
          });
          debugPrint('⚠️ API response: No parent linked');
        }
      } else if (res.statusCode == 404) {
        setState(() {
          error = 'No parent linked to your account';
          parent = null;
          loading = false;
        });
        debugPrint('⚠️ 404 No parent linked');
      } else {
        setState(() {
          error = 'Failed to load parent information';
          parent = null;
          loading = false;
        });
        debugPrint('❌ Failed to load parent information with status code: ${res.statusCode}');
      }
    } catch (e) {
      setState(() {
        error = 'Failed to load parent information: $e';
        parent = null;
        loading = false;
      });
      debugPrint('❌ Exception during fetchParentInfo: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (error != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.orange),
              const SizedBox(height: 16),
              Text(
                error!,
                style: const TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              const Text(
                'Ask your parent to link your accounts',
                style: TextStyle(color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: fetchParentInfo,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (parent == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(Icons.person_off, size: 48, color: Colors.grey),
              SizedBox(height: 16),
              Text(
                'Connect with your parent to see their information',
                style: TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person, size: 32, color: Colors.blue),
                const SizedBox(width: 12),
                const Text(
                  'Parent Information',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: fetchParentInfo,
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildInfoRow('Name', parent!['name'] ?? 'N/A'),
            _buildInfoRow('Username', parent!['username'] ?? 'N/A'),
            _buildInfoRow('Email', parent!['email'] ?? 'N/A'),
            if (parent!['balance'] != null)
              _buildInfoRow('Balance', '₹${parent!['balance']}'),

            // ✅ Debug info section
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            Text(
              'Connected to live backend',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }
}
