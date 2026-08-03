import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:minor_pay/services/ApiConfig.dart'; // ✅ Import your ApiConfig

class ChildTransaction {
  final String id;
  final double amount;
  final String description;
  final String direction; // CREDIT or DEBIT
  final String? senderUsername;
  final String? receiverUsername;
  final DateTime timestamp;

  ChildTransaction({
    required this.id,
    required this.amount,
    required this.description,
    required this.direction,
    this.senderUsername,
    this.receiverUsername,
    required this.timestamp,
  });

  factory ChildTransaction.fromJson(Map<String, dynamic> json) {
    return ChildTransaction(
      id: json['id']?.toString() ?? '',
      amount: (json['amount'] is int)
          ? (json['amount'] as int).toDouble()
          : (json['amount'] ?? 0.0),
      description: json['formattedDescription'] ?? json['description'] ?? 'No description',
      direction: json['direction'] ?? 'DEBIT',
      senderUsername: json['senderUsername'],
      receiverUsername: json['receiverUsername'],
      timestamp: DateTime.tryParse(json['timestamp'] ?? '') ?? DateTime.now(),
    );
  }
}

class ChildTransactionsPage extends StatefulWidget {
  const ChildTransactionsPage({Key? key}) : super(key: key);

  @override
  State<ChildTransactionsPage> createState() => _ChildTransactionsPageState();
}

class _ChildTransactionsPageState extends State<ChildTransactionsPage> {
  List<ChildTransaction> transactions = [];
  bool loading = false;
  String error = '';

  // ❌ REMOVED: final String backendUrl = 'http://localhost:8081/api';
  // ✅ NOW: Using ApiConfig for dynamic URLs

  @override
  void initState() {
    super.initState();
    fetchTransactions();
  }

  Future<String?> _getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken');
  }

  Future<void> fetchTransactions() async {
    setState(() {
      loading = true;
      error = '';
    });

    try {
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
      debugPrint('📊 Fetching child transactions using API URL: $apiUrl');

      // 1. Get child profile to extract childId
      final profileRes = await http.get(
        Uri.parse('$apiUrl/child/profile'), // ✅ Dynamic URL
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      debugPrint('📊 Child profile response: ${profileRes.statusCode}');

      if (profileRes.statusCode != 200) {
        debugPrint('❌ Failed to fetch child profile: ${profileRes.body}');
        setState(() {
          error = 'Failed to fetch profile';
          loading = false;
        });
        return;
      }

      final profileData = jsonDecode(profileRes.body);
      final childId = profileData['id'];
      debugPrint('👶 Child ID: $childId');

      // 2. Use parent endpoint with that childId
      final res = await http.get(
        Uri.parse('$apiUrl/parent/transactions/$childId'), // ✅ Dynamic URL
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      debugPrint('📊 Child transactions response: ${res.statusCode}');
      debugPrint('💳 Child transactions data: ${res.body}');

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final List<dynamic> transactionData = data is List ? data : [];

        setState(() {
          transactions = transactionData
              .map((tx) => ChildTransaction.fromJson(tx))
              .toList();
          loading = false;
        });

        debugPrint('✅ Loaded ${transactions.length} child transactions');
      } else {
        debugPrint('❌ Failed to load child transactions: ${res.statusCode} - ${res.body}');
        setState(() {
          error = 'Failed to load transactions';
          loading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Child transactions fetch error: $e');
      setState(() {
        error = 'Failed to load transactions: $e';
        loading = false;
      });
    }
  }

  Widget formatTransaction(ChildTransaction tx) {
    final bool isCredit = tx.direction == 'CREDIT';
    final Color color = isCredit ? Colors.green : Colors.red;
    final String prefix = isCredit ? '+' : '-';
    final String description = isCredit
        ? '(from ${tx.senderUsername ?? "Parent"})'
        : '(to ${tx.receiverUsername ?? "N/A"})';

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      child: ListTile(
        leading: Icon(
          isCredit ? Icons.arrow_downward : Icons.arrow_upward,
          color: color,
        ),
        title: Text(
          '$prefix₹${tx.amount.toStringAsFixed(2)} $description',
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tx.description),
            Text(
              '🕒 ${tx.timestamp.toLocal().toString().split('.')[0]}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        isThreeLine: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Transactions'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: fetchTransactions,
          ),
        ],
      ),
      body: Column(
        children: [
          // ✅ DEBUG INFO SECTION
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            color: Colors.grey.shade50,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.cloud,
                  color: Colors.grey.shade600,
                  size: 14,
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

          // MAIN CONTENT
          Expanded(
            child: RefreshIndicator(
              onRefresh: fetchTransactions,
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : error.isNotEmpty
                  ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.red.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        error,
                        style: TextStyle(
                          color: Colors.red.shade700,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: fetchTransactions,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade600,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              )
                  : transactions.isEmpty
                  ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.receipt_long,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No transactions found',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your transaction history will appear here once you start using the app',
                        style: TextStyle(
                          color: Colors.grey.shade500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: fetchTransactions,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Refresh'),
                      ),
                    ],
                  ),
                ),
              )
                  : ListView.builder(
                itemCount: transactions.length,
                itemBuilder: (context, index) {
                  return formatTransaction(transactions[index]);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
