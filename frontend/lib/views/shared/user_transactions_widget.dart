// user_transactions_widget.dart
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/AuthService.dart'; // ✅ REPLACED: Use AuthService instead of ApiConfig

class UserTransactionsWidget extends StatefulWidget {
  final String userId;
  final String currentUser;

  const UserTransactionsWidget({
    Key? key,
    required this.userId,
    required this.currentUser,
  }) : super(key: key);

  @override
  State<UserTransactionsWidget> createState() => _UserTransactionsWidgetState();
}

class _UserTransactionsWidgetState extends State<UserTransactionsWidget> {
  List<Map<String, dynamic>> transactions = [];
  bool loading = false;
  String error = '';

  @override
  void initState() {
    super.initState();
    fetchTransactions();
  }

  @override
  void didUpdateWidget(UserTransactionsWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Refetch when userId changes (equivalent to React useEffect dependency)
    if (oldWidget.userId != widget.userId) {
      fetchTransactions();
    }
  }

  Future<Map<String, String>> _getAuthHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<void> fetchTransactions() async {
    setState(() {
      loading = true;
      error = '';
    });

    try {
      developer.log('🔄 Fetching transactions for user: ${widget.userId}', name: 'minor_pay.transactions');
      developer.log('🔗 Using API: ${AuthService().transactionUrl}/user/${widget.userId}', name: 'minor_pay.transactions'); // ✅ FIXED: Use AuthService

      final headers = await _getAuthHeaders();
      final response = await http.get(
        Uri.parse('${AuthService().transactionUrl}/user/${widget.userId}'), // ✅ FIXED: Use AuthService
        headers: headers,
      ).timeout(const Duration(seconds: 30)); // ✅ ADDED: Timeout

      developer.log('📊 Transaction response: ${response.statusCode}', name: 'minor_pay.transactions'); // ✅ ADDED: Debug log

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<Map<String, dynamic>> transactionList =
        data is List ? data.cast<Map<String, dynamic>>() : [];

        developer.log('✅ Fetched ${transactionList.length} transactions', name: 'minor_pay.transactions');

        setState(() {
          transactions = transactionList;
        });
      } else if (response.statusCode == 401) {
        // ✅ ADDED: Handle session expiry
        developer.log('❌ Authentication failed - session expired', name: 'minor_pay.transactions');
        setState(() {
          error = 'Session expired. Please login again.';
        });
        // Navigate to login if context is available
        if (mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
        }
      } else {
        throw Exception('Failed to fetch transactions: ${response.statusCode}');
      }
    } catch (err) {
      developer.log('❌ Failed to fetch transactions: $err', name: 'minor_pay.transactions');
      setState(() {
        error = 'Failed to load transactions. Backend: ${AuthService().baseUrl}'; // ✅ FIXED: Use AuthService
      });
    } finally {
      setState(() => loading = false);
    }
  }

  // Custom date formatting without intl package (equivalent to JavaScript toLocaleString())
  String formatDate(dynamic timestamp) {
    try {
      DateTime date;
      if (timestamp is String) {
        date = DateTime.parse(timestamp);
      } else if (timestamp is int) {
        date = DateTime.fromMillisecondsSinceEpoch(timestamp);
      } else {
        return 'Invalid Date';
      }

      // Custom formatting to match JavaScript toLocaleString() output
      const List<String> months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];

      final month = months[date.month - 1];
      final day = date.day.toString().padLeft(2, '0');
      final year = date.year.toString();
      final hour = date.hour > 12 ? date.hour - 12 : (date.hour == 0 ? 12 : date.hour);
      final minute = date.minute.toString().padLeft(2, '0');
      final ampm = date.hour >= 12 ? 'PM' : 'AM';

      return '$month $day, $year $hour:$minute $ampm';
    } catch (e) {
      return 'Invalid Date';
    }
  }

  Widget formatTransaction(Map<String, dynamic> txn) {
    const TextStyle creditStyle = TextStyle(
      color: Colors.green,
      fontWeight: FontWeight.bold,
    );

    const TextStyle debitStyle = TextStyle(
      color: Colors.red,
      fontWeight: FontWeight.bold,
    );

    const TextStyle defaultStyle = TextStyle(
      color: Colors.black87,
    );

    // Check if current user received money (CREDIT)
    if (txn['receiverUsername'] == widget.currentUser) {
      return RichText(
        text: TextSpan(
          style: creditStyle,
          children: [
            const TextSpan(text: 'Received '),
            TextSpan(text: '₹${txn['amount']} '),
            const TextSpan(text: 'from '),
            TextSpan(text: '${txn['senderUsername']} '),
            const TextSpan(
              text: '(CREDIT)',
              style: TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    // Check if current user sent money (DEBIT)
    if (txn['senderUsername'] == widget.currentUser) {
      return RichText(
        text: TextSpan(
          style: debitStyle,
          children: [
            const TextSpan(text: 'Sent '),
            TextSpan(text: '₹${txn['amount']} '),
            const TextSpan(text: 'to '),
            TextSpan(text: '${txn['receiverUsername'] ?? 'Unknown'} '),
            const TextSpan(
              text: '(DEBIT)',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    // Default transaction display
    return RichText(
      text: TextSpan(
        style: defaultStyle,
        children: [
          TextSpan(text: '${txn['description'] ?? 'Transaction'} — '),
          TextSpan(
            text: '₹${txn['amount']} ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          TextSpan(text: '(${txn['type'] ?? 'Unknown'})'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Colors.blue.shade50],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ✅ Enhanced header with platform info
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Transaction History',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'User: ${widget.currentUser}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        'Platform: ${AuthService().platformInfo}', // ✅ FIXED: Use AuthService
                        style: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.blue.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: IconButton(
                      onPressed: loading ? null : fetchTransactions,
                      icon: Icon(
                        Icons.refresh,
                        color: Colors.blue.shade700,
                      ),
                      tooltip: 'Refresh Transactions',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Loading State
              if (loading)
                Container(
                  padding: const EdgeInsets.all(40),
                  child: const Center(
                    child: Column(
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text(
                          'Loading transactions...',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                )

              // Error State
              else if (error.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error, color: Colors.red.shade700),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Error Loading Transactions',
                              style: TextStyle(
                                color: Colors.red.shade700,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              error,
                              style: TextStyle(
                                color: Colors.red.shade600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )

              // Empty State
              else if (transactions.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(40),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: const Center(
                      child: Column(
                        children: [
                          Icon(
                            Icons.receipt_long,
                            size: 64,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'No transactions found.',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Transactions will appear here once you start making payments.',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )

                // Transaction List with enhanced design
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Transaction count header
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.receipt, color: Colors.blue.shade700),
                            const SizedBox(width: 8),
                            Text(
                              '${transactions.length} Transaction${transactions.length != 1 ? 's' : ''}',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Transaction list
                      Container(
                        constraints: const BoxConstraints(maxHeight: 400),
                        child: ListView.builder(
                          itemCount: transactions.length,
                          itemBuilder: (context, index) {
                            final txn = transactions[index];
                            final isCredit = txn['receiverUsername'] == widget.currentUser;
                            final isDebit = txn['senderUsername'] == widget.currentUser;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: isCredit
                                    ? Colors.green.shade50
                                    : isDebit
                                    ? Colors.red.shade50
                                    : Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isCredit
                                      ? Colors.green.shade200
                                      : isDebit
                                      ? Colors.red.shade200
                                      : Colors.blue.shade200,
                                ),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(16),
                                leading: Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: isCredit
                                        ? Colors.green.shade100
                                        : isDebit
                                        ? Colors.red.shade100
                                        : Colors.blue.shade100,
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                  child: Icon(
                                    isCredit
                                        ? Icons.arrow_downward
                                        : isDebit
                                        ? Icons.arrow_upward
                                        : Icons.swap_horiz,
                                    color: isCredit
                                        ? Colors.green.shade700
                                        : isDebit
                                        ? Colors.red.shade700
                                        : Colors.blue.shade700,
                                    size: 24,
                                  ),
                                ),
                                title: Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: formatTransaction(txn),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      formatDate(txn['timestamp'] ?? txn['createdAt']),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    if (txn['description'] != null && txn['description'].toString().isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          txn['description'],
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '₹${txn['amount']}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                        color: isCredit
                                            ? Colors.green.shade700
                                            : isDebit
                                            ? Colors.red.shade700
                                            : Colors.black87,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade200,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '#${txn['id']?.toString() ?? 'N/A'}',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
