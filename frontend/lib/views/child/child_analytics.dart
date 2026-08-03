import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:minor_pay/services/AuthService.dart'; // ✅ ADD AuthService import

class ChildAnalytics extends StatefulWidget {
  final String? userId;

  const ChildAnalytics({Key? key, this.userId}) : super(key: key);

  @override
  State<ChildAnalytics> createState() => _ChildAnalyticsState();
}

class _ChildAnalyticsState extends State<ChildAnalytics> {
  final AuthService _authService = AuthService(); // ✅ ADD AuthService instance

  Map<String, dynamic> analytics = {
    'thisWeekSpending': 0,
    'thisMonthSpending': 0,
    'mostSpentCategory': 'Loading...',
    'savingsThisMonth': 0,
    'goalProgress': 0,
  };

  bool isLoading = true; // ✅ ADD loading state
  String errorMessage = ''; // ✅ ADD error handling

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  // ✅ NEW: Handle session expiry
  void _handleSessionExpired() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your session has expired. Please log in again.'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 3),
        ),
      );

      _authService.logout().then((_) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/login',
              (Route<dynamic> route) => false,
        );
      });
    }
  }

  // ✅ UPDATED: Load real analytics data using AuthService
  void _loadAnalytics() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      // Get child ID from widget or use 'current'
      String childId = widget.userId ?? 'current';

      debugPrint('🔄 Loading child analytics for ID: $childId');

      // ✅ NEW: Fetch real analytics data from backend
      final analyticsResponse = await _authService.authenticatedRequest(
          'GET',
          '/api/auth/child/analytics/$childId'
      );

      debugPrint('📊 Child Analytics API response: ${analyticsResponse.statusCode}');

      if (analyticsResponse.statusCode == 200) {
        final data = json.decode(analyticsResponse.body);
        debugPrint('✅ Child analytics data received: $data');

        setState(() {
          analytics = Map<String, dynamic>.from(data);
          isLoading = false;
        });

        debugPrint('🎯 Child analytics loaded successfully');
      } else {
        throw Exception('Child Analytics API returned ${analyticsResponse.statusCode}: ${analyticsResponse.body}');
      }

    } on SessionExpiredException catch (e) {
      debugPrint('Session expired: $e');
      _handleSessionExpired();
    } catch (e) {
      debugPrint('❌ Child Analytics loading error: $e');
      setState(() {
        errorMessage = 'Failed to load analytics: ${e.toString()}';
        isLoading = false;
        // Fallback to reasonable default values
        analytics = {
          'thisWeekSpending': 0,
          'thisMonthSpending': 0,
          'mostSpentCategory': 'No Data',
          'savingsThisMonth': 0,
          'goalProgress': 0,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ✅ ENHANCED: Header with refresh button
            Row(
              children: [
                const Text(
                  'Spending Analytics',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (isLoading)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: _loadAnalytics,
                    tooltip: 'Refresh Analytics',
                  ),
              ],
            ),

            // ✅ NEW: Error message display
            if (errorMessage.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning, color: Colors.orange.shade800, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        errorMessage,
                        style: TextStyle(
                          color: Colors.orange.shade800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),
            _buildAnalyticsGrid(),

            // ✅ NEW: Goal progress bar
            const SizedBox(height: 16),
            _buildGoalProgressCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildAnalyticsGrid() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.5,
      children: [
        _buildAnalyticsCard(
          'This Week',
          isLoading ? 'Loading...' : '₹${analytics['thisWeekSpending']}',
          Icons.calendar_today,
          Colors.blue,
        ),
        _buildAnalyticsCard(
          'This Month',
          isLoading ? 'Loading...' : '₹${analytics['thisMonthSpending']}',
          Icons.calendar_month,
          Colors.green,
        ),
        _buildAnalyticsCard(
          'Top Category',
          isLoading ? 'Loading...' : analytics['mostSpentCategory'],
          Icons.category,
          Colors.orange,
        ),
        _buildAnalyticsCard(
          'Savings',
          isLoading ? 'Loading...' : '₹${analytics['savingsThisMonth']}',
          Icons.savings,
          Colors.purple,
        ),
      ],
    );
  }

  Widget _buildAnalyticsCard(String title, String value, IconData icon, Color color) {
    return Card(
      color: color.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: color,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ✅ NEW: Goal progress visualization
  Widget _buildGoalProgressCard() {
    final goalProgress = analytics['goalProgress'] as int;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                '🎯 Savings Goal',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '$goalProgress%',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: goalProgress / 100,
            backgroundColor: Colors.grey.shade300,
            valueColor: AlwaysStoppedAnimation<Color>(
              goalProgress >= 70
                  ? Colors.green // Green for good progress
                  : goalProgress >= 40
                  ? Colors.orange // Orange for moderate
                  : Colors.red, // Red for low progress
            ),
          ),
          const SizedBox(height: 8),
          Text(
            goalProgress >= 70
                ? '🎉 Great job! You\'re saving well!'
                : goalProgress >= 40
                ? '👍 Good progress, keep it up!'
                : '💪 You can do better with savings!',
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}
