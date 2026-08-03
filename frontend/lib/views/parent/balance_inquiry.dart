import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:minor_pay/services/ApiConfig.dart';// ✅ Import your ApiConfig

class BalanceInquiry extends StatefulWidget {
  const BalanceInquiry({Key? key}) : super(key: key);

  @override
  State<BalanceInquiry> createState() => _BalanceInquiryState();
}

class _BalanceInquiryState extends State<BalanceInquiry> {
  double? balance;
  List<dynamic> transactions = [];
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    fetchBalance();
  }

  Future<String?> _getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken');
  }

  Future<void> fetchBalance() async {
    setState(() => isLoading = true);

    try {
      final token = await _getStoredToken();
      if (token == null) {
        debugPrint('❌ No token found');
        return;
      }

      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('🔧 BalanceInquiry using API URL: $apiUrl');

      final responses = await Future.wait([
        http.get(
          Uri.parse('$apiUrl/parent/balance'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        ),
        http.get(
          Uri.parse('$apiUrl/parent/my-transactions'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        ),
      ]);

      final balanceRes = responses[0];
      final transactionsRes = responses[1];

      debugPrint('📊 Balance response: ${balanceRes.statusCode}');
      debugPrint('📊 Transactions response: ${transactionsRes.statusCode}');

      if (balanceRes.statusCode == 200) {
        final balanceData = jsonDecode(balanceRes.body);
        debugPrint('💰 Balance data: $balanceData');
        setState(() {
          balance = (balanceData['balance'] is int)
              ? (balanceData['balance'] as int).toDouble()
              : (balanceData['balance'] ?? 0.0);
        });
      } else {
        debugPrint('❌ Balance fetch failed: ${balanceRes.statusCode} - ${balanceRes.body}');
      }

      if (transactionsRes.statusCode == 200) {
        final transactionsData = jsonDecode(transactionsRes.body);
        debugPrint('💳 Transactions data: $transactionsData');
        if (transactionsData['transactions'] is List) {
          setState(() {
            transactions = (transactionsData['transactions'] as List).take(5).toList();
          });
        }
      } else {
        debugPrint('❌ Transactions fetch failed: ${transactionsRes.statusCode} - ${transactionsRes.body}');
      }
    } catch (error) {
      debugPrint('❌ Failed to fetch balance: $error');
      setState(() => balance = 0.0);
    } finally {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(16),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Balance Inquiry',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: fetchBalance,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Balance Display
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Colors.blue, Colors.lightBlue],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  const Text(
                    'Current Balance',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (isLoading)
                    const CircularProgressIndicator(color: Colors.white)
                  else
                    Text(
                      balance != null
                          ? '₹${balance!.toStringAsFixed(2)}'
                          : 'Error loading balance',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Recent Transactions
            if (transactions.isNotEmpty) ...[
              const Text(
                'Recent Transactions',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              ...transactions.map((tx) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.blue.shade100,
                    child: const Icon(Icons.account_balance_wallet, color: Colors.blue),
                  ),
                  title: Text(tx['description'] ?? 'Transaction'),
                  subtitle: Text(
                    tx['timestamp'] != null
                        ? DateTime.tryParse(tx['timestamp'])?.toLocal().toString().split('.')[0] ?? 'Recent'
                        : 'Recent',
                  ),
                  trailing: Text(
                    '₹${tx['amount'] ?? 0}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              )).toList(),
            ] else if (!isLoading) ...[
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'No recent transactions',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 16,
                    ),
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
