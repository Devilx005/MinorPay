import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:minor_pay/services/ApiConfig.dart'; // ✅ Import your ApiConfig

class ChildList extends StatefulWidget {
  final List<dynamic> children;

  const ChildList({Key? key, required this.children}) : super(key: key);

  @override
  State<ChildList> createState() => _ChildListState();
}

class _ChildListState extends State<ChildList> {
  String? expandedChild;
  List<dynamic> transactions = [];
  bool loading = false;
  String error = '';

  // ❌ REMOVED: final String backendUrl = 'http://localhost:8081/api';
  // ✅ NOW: Using ApiConfig for dynamic URLs

  Future<String?> _getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken');
  }

  Future<void> handleToggleTransactions(String username) async {
    if (expandedChild == username) {
      setState(() => expandedChild = null);
      return;
    }

    setState(() {
      expandedChild = username;
      loading = true;
      transactions = [];
      error = '';
    });

    try {
      final token = await _getStoredToken();
      if (token == null) {
        setState(() {
          error = '❌ Authentication required';
          loading = false;
        });
        return;
      }

      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('🔧 ChildList using API URL: $apiUrl');

      final res = await http.get(
        Uri.parse('$apiUrl/parent/child-transactions/$username'), // ✅ Dynamic URL
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      debugPrint('📊 Child transactions response: ${res.statusCode} for $username');

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        debugPrint('💳 Child transactions data: $data');

        List<dynamic> transactionData = [];

        if (data is List) {
          transactionData = data;
        } else if (data['transactions'] is List) {
          transactionData = data['transactions'];
        } else if (data['data'] is List) {
          transactionData = data['data'];
        }

        setState(() {
          transactions = transactionData;
          loading = false;
        });
      } else {
        debugPrint('❌ Child transactions failed: ${res.statusCode} - ${res.body}');
        setState(() {
          error = '❌ Failed to load transactions';
          loading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Child transactions error: $e');
      setState(() {
        error = '❌ Failed to load transactions: $e';
        transactions = [];
        loading = false;
      });
    }
  }

  Widget formatTransaction(Map<String, dynamic> tx, String childUsername) {
    final bool isCredit = tx['receiverUsername'] == childUsername;
    final Color color = isCredit ? Colors.green : Colors.red;
    final String prefix = isCredit ? '+' : '-';

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: Icon(
          isCredit ? Icons.arrow_downward : Icons.arrow_upward,
          color: color,
        ),
        title: Text(
          '$prefix₹${tx['amount'] ?? 0}',
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(tx['description'] ?? 'No description'),
        trailing: Text(
          _formatDate(tx['timestamp'] ?? ''),
          style: const TextStyle(fontSize: 12),
        ),
      ),
    );
  }

  String _formatDate(String timestamp) {
    try {
      final date = DateTime.parse(timestamp);
      return '${date.month}/${date.day} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final childArray = widget.children is List ? widget.children : [];

    if (childArray.isEmpty) {
      return const Card(
        margin: EdgeInsets.all(16),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'No children linked yet.',
            style: TextStyle(fontSize: 16),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      children: childArray.map<Widget>((child) {
        final String username = child['username'] ?? '';
        final String name = child['name'] ?? 'Unknown';
        final bool isExpanded = expandedChild == username;

        return Card(
          margin: const EdgeInsets.all(8),
          child: Column(
            children: [
              ListTile(
                leading: CircleAvatar(
                  child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?'),
                ),
                title: Text(name),
                subtitle: Text('@$username'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '₹${child['balance'] ?? 0}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Icon(isExpanded ? Icons.expand_less : Icons.expand_more),
                  ],
                ),
                onTap: () => handleToggleTransactions(username),
              ),
              if (isExpanded)
                Container(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Recent Transactions',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (loading)
                        const Center(child: CircularProgressIndicator())
                      else if (error.isNotEmpty)
                        Text(error, style: const TextStyle(color: Colors.red))
                      else if (transactions.isEmpty)
                          const Text('No transactions found.')
                        else
                          Column(
                            children: transactions
                                .take(5)
                                .map<Widget>((tx) => formatTransaction(tx, username))
                                .toList(),
                          ),
                    ],
                  ),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
