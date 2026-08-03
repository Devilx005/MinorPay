import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/AuthService.dart';

class TransferMoney extends StatefulWidget {
  final List<Map<String, dynamic>> children;
  final double? parentBalance;

  const TransferMoney({Key? key, required this.children, this.parentBalance}) : super(key: key);

  @override
  State<TransferMoney> createState() => _TransferMoneyState();
}

class _TransferMoneyState extends State<TransferMoney> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _purposeController = TextEditingController();

  String? selectedChild;
  String amount = '';
  String note = '';
  String transferPurpose = '';
  bool isTransferring = false;
  String message = '';
  Color messageColor = Colors.red;

  final List<int> quickAmounts = [50, 100, 200, 500, 1000];

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _purposeController.dispose();
    super.dispose();
  }

  Future<String?> _getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken');
  }

  void submitTransfer() async {
    if (!_formKey.currentState!.validate()) return;

    _formKey.currentState!.save();

    final double? parsedAmount = double.tryParse(amount);
    if (parsedAmount == null || parsedAmount <= 0) {
      setState(() {
        message = "❌ Enter a valid amount";
        messageColor = Colors.red;
      });
      return;
    }

    if (widget.parentBalance != null && parsedAmount > widget.parentBalance!) {
      setState(() {
        message = "❌ Insufficient balance (₹${widget.parentBalance!.toStringAsFixed(2)} available)";
        messageColor = Colors.red;
      });
      return;
    }

    if (selectedChild == null) {
      setState(() {
        message = "❌ Please select a child";
        messageColor = Colors.red;
      });
      return;
    }

    setState(() {
      isTransferring = true;
      message = '';
    });

    try {
      final token = await _getStoredToken();
      if (token == null || token.isEmpty) {
        setState(() {
          message = "❌ Authentication required - please login again";
          messageColor = Colors.red;
          isTransferring = false;
        });
        return;
      }

      final data = {
        'childUsername': selectedChild,
        'amount': parsedAmount,
        'description': note.isNotEmpty
            ? note.trim()
            : transferPurpose.isNotEmpty
            ? transferPurpose.trim()
            : 'Money transfer',
      };

      // ✅ FIXED: Await the parentUrl before using it
      final parentUrl = await AuthService().parentUrl;

      debugPrint('🚀 TRANSFER REQUEST:');
      debugPrint('URL: $parentUrl/transfer');
      debugPrint('Data: $data');

      final response = await http.post(
        Uri.parse('$parentUrl/transfer'), // ✅ FIXED: Now using awaited URL
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(data),
      ).timeout(const Duration(seconds: 30));

      debugPrint('📊 Transfer Response: ${response.statusCode}');
      debugPrint('📊 Transfer Body: ${response.body}');

      if (response.statusCode == 200) {
        setState(() {
          message = "✅ Transfer successful! ₹$parsedAmount sent to $selectedChild";
          messageColor = Colors.green;

          // Reset form
          selectedChild = null;
          amount = '';
          note = '';
          transferPurpose = '';
          _amountController.clear();
          _noteController.clear();
          _purposeController.clear();
          _formKey.currentState!.reset();
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.white),
                  const SizedBox(width: 8),
                  Text('Successfully transferred ₹$parsedAmount to $selectedChild'),
                ],
              ),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              duration: const Duration(seconds: 4),
            ),
          );
        }

      } else if (response.statusCode == 401 || response.statusCode == 403) {
        setState(() {
          message = "❌ Authentication failed - please login again";
          messageColor = Colors.red;
        });

        if (mounted) {
          Navigator.pushReplacementNamed(context, '/');
        }

      } else if (response.statusCode == 400) {
        String errorMsg = "❌ Transfer failed";
        try {
          final errorData = jsonDecode(response.body);
          if (errorData is String) {
            errorMsg = "❌ $errorData";
          } else if (errorData is Map && errorData['message'] != null) {
            errorMsg = "❌ ${errorData['message']}";
          }
        } catch (e) {
          errorMsg = "❌ Transfer failed: ${response.body}";
        }

        setState(() {
          message = errorMsg;
          messageColor = Colors.red;
        });

      } else {
        setState(() {
          message = '❌ Transfer failed: Server error ${response.statusCode}';
          messageColor = Colors.red;
        });
      }

    } catch (e) {
      debugPrint('❌ Transfer error: $e');

      // ✅ FIXED: Await baseUrl before using it in error message
      final baseUrl = await AuthService().baseUrl;
      setState(() {
        message = '❌ Network error: ${e.toString().contains('TimeoutException') ? 'Request timeout - Backend: $baseUrl' : e.toString()}';
        messageColor = Colors.red;
      });
    } finally {
      if (mounted) {
        setState(() {
          isTransferring = false;
        });
      }
    }
  }

  Widget _buildChildDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Select Child',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.green.shade300),
            borderRadius: BorderRadius.circular(12),
            color: Colors.green.shade50,
          ),
          child: widget.children.isEmpty
              ? Row(
            children: [
              Icon(Icons.info_outline, color: Colors.orange.shade600, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'No children available - Link a child first',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ),
            ],
          )
              : DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: selectedChild,
              isExpanded: true,
              // ✅ FIX: let each item size itself to its content instead of
              // being forced into the default fixed itemHeight (48px), which
              // was 3px too short for the avatar + two-line text + balance
              // chip row and caused a "BOTTOM OVERFLOWED BY 3.0 PIXELS" error.
              itemHeight: null,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
              items: widget.children
                  .map<DropdownMenuItem<String>>((c) => DropdownMenuItem<String>(
                value: c['username'] as String,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.green.shade200,
                        child: Text(
                          (c['name']?.toString() ?? 'C')[0].toUpperCase(),
                          style: TextStyle(
                            color: Colors.green.shade800,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              c['name'] ?? c['username'],
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '@${c['username']}',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 12,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (c['balance'] != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '₹${c['balance']}',
                            style: TextStyle(
                              color: Colors.blue.shade700,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ))
                  .toList(),
              onChanged: (val) => setState(() => selectedChild = val),
              hint: const Text('Choose a child', style: TextStyle(fontSize: 14)),
              icon: Icon(Icons.arrow_drop_down, color: Colors.green.shade600, size: 24),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAmountInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Text(
              'Transfer Amount',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            const Spacer(),
            if (widget.parentBalance != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Balance: ₹${widget.parentBalance!.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: Colors.blue.shade700,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.green.shade300),
            borderRadius: BorderRadius.circular(12),
            color: Colors.green.shade50,
          ),
          child: TextFormField(
            controller: _amountController,
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.currency_rupee, color: Colors.green.shade600),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              hintText: 'Enter amount to transfer',
              hintStyle: const TextStyle(fontSize: 14),
            ),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (val) {
              if (val == null || val.isEmpty) {
                return 'Please enter an amount';
              }
              final parsed = double.tryParse(val);
              if (parsed == null || parsed <= 0) {
                return 'Enter a valid amount > 0';
              }
              if (widget.parentBalance != null && parsed > widget.parentBalance!) {
                return 'Amount exceeds your balance';
              }
              return null;
            },
            onSaved: (val) => amount = val ?? '',
            onChanged: (val) => amount = val,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickAmounts() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Quick Amounts',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: quickAmounts.map((amt) {
            final isDisabled = widget.parentBalance != null && amt > widget.parentBalance!;
            return ElevatedButton(
              onPressed: isDisabled
                  ? null
                  : () {
                setState(() {
                  amount = amt.toString();
                  _amountController.text = amt.toString();
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: isDisabled
                    ? Colors.grey.shade300
                    : amount == amt.toString()
                    ? Colors.green.shade600
                    : Colors.green.shade100,
                foregroundColor: isDisabled
                    ? Colors.grey.shade500
                    : amount == amt.toString()
                    ? Colors.white
                    : Colors.green.shade700,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                elevation: amount == amt.toString() ? 4 : 1,
              ),
              child: Text(
                '₹$amt',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildNoteInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Note (Optional)',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(12),
            color: Colors.grey.shade50,
          ),
          child: TextFormField(
            controller: _noteController,
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.note, color: Colors.grey.shade600),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              hintText: 'Add a note for this transfer',
              hintStyle: const TextStyle(fontSize: 14),
            ),
            style: const TextStyle(fontSize: 14),
            maxLines: 2,
            onSaved: (val) => note = val ?? '',
          ),
        ),
      ],
    );
  }

  Widget _buildPurposeInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Purpose (Optional)',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(12),
            color: Colors.grey.shade50,
          ),
          child: TextFormField(
            controller: _purposeController,
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.category, color: Colors.grey.shade600),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              hintText: 'e.g., Allowance, School supplies, Birthday gift',
              hintStyle: const TextStyle(fontSize: 14),
            ),
            style: const TextStyle(fontSize: 14),
            onSaved: (val) => transferPurpose = val ?? '',
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Colors.green.shade50],
        ),
        border: Border.all(color: Colors.green.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.green.shade400, Colors.green.shade600],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.send, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Transfer Money',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Send money to your child instantly',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Platform: ${AuthService().platformInfo}',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // No children message
              if (widget.children.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    border: Border.all(color: Colors.orange.shade200),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.child_care, size: 48, color: Colors.orange.shade600),
                      const SizedBox(height: 12),
                      Text(
                        'No Children Linked',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.orange.shade700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Link a child account first to start transferring money',
                        style: TextStyle(
                          color: Colors.orange.shade600,
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else ...[
                _buildChildDropdown(),
                const SizedBox(height: 16),
                _buildAmountInput(),
                const SizedBox(height: 16),
                _buildQuickAmounts(),
                const SizedBox(height: 16),
                _buildNoteInput(),
                const SizedBox(height: 16),
                _buildPurposeInput(),
              ],

              const SizedBox(height: 24),

              // Transfer Button
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: (isTransferring || widget.children.isEmpty) ? null : submitTransfer,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 4,
                    shadowColor: Colors.green.shade200,
                  ),
                  child: isTransferring
                      ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                      SizedBox(width: 12),
                      Text('Processing Transfer...', style: TextStyle(fontSize: 16)),
                    ],
                  )
                      : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.send, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Transfer Money',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),

              // Message Display
              if (message.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: messageColor == Colors.green ? Colors.green.shade50 : Colors.red.shade50,
                    border: Border.all(
                      color: messageColor == Colors.green ? Colors.green.shade200 : Colors.red.shade200,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        messageColor == Colors.green ? Icons.check_circle : Icons.error,
                        color: messageColor,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          message,
                          style: TextStyle(
                            color: messageColor,
                            fontWeight: FontWeight.w500,
                            fontSize: 14,
                          ),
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
}