import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class Approval {
  final String id;
  final String? childName;
  final String? childUsername;
  final double amount;
  final String? description;
  final bool approved;
  final String? createdAt;
  final Map<String, dynamic>? child;

  Approval({
    required this.id,
    this.childName,
    this.childUsername,
    required this.amount,
    this.description,
    required this.approved,
    this.createdAt,
    this.child,
  });

  factory Approval.fromJson(Map<String, dynamic> json) {
    return Approval(
      id: json['id']?.toString() ?? json['requestId']?.toString() ?? '',
      childName: json['child']?['name'] ?? json['childName']?.toString() ?? 'Unknown Child',
      childUsername: json['child']?['username'] ?? json['childUsername']?.toString() ?? 'unknown',
      amount: (json['amount'] is int)
          ? (json['amount'] as int).toDouble()
          : (json['amount'] ?? 0.0),
      description: json['description']?.toString(),
      approved: json['approved'] == true || json['approved'] == 'approved',
      createdAt: json['createdAt']?.toString() ?? json['timestamp']?.toString(),
      child: json['child'],
    );
  }
}

class Approvals extends StatefulWidget {
  final List<dynamic> approvals;
  final VoidCallback? onApprove;

  const Approvals({
    Key? key,
    required this.approvals,
    this.onApprove,
  }) : super(key: key);

  @override
  State<Approvals> createState() => _ApprovalsState();
}

class _ApprovalsState extends State<Approvals> {
  String? loadingId;
  String? rejectingId;
  String showSuccessMessage = '';
  String? expandedId;

  final String backendUrl = 'http://localhost:8081/api';

  Future<String?> _getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken');
  }

  List<Approval> get safeApprovals {
    debugPrint('📝 Approvals prop received: ${widget.approvals}, Type: ${widget.approvals.runtimeType}');

    if (widget.approvals.isEmpty) {
      return [];
    }

    try {
      return widget.approvals.map((item) {
        if (item is Map<String, dynamic>) {
          return Approval.fromJson(item);
        } else {
          debugPrint('⚠️ Unexpected approval item type: ${item.runtimeType}');
          return null;
        }
      }).whereType<Approval>().toList();
    } catch (e) {
      debugPrint('⚠️ Error parsing approvals: $e');
      return [];
    }
  }

  Future<void> handleApprove(String id, String childName) async {
    try {
      setState(() => loadingId = id);

      final token = await _getStoredToken();
      if (token == null) return;

      await http.post(
        Uri.parse('$backendUrl/parent/approve-request/$id'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (widget.onApprove != null) {
        widget.onApprove!();
      }

      setState(() {
        showSuccessMessage = '✅ Approved request for $childName! Money has been transferred.';
        loadingId = null;
      });

      // Clear success message after 5 seconds
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted) {
          setState(() => showSuccessMessage = '');
        }
      });

      debugPrint('✅ Request approved successfully');
    } catch (err) {
      debugPrint('❌ Failed to approve request: $err');

      setState(() => loadingId = null);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to approve request. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> handleReject(String id, String childName) async {
    // Show confirmation dialog
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Rejection'),
          content: Text('Are you sure you want to reject $childName\'s spending request?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Reject', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      setState(() => rejectingId = id);

      final token = await _getStoredToken();
      if (token == null) return;

      await http.post(
        Uri.parse('$backendUrl/parent/reject-request/$id'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (widget.onApprove != null) {
        widget.onApprove!();
      }

      setState(() {
        showSuccessMessage = '❌ Rejected request from $childName.';
        rejectingId = null;
      });

      // Clear success message after 5 seconds
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted) {
          setState(() => showSuccessMessage = '');
        }
      });

      debugPrint('✅ Request rejected successfully');
    } catch (err) {
      debugPrint('❌ Failed to reject request: $err');

      setState(() => rejectingId = null);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to reject request. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String formatDate(String? timestamp) {
    if (timestamp == null) return 'Invalid Date';
    try {
      final date = DateTime.parse(timestamp);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'Invalid Date';
    }
  }

  String formatAmount(double amount) {
    return '₹${amount.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    final approvals = safeApprovals;

    // ✅ FIXED: Wrap in Flexible to prevent overflow
    return Flexible(
      child: Column(
        mainAxisSize: MainAxisSize.min, // ✅ FIXED: Add this to prevent overflow
        children: [
          // Success Message
          if (showSuccessMessage.isNotEmpty)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: showSuccessMessage.startsWith('✅')
                    ? Colors.green.shade100
                    : Colors.red.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: showSuccessMessage.startsWith('✅')
                      ? Colors.green.shade300
                      : Colors.red.shade300,
                ),
              ),
              child: Text(
                showSuccessMessage,
                style: TextStyle(
                  color: showSuccessMessage.startsWith('✅')
                      ? Colors.green.shade700
                      : Colors.red.shade700,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

          // Approvals List
          if (approvals.isEmpty)
          // ✅ FIXED: Use Flexible instead of fixed height container
            Flexible(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 64,
                        color: Colors.green.shade300,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'All caught up!',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'New spending requests from your children will appear here.',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      // Quick Tips moved inside the scrollable area
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '💡 Quick Tips:',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            SizedBox(height: 8),
                            Text('• Tap ✅ to approve spending requests'),
                            Text('• Tap ❌ to reject requests'),
                            Text('• Approved money is instantly transferred'),
                            Text('• Children get notifications about decisions'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: approvals.length,
                itemBuilder: (context, index) {
                  final approval = approvals[index];
                  final isExpanded = expandedId == approval.id;
                  final isProcessing = loadingId == approval.id || rejectingId == approval.id;

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Column(
                      children: [
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: approval.approved ? Colors.green : Colors.orange,
                            child: Icon(
                              approval.approved ? Icons.check : Icons.pending,
                              color: Colors.white,
                            ),
                          ),
                          title: Text(
                            '${approval.childName} (@${approval.childUsername})',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(formatAmount(approval.amount)),
                              if (approval.createdAt != null)
                                Text(
                                  '🕒 ${formatDate(approval.createdAt)}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                            ],
                          ),
                          trailing: approval.approved
                              ? const Icon(Icons.check_circle, color: Colors.green)
                              : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isProcessing)
                                const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              else ...[
                                IconButton(
                                  icon: const Icon(Icons.close, color: Colors.red),
                                  onPressed: () => handleReject(approval.id, approval.childName ?? 'Child'),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.check, color: Colors.green),
                                  onPressed: () => handleApprove(approval.id, approval.childName ?? 'Child'),
                                ),
                              ],
                            ],
                          ),
                          onTap: () {
                            setState(() {
                              expandedId = isExpanded ? null : approval.id;
                            });
                          },
                        ),
                        if (isExpanded && approval.description != null)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            color: Colors.grey.shade50,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Purpose:',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                Text(approval.description!),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
