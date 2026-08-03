import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/AuthService.dart';

class SetLimit extends StatefulWidget {
  final List<Map<String, dynamic>> children;

  const SetLimit({Key? key, required this.children}) : super(key: key);

  @override
  State<SetLimit> createState() => _SetLimitState();
}

class _SetLimitState extends State<SetLimit> {
  final _formKey = GlobalKey<FormState>();
  String? selectedChild;
  String? limitType; // 'total' or 'daily-weekly'
  String totalLimit = '';
  String dailyLimit = '';
  String weeklyLimit = '';
  String message = '';
  Color messageColor = Colors.red;
  bool isSubmitting = false;

  Future<String?> _getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken');
  }

  void submitLimits() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    setState(() {
      isSubmitting = true;
      message = '';
    });

    try {
      final token = await _getStoredToken();
      if (token == null || token.isEmpty) {
        setState(() {
          message = '❌ Authentication required - please login again';
          messageColor = Colors.red;
          isSubmitting = false;
        });
        return;
      }

      Map<String, dynamic> data = {};

      if (limitType == 'total') {
        data = {
          'childUsername': selectedChild,
          'limitAmount': double.tryParse(totalLimit) ?? 0,
        };
      } else if (limitType == 'daily-weekly') {
        data = {
          'childUsername': selectedChild,
          'dailyLimit': double.tryParse(dailyLimit) ?? 0,
          'weeklyLimit': double.tryParse(weeklyLimit) ?? 0,
        };
      } else {
        setState(() {
          message = '❌ Please select limit type';
          messageColor = Colors.red;
          isSubmitting = false;
        });
        return;
      }

      debugPrint('🚀 SET LIMIT REQUEST:');
      debugPrint('Limit type: $limitType');
      debugPrint('Data: $data');
      debugPrint('Token: ${token.substring(0, 20)}...');

      // ✅ FIXED: Await the parentUrl before using it
      final parentUrl = await AuthService().parentUrl;
      final url = limitType == 'total'
          ? Uri.parse('$parentUrl/set-spending-limit')
          : Uri.parse('$parentUrl/set-limit');

      debugPrint('🔗 Set limit endpoint: $url');

      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(data),
      ).timeout(const Duration(seconds: 30));

      debugPrint('📊 Set limit response: ${response.statusCode}');
      debugPrint('📊 Response body: ${response.body}');

      if (response.statusCode == 200) {
        setState(() {
          message = '✅ Limit set successfully for $selectedChild';
          messageColor = Colors.green;
          // Reset form
          selectedChild = null;
          limitType = null;
          totalLimit = '';
          dailyLimit = '';
          weeklyLimit = '';
          _formKey.currentState!.reset();
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Spending limit updated for $selectedChild'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );
        }

      } else if (response.statusCode == 401 || response.statusCode == 403) {
        setState(() {
          message = '❌ Authentication failed - please login again';
          messageColor = Colors.red;
        });

        if (mounted) {
          Navigator.pushReplacementNamed(context, '/');
        }

      } else if (response.statusCode == 400) {
        String errorMsg = '❌ Failed to set limit';
        try {
          final errorData = jsonDecode(response.body);
          if (errorData is String) {
            errorMsg = '❌ $errorData';
          } else if (errorData is Map && errorData['message'] != null) {
            errorMsg = '❌ ${errorData['message']}';
          }
        } catch (e) {
          errorMsg = '❌ Failed to set limit: ${response.body}';
        }

        setState(() {
          message = errorMsg;
          messageColor = Colors.red;
        });

      } else {
        setState(() {
          message = '❌ Failed to set limit: Server error ${response.statusCode}';
          messageColor = Colors.red;
        });
      }

    } catch (e) {
      debugPrint('❌ Set limit error: $e');

      // ✅ FIXED: Await baseUrl before using it in error message
      final baseUrl = await AuthService().baseUrl;
      setState(() {
        message = '❌ Network error: ${e.toString().contains('TimeoutException') ? 'Request timeout - Backend: $baseUrl' : e.toString()}';
        messageColor = Colors.red;
      });
    } finally {
      if (mounted) {
        setState(() {
          isSubmitting = false;
        });
      }
    }
  }

  Widget _buildChildDropdown() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.orange.shade300),
        borderRadius: BorderRadius.circular(8),
        color: Colors.orange.shade50,
      ),
      child: DropdownButtonFormField<String>(
        value: selectedChild,
        decoration: const InputDecoration(
          labelText: 'Select Child',
          labelStyle: TextStyle(fontSize: 12, color: Colors.orange),
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
        style: const TextStyle(fontSize: 12, color: Colors.black87),
        items: widget.children.isEmpty
            ? [const DropdownMenuItem<String>(value: null, child: Text('No children', style: TextStyle(fontSize: 12)))]
            : widget.children
            .map<DropdownMenuItem<String>>((c) => DropdownMenuItem<String>(
          value: c['username'] as String,
          child: Row(
            mainAxisSize: MainAxisSize.min, // ✅ FIXED: Prevents infinite width constraint
            children: [
              Icon(Icons.child_care, size: 16, color: Colors.orange.shade700),
              const SizedBox(width: 8),
              Flexible( // ✅ FIXED: Changed from Expanded to Flexible
                child: Text(
                  '${c['name'] ?? c['username']} (@${c['username']})',
                  style: const TextStyle(fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ))
            .toList(),
        onChanged: widget.children.isEmpty ? null : (val) => setState(() => selectedChild = val),
        validator: (val) => val == null ? 'Please select a child' : null,
      ),
    );
  }

  Widget _buildLimitTypeRadios() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.orange.shade300),
        borderRadius: BorderRadius.circular(8),
        color: Colors.orange.shade50,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tune, size: 16, color: Colors.orange.shade700),
              const SizedBox(width: 8),
              const Text('Limit Type:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 8),
          RadioListTile<String>(
            title: const Row(
              mainAxisSize: MainAxisSize.min, // ✅ FIXED: Prevents overflow
              children: [
                Icon(Icons.account_balance_wallet, size: 16, color: Colors.orange),
                SizedBox(width: 8),
                Flexible(
                  child: Text('Total Spending Limit', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            value: 'total',
            groupValue: limitType,
            onChanged: (val) => setState(() => limitType = val),
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
          RadioListTile<String>(
            title: const Row(
              mainAxisSize: MainAxisSize.min, // ✅ FIXED: Prevents overflow
              children: [
                Icon(Icons.calendar_month, size: 16, color: Colors.orange),
                SizedBox(width: 8),
                Flexible(
                  child: Text('Daily & Weekly Limits', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            value: 'daily-weekly',
            groupValue: limitType,
            onChanged: (val) => setState(() => limitType = val),
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
        ],
      ),
    );
  }

  Widget _buildLimitInputs() {
    if (limitType == 'total') {
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.green.shade300),
          borderRadius: BorderRadius.circular(8),
          color: Colors.green.shade50,
        ),
        child: TextFormField(
          decoration: InputDecoration(
            labelText: 'Total Spending Limit (₹)',
            labelStyle: TextStyle(fontSize: 12, color: Colors.green.shade700),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.green.shade300),
            ),
            prefixIcon: Icon(Icons.currency_rupee, size: 18, color: Colors.green.shade700),
            contentPadding: const EdgeInsets.all(12),
          ),
          style: const TextStyle(fontSize: 14),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          initialValue: totalLimit,
          validator: (val) {
            if (val == null || val.isEmpty) return 'Enter amount';
            final value = double.tryParse(val);
            if (value == null || value <= 0) return 'Enter positive number';
            return null;
          },
          onSaved: (val) => totalLimit = val ?? '',
        ),
      );
    } else if (limitType == 'daily-weekly') {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.blue.shade300),
              borderRadius: BorderRadius.circular(8),
              color: Colors.blue.shade50,
            ),
            child: TextFormField(
              decoration: InputDecoration(
                labelText: 'Daily Limit (₹)',
                labelStyle: TextStyle(fontSize: 12, color: Colors.blue.shade700),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.blue.shade300),
                ),
                prefixIcon: Icon(Icons.today, size: 18, color: Colors.blue.shade700),
                contentPadding: const EdgeInsets.all(12),
              ),
              style: const TextStyle(fontSize: 14),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              initialValue: dailyLimit,
              validator: (val) {
                if (val == null || val.isEmpty) return 'Enter daily limit';
                final value = double.tryParse(val);
                if (value == null || value <= 0) return 'Enter positive number';
                return null;
              },
              onSaved: (val) => dailyLimit = val ?? '',
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.purple.shade300),
              borderRadius: BorderRadius.circular(8),
              color: Colors.purple.shade50,
            ),
            child: TextFormField(
              decoration: InputDecoration(
                labelText: 'Weekly Limit (₹)',
                labelStyle: TextStyle(fontSize: 12, color: Colors.purple.shade700),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.purple.shade300),
                ),
                prefixIcon: Icon(Icons.date_range, size: 18, color: Colors.purple.shade700),
                contentPadding: const EdgeInsets.all(12),
              ),
              style: const TextStyle(fontSize: 14),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              initialValue: weeklyLimit,
              validator: (val) {
                if (val == null || val.isEmpty) return 'Enter weekly limit';
                final value = double.tryParse(val);
                if (value == null || value <= 0) return 'Enter positive number';
                return null;
              },
              onSaved: (val) => weeklyLimit = val ?? '',
            ),
          ),
        ],
      );
    } else {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          children: [
            Icon(Icons.info_outline, size: 32, color: Colors.grey.shade600),
            const SizedBox(height: 8),
            Text(
              'Select limit type above to continue',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange.shade400, Colors.orange.shade600],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.security, color: Colors.white, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Set Spending Limits',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Control your children\'s spending with custom limits',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Platform: ${AuthService().platformInfo}',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.7),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Content
            if (widget.children.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Column(
                  children: [
                    Icon(Icons.child_care, size: 48, color: Colors.orange.shade600),
                    const SizedBox(height: 12),
                    Text(
                      'No Children Linked',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'You need to link a child account before setting spending limits.',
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
              _buildLimitTypeRadios(),
              const SizedBox(height: 16),
              _buildLimitInputs(),
            ],

            const SizedBox(height: 20),

            // Submit Button
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: (isSubmitting || widget.children.isEmpty) ? null : submitLimits,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade600,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 2,
                ),
                child: isSubmitting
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
                    Text('Setting Limit...', style: TextStyle(fontSize: 14)),
                  ],
                )
                    : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.save, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Set Spending Limit',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),

            // Message
            if (message.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: messageColor == Colors.green ? Colors.green.shade50 : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: messageColor == Colors.green ? Colors.green.shade200 : Colors.red.shade200,
                  ),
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
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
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
