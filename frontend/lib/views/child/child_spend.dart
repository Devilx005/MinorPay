import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:minor_pay/services/ApiConfig.dart'; // ✅ Import your ApiConfig

class ChildSpend extends StatefulWidget {
  final VoidCallback? onSpendSuccess;

  const ChildSpend({Key? key, this.onSpendSuccess}) : super(key: key);

  @override
  State<ChildSpend> createState() => _ChildSpendState();
}

class _ChildSpendState extends State<ChildSpend> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  String message = '';
  bool isLoading = false;

  // ❌ REMOVED: final String backendUrl = 'http://localhost:8081/api';
  // ✅ NOW: Using ApiConfig for dynamic URLs

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<String?> _getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken');
  }

  Future<void> handleSpend() async {
    final amount = _amountController.text.trim();
    final description = _descriptionController.text.trim();

    if (amount.isEmpty) {
      setState(() => message = '❌ Please enter an amount');
      return;
    }

    final parsedAmount = double.tryParse(amount);
    if (parsedAmount == null || parsedAmount <= 0) {
      setState(() => message = '❌ Please enter a valid amount');
      return;
    }

    setState(() {
      isLoading = true;
      message = '';
    });

    try {
      final token = await _getStoredToken();
      if (token == null) {
        setState(() {
          message = '❌ Authentication required';
          isLoading = false;
        });
        return;
      }

      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('💰 Child spending request: ₹$parsedAmount');
      debugPrint('🔧 Using API URL: $apiUrl');

      final res = await http.post(
        Uri.parse('$apiUrl/child/spend'), // ✅ Dynamic URL
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'amount': parsedAmount,
          'description': description.isEmpty ? 'No description' : description,
        }),
      );

      debugPrint('📊 Spend request response: ${res.statusCode}');
      debugPrint('📊 Spend request body: ${res.body}');

      if (res.statusCode == 200) {
        setState(() {
          message = '✅ ${res.body}';
        });

        _amountController.clear();
        _descriptionController.clear();

        if (widget.onSpendSuccess != null) {
          widget.onSpendSuccess!();
        }

        // Clear success message after 5 seconds
        Future.delayed(const Duration(seconds: 5), () {
          if (mounted) {
            setState(() => message = '');
          }
        });
      } else {
        final errorData = jsonDecode(res.body);
        debugPrint('❌ Spend request failed: ${res.statusCode} - ${errorData}');
        setState(() => message = '❌ ${errorData['message'] ?? 'Failed to spend money'}');
      }
    } catch (err) {
      debugPrint('❌ Spend request failed: $err');
      setState(() => message = '❌ Failed to spend money. Please try again.');
    } finally {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  Icons.payment,
                  color: Colors.red.shade600,
                  size: 28,
                ),
                const SizedBox(width: 12),
                const Text(
                  'Request to Spend Money',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Enter the amount and reason to request spending approval from your parent',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),

            // Amount Field
            TextField(
              controller: _amountController,
              decoration: InputDecoration(
                labelText: 'Amount (₹)',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.currency_rupee),
                hintText: 'Enter amount to spend',
                errorText: message.startsWith('❌') && message.contains('amount') ?
                message.substring(2) : null,
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              enabled: !isLoading,
            ),
            const SizedBox(height: 16),

            // Description Field
            TextField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'What is this for?',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.description),
                hintText: 'e.g., School supplies, Food, etc.',
              ),
              maxLines: 3,
              enabled: !isLoading,
            ),
            const SizedBox(height: 24),

            // Submit Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isLoading ? null : handleSpend,
                icon: isLoading
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
                    : const Icon(Icons.send),
                label: Text(isLoading ? 'Sending Request...' : 'Request Approval'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600,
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

            // Help Text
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
                    '💡 How it works:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '• Your parent will receive a notification about your request\n'
                        '• They can approve or reject the spending\n'
                        '• Once approved, the amount will be deducted from your balance\n'
                        '• You\'ll get notified about the decision',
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
