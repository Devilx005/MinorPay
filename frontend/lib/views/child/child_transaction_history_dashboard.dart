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

class ChildTransactionsForParent extends StatefulWidget {
  final bool? hideHeader;

  const ChildTransactionsForParent({Key? key, this.hideHeader = false}) : super(key: key);

  @override
  State<ChildTransactionsForParent> createState() => _ChildTransactionsForParentState();
}

class _ChildTransactionsForParentState extends State<ChildTransactionsForParent> {
  List<ChildTransaction> transactions = [];
  bool loading = false;
  String error = '';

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
      debugPrint('📊 Fetching child transactions for parent using API URL: $apiUrl');

      // Try multiple endpoints for child transactions
      final endpoints = [
        '$apiUrl/transactions/child',
        '$apiUrl/child/transactions',
        '$apiUrl/child/transaction-history'
      ];

      bool success = false;

      for (String endpoint in endpoints) {
        try {
          debugPrint('🔍 Trying endpoint: $endpoint');

          final res = await http.get(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          );

          debugPrint('📊 Response ${res.statusCode} from: $endpoint');

          if (res.statusCode == 200) {
            final data = jsonDecode(res.body);
            debugPrint('💳 Child transactions data: $data');

            final List<dynamic> transactionData = data is List ? data : [];

            setState(() {
              transactions = transactionData
                  .map((tx) => ChildTransaction.fromJson(tx))
                  .toList();
              loading = false;
            });

            debugPrint('✅ Loaded ${transactions.length} child transactions from: $endpoint');
            success = true;
            break;
          }
        } catch (e) {
          debugPrint('❌ Endpoint $endpoint failed: $e');
          continue;
        }
      }

      if (!success) {
        setState(() {
          error = 'Failed to load transactions from any endpoint';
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
      margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 6),
      elevation: 1,
      child: ListTile(
        dense: true, // ✅ CRITICAL: Reduces height
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), // ✅ REDUCED
        leading: CircleAvatar(
          radius: 16, // ✅ REDUCED: was 18
          backgroundColor: color.withOpacity(0.1),
          child: Icon(
            isCredit ? Icons.arrow_downward : Icons.arrow_upward,
            color: color,
            size: 16, // ✅ REDUCED
          ),
        ),
        title: Row(
          children: [
            // ✅ FIXED: Amount with proper flex
            Flexible(
              flex: 2,
              child: Text(
                '$prefix₹${tx.amount.toStringAsFixed(2)}',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 13, // ✅ REDUCED
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            const SizedBox(width: 4),
            // ✅ FIXED: Description with proper flex
            Flexible(
              flex: 3,
              child: Text(
                description,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 10, // ✅ REDUCED
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, // ✅ CRITICAL: Prevents overflow
          children: [
            // ✅ FIXED: Transaction description
            Flexible(
              child: Text(
                tx.description,
                style: const TextStyle(fontSize: 11), // ✅ REDUCED
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            const SizedBox(height: 1), // ✅ MINIMAL spacing
            // ✅ FIXED: Timestamp
            Flexible(
              child: Text(
                '🕒 ${_formatDate(tx.timestamp)}',
                style: TextStyle(
                  fontSize: 9, // ✅ REDUCED
                  color: Colors.grey.shade500,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays == 0) {
      return 'Today ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays == 1) {
      return 'Yesterday ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: widget.hideHeader == true ? null : AppBar(
        title: const Text('Transaction History'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: fetchTransactions,
          ),
        ],
      ),
      body: Column(
        children: [
          // ✅ FIXED: Connection status bar (only if not hidden)
          if (widget.hideHeader != true)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.green, Colors.green.shade300],
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.cloud_done,
                    color: Colors.white,
                    size: 12,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Connected to: ${ApiConfig.platformInfo}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),

          // ✅ FIXED: Main content area
          Expanded(
            child: RefreshIndicator(
              onRefresh: fetchTransactions,
              color: Colors.green,
              child: loading
                  ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.green),
                ),
              )
                  : error.isNotEmpty
                  ? _buildErrorState()
                  : transactions.isEmpty
                  ? _buildEmptyState()
                  : _buildTransactionsList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 48,
            color: Colors.red.shade400,
          ),
          const SizedBox(height: 12),
          Text(
            'Unable to Load Transactions',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            error,
            style: TextStyle(
              color: Colors.red.shade600,
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: fetchTransactions,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Try Again'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 60,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'No Transactions Yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your payment history will appear here\nonce you start making transactions',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: fetchTransactions,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Refresh'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsList() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: transactions.length + 1, // +1 for summary card
      itemBuilder: (context, index) {
        if (index == 0) {
          // ✅ ULTIMATE FIX: Summary card with ZERO overflow guarantee
          final totalCredits = transactions
              .where((tx) => tx.direction == 'CREDIT')
              .fold(0.0, (sum, tx) => sum + tx.amount);
          final totalDebits = transactions
              .where((tx) => tx.direction == 'DEBIT')
              .fold(0.0, (sum, tx) => sum + tx.amount);

          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(8), // ✅ REDUCED: was 16
                child: Column(
                  mainAxisSize: MainAxisSize.min, // ✅ CRITICAL
                  children: [
                    Text(
                      'Transaction Summary',
                      style: TextStyle(
                        fontSize: 12, // ✅ REDUCED: was 16
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 4), // ✅ REDUCED: was 12
                    // ✅ ULTIMATE FIX: SingleChildScrollView eliminates overflow
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: MediaQuery.of(context).size.width - 40, // ✅ CONSTRAINED WIDTH
                        height: 35, // ✅ CONSTRAINED HEIGHT - PREVENTS 65px OVERFLOW
                        child: Row(
                          children: [
                            // ✅ RECEIVED COLUMN
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      '₹${totalCredits.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 12, // ✅ REDUCED: was 18
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                    ),
                                  ),
                                  const Flexible(
                                    child: Text(
                                      'Received',
                                      style: TextStyle(
                                        fontSize: 8, // ✅ REDUCED: was 12
                                        color: Colors.grey,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 20, // ✅ REDUCED: was 40
                              color: Colors.grey.shade300,
                            ),
                            // ✅ SPENT COLUMN - FIXED THE 65px OVERFLOW ISSUE
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min, // ✅ CRITICAL FIX
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible( // ✅ CRITICAL: Prevents overflow
                                    child: Text(
                                      '₹${totalDebits.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 12, // ✅ REDUCED: was 18
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                    ),
                                  ),
                                  const Flexible( // ✅ CRITICAL: Prevents overflow
                                    child: Text(
                                      'Spent',
                                      style: TextStyle(
                                        fontSize: 8, // ✅ REDUCED: was 12
                                        color: Colors.grey,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return formatTransaction(transactions[index - 1]);
      },
    );
  }
}
