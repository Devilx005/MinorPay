import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/AuthService.dart';

class ParentTransaction {
  final String id;
  final String type;
  final double amount;
  final String description;
  final String? childName;
  final DateTime timestamp;
  final String status;

  ParentTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.description,
    this.childName,
    required this.timestamp,
    required this.status,
  });

  factory ParentTransaction.fromJson(Map<String, dynamic> json) {
    return ParentTransaction(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'TRANSFER_TO_CHILD',
      amount: (json['amount'] is int)
          ? (json['amount'] as int).toDouble()
          : (json['amount'] ?? 0),
      description: json['description']?.toString() ?? 'No description',
      childName: json['childName']?.toString(),
      timestamp: DateTime.tryParse(json['timestamp']?.toString() ?? '') ?? DateTime.now(),
      status: json['status']?.toString() ?? 'completed',
    );
  }
}

class ParentTransactionsPage extends StatefulWidget {
  const ParentTransactionsPage({Key? key}) : super(key: key);

  @override
  State<ParentTransactionsPage> createState() => _ParentTransactionsPageState();
}

class _ParentTransactionsPageState extends State<ParentTransactionsPage> {
  bool isLoading = true;
  String? error;
  List<ParentTransaction> transactions = [];

  String filter = 'all'; // all, transfers, deposits, approvals
  String sortBy = 'date'; // date or amount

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
      isLoading = true;
      error = null;
    });

    try {
      final token = await _getStoredToken();
      if (token == null) {
        setState(() {
          error = 'Authentication token not found, please login.';
          isLoading = false;
        });
        return;
      }

      // ✅ FIXED: Await the transactionUrl before using it
      final transactionUrl = await AuthService().transactionUrl;
      debugPrint('🔗 Fetching transactions from: $transactionUrl/parent');

      final res = await http.get(
        Uri.parse('$transactionUrl/parent'), // ✅ FIXED: Use awaited URL
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 30));

      debugPrint('📊 Transactions response: ${res.statusCode} - "${res.body}"');

      if (res.statusCode == 401) {
        setState(() {
          error = 'Session expired. Please login again.';
          isLoading = false;
        });
        if (mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil(
            '/',
                (Route<dynamic> route) => false,
          );
        }
        return;
      }

      if (res.statusCode != 200) {
        setState(() {
          error = 'Failed to load transactions: Server responded ${res.statusCode}';
          isLoading = false;
        });
        return;
      }

      final data = jsonDecode(res.body);

      List<dynamic> rawList = [];
      if (data is List) {
        rawList = data;
      } else if (data['transactions'] != null && data['transactions'] is List) {
        rawList = data['transactions'];
      } else if (data['data'] != null && data['data'] is List) {
        rawList = data['data'];
      }

      final loadedTransactions = rawList
          .map((item) => ParentTransaction.fromJson(item as Map<String, dynamic>))
          .toList();

      setState(() {
        transactions = loadedTransactions;
        isLoading = false;
      });

      debugPrint('✅ Loaded ${transactions.length} transactions from API');

    } catch (e) {
      debugPrint('❌ Transaction fetch error: $e');
      setState(() {
        error = 'Failed to load transactions: $e\nShowing sample data.';
        transactions = generateMockTransactions();
        isLoading = false;
      });
    }
  }

  List<ParentTransaction> generateMockTransactions() {
    final now = DateTime.now();
    return [
      ParentTransaction(
          id: 'mock1',
          type: 'TRANSFER_TO_CHILD',
          amount: 500.0,
          description: 'Money transfer to Child One',
          childName: 'Child One',
          timestamp: now.subtract(const Duration(days: 2)),
          status: 'completed'),
      ParentTransaction(
          id: 'mock2',
          type: 'TRANSFER_TO_CHILD',
          amount: 200.0,
          description: 'Weekly allowance transfer',
          childName: 'Child One',
          timestamp: now.subtract(const Duration(days: 7)),
          status: 'completed'),
      ParentTransaction(
          id: 'mock3',
          type: 'WALLET_DEPOSIT',
          amount: 1000.0,
          description: 'Wallet top-up from bank',
          timestamp: now.subtract(const Duration(days: 10)),
          status: 'completed'),
      ParentTransaction(
          id: 'mock4',
          type: 'APPROVAL_PROCESSED',
          amount: 75.0,
          description: 'Approved child spending for school supplies',
          childName: 'Child One',
          timestamp: now.subtract(const Duration(days: 5)),
          status: 'approved'),
    ];
  }

  List<ParentTransaction> get filteredAndSortedTransactions {
    var filtered = transactions;

    if (filter == 'transfers') {
      filtered = filtered.where((t) => t.type == 'TRANSFER_TO_CHILD').toList();
    } else if (filter == 'deposits') {
      filtered = filtered.where((t) => t.type == 'WALLET_DEPOSIT').toList();
    } else if (filter == 'approvals') {
      filtered = filtered.where((t) => t.type == 'APPROVAL_PROCESSED').toList();
    }

    filtered.sort((a, b) {
      if (sortBy == 'amount') {
        return b.amount.compareTo(a.amount);
      }
      return b.timestamp.compareTo(a.timestamp);
    });

    return filtered;
  }

  IconData getIconForType(String type) {
    switch (type) {
      case 'TRANSFER_TO_CHILD':
        return Icons.send;
      case 'WALLET_DEPOSIT':
        return Icons.account_balance_wallet;
      case 'APPROVAL_PROCESSED':
        return Icons.verified;
      default:
        return Icons.receipt_long;
    }
  }

  Color getColorForType(String type) {
    switch (type) {
      case 'TRANSFER_TO_CHILD':
        return Colors.orange.shade100;
      case 'WALLET_DEPOSIT':
        return Colors.green.shade100;
      case 'APPROVAL_PROCESSED':
        return Colors.blue.shade100;
      default:
        return Colors.grey.shade100;
    }
  }

  Color getBorderColorForType(String type) {
    switch (type) {
      case 'TRANSFER_TO_CHILD':
        return Colors.orange;
      case 'WALLET_DEPOSIT':
        return Colors.green;
      case 'APPROVAL_PROCESSED':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  String formatDate(DateTime dateTime) {
    return '${dateTime.day.toString().padLeft(2, '0')}/${dateTime.month.toString().padLeft(2, '0')}/${dateTime.year}';
  }

  String formatTime(DateTime dateTime) {
    return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  String getTypeDisplayName(String type) {
    switch (type) {
      case 'TRANSFER_TO_CHILD':
        return 'Transfer to Child';
      case 'WALLET_DEPOSIT':
        return 'Wallet Deposit';
      case 'APPROVAL_PROCESSED':
        return 'Approval Processed';
      default:
        return type.replaceAll('_', ' ').toLowerCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredList = filteredAndSortedTransactions;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Parent Transactions'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: fetchTransactions,
            tooltip: 'Refresh Transactions',
          ),
        ],
      ),
      body: Column(
        children: [
          // Header with summary and API info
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
                  // Summary Cards
                  Row(
                    children: [
                      Expanded(
                        child: _buildSummaryCard(
                          'Total Transactions',
                          '${transactions.length}',
                          Icons.receipt_long,
                          Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildSummaryCard(
                          'Total Amount',
                          '₹${transactions.fold<double>(0, (sum, tx) => sum + tx.amount).toStringAsFixed(0)}',
                          Icons.account_balance_wallet,
                          Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // API Status
                  Text(
                    'Platform: ${AuthService().platformInfo}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Error message
          if (error != null)
            Container(
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning, color: Colors.red.shade700, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      error!,
                      style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

          // Filters and Sort
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Filter Dropdown
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: DropdownButton<String>(
                      value: filter,
                      isExpanded: true,
                      underline: const SizedBox(),
                      onChanged: (value) {
                        if (value != null) setState(() => filter = value);
                      },
                      items: [
                        DropdownMenuItem(value: 'all', child: Text('All (${transactions.length})')),
                        DropdownMenuItem(
                          value: 'transfers',
                          child: Text('Transfers (${transactions.where((t) => t.type == 'TRANSFER_TO_CHILD').length})'),
                        ),
                        DropdownMenuItem(
                          value: 'deposits',
                          child: Text('Deposits (${transactions.where((t) => t.type == 'WALLET_DEPOSIT').length})'),
                        ),
                        DropdownMenuItem(
                          value: 'approvals',
                          child: Text('Approvals (${transactions.where((t) => t.type == 'APPROVAL_PROCESSED').length})'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Sort Dropdown
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: DropdownButton<String>(
                      value: sortBy,
                      isExpanded: true,
                      underline: const SizedBox(),
                      onChanged: (value) {
                        if (value != null) setState(() => sortBy = value);
                      },
                      items: const [
                        DropdownMenuItem(value: 'date', child: Text('Sort by Date')),
                        DropdownMenuItem(value: 'amount', child: Text('Sort by Amount')),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Transactions List
          Expanded(
            child: isLoading
                ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Loading transactions...'),
                ],
              ),
            )
                : filteredList.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  Text(
                    'No transactions found',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    filter == 'all' ? 'No transactions yet' : 'No ${filter} transactions',
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ],
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: filteredList.length,
              itemBuilder: (context, index) {
                final tx = filteredList[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: getColorForType(tx.type),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: getBorderColorForType(tx.type),
                      width: 1,
                    ),
                  ),
                  // 🎯 ULTIMATE FIX: Replace ListTile with Custom Layout
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        // Leading icon
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: getBorderColorForType(tx.type).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(25),
                          ),
                          child: Icon(
                            getIconForType(tx.type),
                            color: getBorderColorForType(tx.type),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 16),

                        // Main content
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Title
                              Text(
                                tx.description,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 8),

                              // Tags row
                              Wrap(
                                spacing: 8,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: getBorderColorForType(tx.type).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      getTypeDisplayName(tx.type),
                                      style: TextStyle(
                                        color: getBorderColorForType(tx.type),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  if (tx.childName != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.blue.shade50,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        tx.childName!,
                                        style: TextStyle(
                                          color: Colors.blue.shade700,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),

                              // Date
                              Text(
                                '${formatDate(tx.timestamp)} at ${formatTime(tx.timestamp)}',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Trailing amount and status
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '₹${tx.amount.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: getBorderColorForType(tx.type),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: tx.status == 'completed' ? Colors.green.shade100 : Colors.orange.shade100,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                tx.status.toUpperCase(),
                                style: TextStyle(
                                  color: tx.status == 'completed' ? Colors.green.shade700 : Colors.orange.shade700,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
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
    );
  }

  Widget _buildSummaryCard(String title, String value, IconData icon, Color textColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: textColor, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: textColor,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              color: textColor.withOpacity(0.8),
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
