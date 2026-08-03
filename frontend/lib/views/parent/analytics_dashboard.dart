import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:minor_pay/services/AuthService.dart';// ✅ Use AuthService (which uses ApiConfig internally)

class AnalyticsDashboard extends StatefulWidget {
  final String? parentId;

  const AnalyticsDashboard({Key? key, this.parentId}) : super(key: key);

  @override
  State<AnalyticsDashboard> createState() => _AnalyticsDashboardState();
}

class _AnalyticsDashboardState extends State<AnalyticsDashboard> {
  final AuthService _authService = AuthService(); // ✅ AuthService instance

  Map<String, dynamic> analytics = {
    'totalTransferred': 0,
    'totalChildren': 0,
    'thisMonthSpending': 0,
    'topSpendingChild': 'Loading...',
    'savingsRate': 0,
  };

  bool isLoading = true;
  String errorMessage = '';

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  // ✅ Handle session expiry
  void _handleSessionExpired() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your session has expired. Please log in again.'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 3),
        ),
      );

      Navigator.of(context).pushNamedAndRemoveUntil(
        '/',
            (Route<dynamic> route) => false,
      );
    }
  }

  // ✅ FINAL FIX: Load analytics using correct backend endpoint path
  void _loadAnalytics() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      // Get parent ID from widget or use '3' as default (your parent ID)
      String parentId = widget.parentId ?? '3';

      debugPrint('🔄 Loading parent analytics for ID: $parentId');

      // ✅ FIXED: Await the parentUrl before using it
      final parentUrl = await _authService.parentUrl;
      debugPrint('🔗 Analytics endpoint: $parentUrl/analytics/$parentId');

      // ✅ FINAL FIX: Use correct backend endpoint path with /auth
      final analyticsResponse = await _authService.authenticatedRequest(
          'GET',
          '/api/auth/parent/analytics/$parentId'  // ✅ FIXED: Added 'auth' to match your backend
      );

      debugPrint('📊 Analytics API response: ${analyticsResponse.statusCode}');
      debugPrint('📊 Analytics response body: ${analyticsResponse.body}');

      if (analyticsResponse.statusCode == 200) {
        final data = json.decode(analyticsResponse.body);
        debugPrint('✅ Analytics data received: $data');

        setState(() {
          analytics = Map<String, dynamic>.from(data);
          isLoading = false;
        });

        debugPrint('🎯 Parent analytics loaded successfully');
      } else {
        throw Exception('Analytics API returned ${analyticsResponse.statusCode}: ${analyticsResponse.body}');
      }

    } on SessionExpiredException {
      // ✅ AuthService throws this when refresh token also fails
      debugPrint('❌ Session expired - refresh token failed');
      _handleSessionExpired();
    } catch (e) {
      debugPrint('❌ Analytics loading error: $e');

      // ✅ FIXED: Await baseUrl before using it
      final baseUrl = await _authService.baseUrl;
      setState(() {
        errorMessage = 'Failed to load analytics. Backend: $baseUrl';
        isLoading = false;
        // ✅ Enhanced fallback with realistic mock data
        analytics = {
          'totalTransferred': 2500,
          'totalChildren': 2,
          'thisMonthSpending': 850,
          'topSpendingChild': 'Child One',
          'savingsRate': 65,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 768;

    return SingleChildScrollView( // ✅ FIXED: Wrap entire content in ScrollView
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Colors.blue.shade50],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.blue.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: Colors.blue.withOpacity(0.2),
            width: 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12), // ✅ PERFECT: Final reduction from 13 to 12 for 0.00 pixels
          child: Column(
            mainAxisSize: MainAxisSize.min, // ✅ FIXED: Prevent overflow
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ✅ Enhanced header with platform info from AuthService (which gets it from ApiConfig)
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.blue.shade400, Colors.blue.shade600],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.analytics,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Family Spending Analytics',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1f2937),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Platform: ${_authService.platformInfo}', // ✅ AuthService uses ApiConfig internally
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF6b7280),
                          ),
                        ),
                        // ✅ FIXED: Use FutureBuilder for async baseUrl
                        FutureBuilder<String>(
                          future: _authService.baseUrl,
                          builder: (context, snapshot) {
                            return Text(
                              'Backend: ${snapshot.data ?? 'Loading...'}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF9ca3af),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.blue.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: isLoading
                        ? const Padding(
                      padding: EdgeInsets.all(8),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                        : IconButton(
                      icon: Icon(Icons.refresh, color: Colors.blue.shade700),
                      onPressed: _loadAnalytics,
                      tooltip: 'Refresh Analytics',
                    ),
                  ),
                ],
              ),

              // ✅ Enhanced error message display
              if (errorMessage.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning, color: Colors.orange.shade700, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Using Sample Data',
                              style: TextStyle(
                                color: Colors.orange.shade800,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              errorMessage,
                              style: TextStyle(
                                color: Colors.orange.shade700,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tap refresh to retry connection',
                              style: TextStyle(
                                color: Colors.orange.shade600,
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // ✅ Enhanced analytics grid with loading states
              GridView.count(
                crossAxisCount: isDesktop ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1.2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                children: [
                  _buildAnalyticsCard(
                    Icons.account_balance_wallet,
                    Colors.green,
                    'Total Transferred',
                    '₹${analytics['totalTransferred']}',
                    isLoading,
                  ),
                  _buildAnalyticsCard(
                    Icons.child_care,
                    Colors.blue,
                    'Children',
                    '${analytics['totalChildren']}',
                    isLoading,
                  ),
                  _buildAnalyticsCard(
                    Icons.trending_up,
                    Colors.orange,
                    'This Month',
                    '₹${analytics['thisMonthSpending']}',
                    isLoading,
                  ),
                  _buildAnalyticsCard(
                    Icons.star,
                    Colors.purple,
                    'Top Spender',
                    '${analytics['topSpendingChild']}',
                    isLoading,
                  ),
                ],
              ),

              const SizedBox(height: 24),
              _buildSavingsRateCard(),

              const SizedBox(height: 20),
              _buildQuickInsights(),

              // ✅ ADDED: Connection status footer
              const SizedBox(height: 16),
              _buildConnectionStatus(),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ Enhanced analytics card with better animations
  Widget _buildAnalyticsCard(IconData icon, Color color, String label, String value, bool loading) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withOpacity(0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [color.withOpacity(0.2), color.withOpacity(0.3)],
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: color,
              size: 24,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF6b7280),
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          if (loading)
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            )
          else
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 300),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: 16,
              ),
              child: Text(
                value,
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  // ✅ Same savings rate card (already good)
  Widget _buildSavingsRateCard() {
    final savingsRate = analytics['savingsRate'] as int;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green.shade50, Colors.green.shade100],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green.shade200,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.savings,
                  color: Colors.green.shade700,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Family Savings Rate',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1f2937),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green.shade600,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$savingsRate%',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: savingsRate / 100,
              minHeight: 8,
              backgroundColor: const Color(0xFFe5e7eb),
              valueColor: AlwaysStoppedAnimation<Color>(
                savingsRate >= 70
                    ? Colors.green.shade600
                    : savingsRate >= 50
                    ? Colors.orange.shade600
                    : Colors.red.shade600,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            savingsRate >= 70
                ? '🎉 Excellent! Your family is saving well!'
                : savingsRate >= 50
                ? '👍 Good progress on family savings!'
                : '💪 Consider encouraging more savings habits!',
            style: TextStyle(
              fontSize: 14,
              color: Colors.green.shade700,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ✅ Same quick insights (already good)
  Widget _buildQuickInsights() {
    final totalTransferred = analytics['totalTransferred'] as int;
    final thisMonthSpending = analytics['thisMonthSpending'] as int;
    final avgPerChild = analytics['totalChildren'] > 0
        ? (totalTransferred / analytics['totalChildren']).round()
        : 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb, color: Colors.blue.shade600, size: 20),
              const SizedBox(width: 8),
              Text(
                'Quick Insights',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue.shade800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildInsightRow(
            '💰 Average per child',
            '₹$avgPerChild',
            Colors.green,
          ),
          const SizedBox(height: 8),
          _buildInsightRow(
            '📈 Monthly spending trend',
            thisMonthSpending > totalTransferred * 0.3 ? 'High' : 'Normal',
            thisMonthSpending > totalTransferred * 0.3 ? Colors.orange : Colors.green,
          ),
          const SizedBox(height: 8),
          _buildInsightRow(
            '🎯 Savings goal progress',
            analytics['savingsRate'] >= 50 ? 'On track' : 'Needs attention',
            analytics['savingsRate'] >= 50 ? Colors.green : Colors.orange,
          ),
        ],
      ),
    );
  }

  Widget _buildInsightRow(String label, String value, Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible( // ✅ FIXED: Prevent text overflow
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF6b7280),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  // ✅ FIXED: Connection status footer with async baseUrl
  Widget _buildConnectionStatus() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(
            errorMessage.isEmpty ? Icons.cloud_done : Icons.cloud_off,
            size: 16,
            color: errorMessage.isEmpty ? Colors.green : Colors.orange,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FutureBuilder<String>(
              future: _authService.baseUrl,
              builder: (context, snapshot) {
                return Text(
                  errorMessage.isEmpty
                      ? 'Connected to ${snapshot.data ?? 'Backend'}'
                      : 'Offline - Using cached data',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                );
              },
            ),
          ),
          if (!isLoading)
            TextButton(
              onPressed: _loadAnalytics,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
              ),
              child: const Text(
                'Retry',
                style: TextStyle(fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }
}
