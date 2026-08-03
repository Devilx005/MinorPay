import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:minor_pay/services/ApiConfig.dart';

class ChildTransactionsForParent extends StatefulWidget {
  final bool hideHeader;

  const ChildTransactionsForParent({Key? key, this.hideHeader = false}) : super(key: key);

  @override
  State<ChildTransactionsForParent> createState() => _ChildTransactionsForParentState();
}

class _ChildTransactionsForParentState extends State<ChildTransactionsForParent> {
  List<dynamic> transactions = [];
  bool loading = false;
  String error = '';
  String filter = 'all';

  @override
  void initState() {
    super.initState();
    fetchChildTransactions();
  }

  Future<String?> _getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken');
  }

  Future<void> fetchChildTransactions() async {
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

      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('📊 Fetching child transactions for parent using API URL: $apiUrl');

      final endpoints = [
        '$apiUrl/transactions/child',
        '$apiUrl/child/transactions',
        '$apiUrl/child/transaction-history',
      ];

      http.Response? res;
      String? workingEndpoint;

      for (String endpoint in endpoints) {
        try {
          debugPrint('🔍 Trying endpoint: $endpoint');
          res = await http.get(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          );

          debugPrint('📊 Response ${res.statusCode} from: $endpoint');

          if (res.statusCode == 200) {
            workingEndpoint = endpoint;
            break;
          }
        } catch (e) {
          debugPrint('❌ Endpoint $endpoint failed: $e');
          continue;
        }
      }

      if (res != null && res.statusCode == 200) {
        final data = jsonDecode(res.body);
        debugPrint('💳 Child transactions data: $data');

        List<dynamic> transactionList = [];

        if (data is List) {
          transactionList = data;
        } else if (data['transactions'] is List) {
          transactionList = data['transactions'];
        } else if (data['data'] is List) {
          transactionList = data['data'];
        }

        setState(() {
          transactions = transactionList;
          loading = false;
        });

        debugPrint('✅ Loaded ${transactions.length} child transactions from: $workingEndpoint');
      } else {
        debugPrint('❌ All endpoints failed. Last response: ${res?.statusCode}');
        setState(() {
          error = 'Failed to load child transactions (${res?.statusCode ?? 'Unknown'})';
          loading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Child transactions fetch error: $e');
      setState(() {
        error = 'Network error: $e';
        loading = false;
      });
    }
  }

  List<dynamic> get filteredTransactions {
    if (filter == 'all') return transactions;
    return transactions.where((tx) => tx['direction']?.toString().toLowerCase() == filter.toLowerCase()).toList();
  }

  Widget formatTransaction(Map<String, dynamic> tx) {
    final bool isCredit = tx['direction']?.toString().toUpperCase() == 'CREDIT';
    final Color color = isCredit ? Colors.green : Colors.red;
    final String prefix = isCredit ? '+' : '-';
    final String description = tx['formattedDescription'] ?? (isCredit ? 'Money Received' : 'Money Spent');
    final String amount = tx['amount']?.toString() ?? '0';
    final String rawDescription = tx['description']?.toString() ?? 'No description';

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      elevation: 3,
      child: InkWell(
        onTap: () {
          _showTransactionDetails(tx);
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Icon(
                  isCredit ? Icons.add_circle_outline : Icons.remove_circle_outline,
                  color: color,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      description,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      rawDescription,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 14,
                          color: Colors.grey.shade500,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _formatTimestamp(tx['timestamp']),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$prefix₹$amount',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  if (tx['status'] != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: _getStatusColor(tx['status']).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        tx['status'].toString().toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: _getStatusColor(tx['status']),
                        ),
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

  Color _getStatusColor(dynamic status) {
    switch (status?.toString().toLowerCase()) {
      case 'completed':
      case 'approved':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'failed':
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return 'Unknown time';

    try {
      DateTime dateTime;
      if (timestamp is String) {
        dateTime = DateTime.parse(timestamp);
      } else {
        return 'Unknown time';
      }

      final now = DateTime.now();
      final diff = now.difference(dateTime);

      if (diff.inDays == 0) {
        return 'Today ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
      } else if (diff.inDays == 1) {
        return 'Yesterday';
      } else if (diff.inDays < 7) {
        return '${diff.inDays} days ago';
      } else {
        return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
      }
    } catch (e) {
      return 'Unknown time';
    }
  }

  void _showTransactionDetails(Map<String, dynamic> transaction) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            transaction['formattedDescription'] ?? 'Transaction Details',
            style: const TextStyle(fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Amount', '₹${transaction['amount'] ?? 0}'),
              _buildDetailRow('Type', transaction['direction'] ?? 'Unknown'),
              _buildDetailRow('Description', transaction['description'] ?? 'No description'),
              _buildDetailRow('Date', _formatTimestamp(transaction['timestamp'])),
              if (transaction['status'] != null)
                _buildDetailRow('Status', transaction['status'].toString()),
              if (transaction['id'] != null)
                _buildDetailRow('Transaction ID', transaction['id'].toString()),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = filter == value;
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: isSelected ? Colors.white : Colors.grey.shade700,
        ),
      ),
      selected: isSelected,
      onSelected: (selected) => setState(() => filter = value),
      backgroundColor: Colors.grey.shade200,
      selectedColor: Colors.green,
      checkmarkColor: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredTxns = filteredTransactions;

    return Column(
      children: [
        if (!widget.hideHeader)
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.history, color: Colors.green.shade600),
                const SizedBox(width: 8),
                const Text(
                  'Child Transactions',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: fetchChildTransactions,
                  tooltip: 'Refresh',
                ),
              ],
            ),
          ),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Container(
            padding: const EdgeInsets.all(6),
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
        ),

        if (transactions.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _buildFilterChip('All', 'all'),
                const SizedBox(width: 8),
                _buildFilterChip('Received', 'credit'),
                const SizedBox(width: 8),
                _buildFilterChip('Spent', 'debit'),
              ],
            ),
          ),

        Expanded(
          child: RefreshIndicator(
            onRefresh: fetchChildTransactions,
            child: loading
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
                      color: Colors.red.shade300,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Unable to load transactions',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      error,
                      style: TextStyle(color: Colors.red.shade600),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: fetchChildTransactions,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            )
                : filteredTxns.isEmpty
                ? Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 64,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      transactions.isEmpty
                          ? 'No transactions found'
                          : filter == 'all'
                          ? 'No transactions'
                          : 'No $filter transactions',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      transactions.isEmpty
                          ? 'Transaction history will appear here when available.'
                          : 'Try selecting a different filter.',
                      style: TextStyle(color: Colors.grey.shade500),
                      textAlign: TextAlign.center,
                    ),
                    if (filter != 'all' && transactions.isNotEmpty)
                      TextButton(
                        onPressed: () => setState(() => filter = 'all'),
                        child: const Text('Show All Transactions'),
                      ),
                  ],
                ),
              ),
            )
                : ListView.builder(
              itemCount: filteredTxns.length,
              itemBuilder: (context, index) {
                return formatTransaction(filteredTxns[index]);
              },
            ),
          ),
        ),

        if (transactions.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem(
                  'Total',
                  transactions.length.toString(),
                  Colors.blue,
                ),
                _buildSummaryItem(
                  'Received',
                  transactions.where((t) => t['direction'] == 'CREDIT').length.toString(),
                  Colors.green,
                ),
                _buildSummaryItem(
                  'Spent',
                  transactions.where((t) => t['direction'] == 'DEBIT').length.toString(),
                  Colors.red,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSummaryItem(String label, String count, Color color) {
    return Column(
      children: [
        Text(
          count,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }
}
