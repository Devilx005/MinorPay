import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

// Import all dashboard and component files
import 'views/parent/parent_dashboard.dart';
import 'views/child/child_dashboard.dart';
import 'views/shared/transaction_history_dashboard.dart';
import 'views/parent/parent_transactions.dart';
import 'views/child/child_transactions.dart';
import 'views/child/child_transactions_for_parent.dart'; // ✅ ADD THIS
import 'views/parent/approvals_dashboard.dart';
import 'package:minor_pay/services/ApiConfig.dart'; // ✅ Use ApiConfig for consistency

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Minor Pay',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        useMaterial3: true,
        cardTheme: const CardThemeData(
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ),
      initialRoute: '/',
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/':
            return MaterialPageRoute(builder: (_) => const AuthPage());
          case '/parent-dashboard':
            return MaterialPageRoute(builder: (_) => const ParentDashboardPage());
          case '/child-dashboard':
            return MaterialPageRoute(builder: (_) => const ChildDashboardPage());
          case '/child-transactions':
            return MaterialPageRoute(builder: (_) => const ChildTransactionsPage());
          case '/child-transaction-history':
          // ✅ FIXED: Use the working ChildTransactionsForParent widget
            return MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(
                  title: const Text('Transaction History'),
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
                body: const ChildTransactionsForParent(),
              ),
            );
          case '/transaction-history':
            return MaterialPageRoute(builder: (_) => const TransactionHistoryDashboard());
          case '/parent-transactions':
            return MaterialPageRoute(builder: (_) => const ParentTransactionsPage());
          case '/approvals-dashboard':
            return MaterialPageRoute(builder: (_) => const ApprovalsDashboard());
          default:
            return MaterialPageRoute(builder: (_) => const AuthPage());
        }
      },
    );
  }
}

// ✅ REMOVED: The broken class definition - we don't need it anymore

class AuthPage extends StatefulWidget {
  const AuthPage({Key? key}) : super(key: key);

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  String formMode = 'login';
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  final TextEditingController _forgotEmailController = TextEditingController();

  String selectedRole = 'PARENT';
  String message = '';
  bool isLoading = false;
  bool _isCheckingToken = true;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    // ✅ Print debug info using ApiConfig
    debugPrint('🔧 ===== MINOR PAY STARTUP =====');
    debugPrint('🌍 Platform: ${ApiConfig.platformInfo}');
    debugPrint('🔗 Backend URL: ${await ApiConfig.apiUrl}');
    debugPrint('===============================');

    await Future.delayed(const Duration(milliseconds: 500));
    try {
      await _checkExistingToken();
    } catch (e) {
      debugPrint('Initialization error: $e');
    } finally {
      if (mounted) {
        setState(() => _isCheckingToken = false);
      }
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _confirmPasswordController.dispose();
    _forgotEmailController.dispose();
    super.dispose();
  }

  Future<void> _checkExistingToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      final userRole = prefs.getString('role');

      debugPrint('🔍 Token check - Token exists: ${token != null}');
      debugPrint('🔍 Token check - User role: $userRole');

      if (token != null && userRole != null && userRole.isNotEmpty) {
        if (mounted) {
          if (userRole == 'PARENT') {
            debugPrint('🚀 Auto-navigating to parent dashboard');
            Navigator.pushReplacementNamed(context, '/parent-dashboard');
            return;
          } else if (userRole == 'CHILD') {
            debugPrint('🚀 Auto-navigating to child dashboard');
            Navigator.pushReplacementNamed(context, '/child-dashboard');
            return;
          } else if (userRole == 'ADMIN') {
            debugPrint('🚀 Auto-navigating to admin dashboard');
            Navigator.pushReplacementNamed(context, '/parent-dashboard');
            return;
          }
        }
      }
      debugPrint('❌ No valid token found, showing login form');
    } catch (e) {
      debugPrint('❌ Token check error: $e');
    }
  }

  Future<void> handleLogin() async {
    if (_usernameController.text.trim().isEmpty || _passwordController.text.isEmpty) {
      setState(() => message = '❌ Please fill in all fields');
      return;
    }

    setState(() {
      isLoading = true;
      message = '';
    });

    try {
      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('🔐 Login attempt using API URL: $apiUrl');

      final response = await http.post(
        Uri.parse('$apiUrl/auth/login'), // ✅ Dynamic URL
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': _usernameController.text.trim(),
          'password': _passwordController.text,
        }),
      );

      debugPrint('📊 Login response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final accessToken = responseData['accessToken'];
        final refreshToken = responseData['refreshToken'];
        final userData = responseData['user'];

        if (accessToken != null) {
          final prefs = await SharedPreferences.getInstance();

          // Store tokens
          await prefs.setString('accessToken', accessToken);
          if (refreshToken != null) {
            await prefs.setString('refreshToken', refreshToken);
          }

          // Store user data
          final userRole = userData?['role'];
          if (userRole != null) {
            await prefs.setString('role', userRole);
            await prefs.setString('userRole', userRole);
          }

          if (userData != null) {
            await prefs.setString('userId', userData['id']?.toString() ?? '');
            await prefs.setString('userName', userData['name']?.toString() ?? '');
            await prefs.setString('userEmail', userData['email']?.toString() ?? '');
            await prefs.setString('username', userData['username']?.toString() ?? '');
            await prefs.setDouble('userBalance', (userData['balance'] as num?)?.toDouble() ?? 0.0);
          }

          setState(() => message = '✅ Login successful! Welcome ${userData?['name'] ?? _usernameController.text}');

          if (!mounted) return;

          debugPrint('🚀 NAVIGATING WITH ROLE: $userRole');
          await Future.delayed(const Duration(milliseconds: 200));

          if (userRole == 'PARENT') {
            debugPrint('🚀 NAVIGATING TO PARENT DASHBOARD');
            Navigator.pushReplacementNamed(context, '/parent-dashboard');
          } else if (userRole == 'CHILD') {
            debugPrint('🚀 NAVIGATING TO CHILD DASHBOARD');
            Navigator.pushReplacementNamed(context, '/child-dashboard');
          } else if (userRole == 'ADMIN') {
            debugPrint('🚀 NAVIGATING TO ADMIN DASHBOARD');
            Navigator.pushReplacementNamed(context, '/parent-dashboard');
          } else {
            setState(() => message = '❌ Unknown user role: $userRole');
            debugPrint('❌ UNKNOWN ROLE: $userRole');
          }
        } else {
          setState(() => message = '❌ No token received');
        }
      } else {
        final errorData = jsonDecode(response.body);
        setState(() => message = '❌ ${errorData['message'] ?? 'Login failed'}');
      }
    } catch (e) {
      debugPrint('❌ Login error: $e');
      setState(() => message = '❌ Network error. Check backend connection.');
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> handleSignUp() async {
    if (_nameController.text.trim().isEmpty ||
        _usernameController.text.trim().isEmpty ||
        _emailController.text.trim().isEmpty ||
        _passwordController.text.isEmpty ||
        _confirmPasswordController.text.isEmpty) {
      setState(() => message = '❌ Please fill in all fields');
      return;
    }

    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => message = '❌ Passwords do not match');
      return;
    }

    setState(() {
      isLoading = true;
      message = '';
    });

    try {
      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('📝 Registration attempt using API URL: $apiUrl');

      final response = await http.post(
        Uri.parse('$apiUrl/auth/register'), // ✅ Dynamic URL
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': _nameController.text.trim(),
          'username': _usernameController.text.trim(),
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
          'role': selectedRole,
        }),
      );

      debugPrint('📊 Registration response: ${response.statusCode}');

      if (response.statusCode == 201 || response.statusCode == 200) {
        setState(() {
          message = '✅ Account created successfully! Please login.';
          formMode = 'login';
        });
        _clearForm();
      } else {
        final errorData = jsonDecode(response.body);
        setState(() => message = '❌ ${errorData['message'] ?? 'Registration failed'}');
      }
    } catch (e) {
      debugPrint('❌ Registration error: $e');
      setState(() => message = '❌ Network error. Check backend connection.');
    } finally {
      setState(() => isLoading = false);
    }
  }

  // ✅ UPDATED: Forgot password with ApiConfig
  Future<void> handleForgotPassword() async {
    if (_forgotEmailController.text.trim().isEmpty) {
      setState(() => message = '❌ Please enter your email address');
      return;
    }

    setState(() {
      isLoading = true;
      message = '';
    });

    try {
      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('📧 Requesting password reset using API URL: $apiUrl');

      final response = await http.post(
        Uri.parse('$apiUrl/auth/forgot-password'), // ✅ Dynamic URL
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': _forgotEmailController.text.trim(),
        }),
      ).timeout(const Duration(seconds: 15));

      debugPrint('📊 Forgot password response: ${response.statusCode}');

      if (response.statusCode == 200) {
        setState(() => message = '✅ Password reset email sent successfully!');
      } else {
        final errorData = jsonDecode(response.body);
        setState(() => message = '❌ ${errorData['message'] ?? 'Failed to send reset email'}');
      }
    } catch (e) {
      debugPrint('❌ Forgot password error: $e');
      setState(() => message = '❌ Network error: Backend not reachable');
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _clearAllData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    setState(() => message = '🧹 All data cleared - try login again');
    debugPrint('🧹 All data cleared');
  }

  Future<void> _showStoredData() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();

    String debugInfo = 'STORED DATA:\n';
    debugInfo += 'Platform: ${ApiConfig.platformInfo}\n';
    debugInfo += 'Backend: ${await ApiConfig.apiUrl}\n\n';

    for (String key in keys) {
      final value = prefs.get(key);
      debugInfo += '$key: $value\n';
    }

    setState(() => message = debugInfo);
    debugPrint(debugInfo);
  }

  Future<void> _testConnection() async {
    setState(() {
      isLoading = true;
      message = 'Testing connection...';
    });

    try {
      // ✅ USE ApiConfig for dynamic URLs
      final apiUrl = await ApiConfig.apiUrl;
      debugPrint('🧪 Testing connection to: $apiUrl');

      final response = await http.get(
        Uri.parse('$apiUrl/auth/health'), // ✅ Dynamic URL
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        setState(() => message = '✅ Backend connected!\nPlatform: ${ApiConfig.platformInfo}\nURL: $apiUrl');
      } else {
        setState(() => message = '❌ Backend returned ${response.statusCode}\nPlatform: ${ApiConfig.platformInfo}\nURL: $apiUrl');
      }
    } catch (e) {
      // ✅ FIXED VERSION:
      setState(() => message = '❌ Connection test failed: $e\nBackend: Live Backend');

      debugPrint('❌ Connection test error: $e');
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _debugAuthState() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    final role = prefs.getString('role');
    final apiUrl = await ApiConfig.apiUrl;

    debugPrint('🔍 ===== AUTH STATE DEBUG =====');
    debugPrint('🔗 API URL: $apiUrl');
    debugPrint('🌍 Platform: ${ApiConfig.platformInfo}');
    debugPrint('🎫 Token exists: ${token != null}');
    debugPrint('👤 Role: $role');

    if (token != null) {
      debugPrint('🎫 Token preview: ${token.substring(0, 20)}...');
    }

    debugPrint('==============================');
    setState(() => message = 'Check console for detailed auth state');
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingToken) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1976D2), Color(0xFF42A5F5), Color(0xFF64B5F6)],
            ),
          ),
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: Colors.white),
                SizedBox(height: 16),
                Text(
                  'Loading Minor Pay...',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Minor Pay'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.wifi_find),
            onPressed: _testConnection,
            tooltip: 'Test Connection',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'clear':
                  _clearAllData();
                  break;
                case 'show':
                  _showStoredData();
                  break;
                case 'test':
                  _testConnection();
                  break;
                case 'debug':
                  _debugAuthState();
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'test', child: Text('🧪 Test Connection')),
              const PopupMenuItem(value: 'debug', child: Text('🔍 Debug Auth State')),
              const PopupMenuItem(value: 'show', child: Text('📋 Show Auth Info')),
              const PopupMenuItem(value: 'clear', child: Text('🧹 Clear All Data')),
            ],
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1976D2), Color(0xFF42A5F5), Color(0xFF64B5F6)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Card(
                  elevation: 12,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.account_balance_wallet, size: 48, color: Colors.blue.shade700),
                              const SizedBox(height: 8),
                              const Text(
                                'Minor Pay',
                                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.blue),
                              ),
                              Text(
                                formTitle,
                                style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                              ),
                              // ✅ FIXED: Use FutureBuilder to handle async API URL
                              const SizedBox(height: 4),
                              FutureBuilder<String>(
                                future: ApiConfig.apiUrl,
                                builder: (context, snapshot) {
                                  return Text(
                                    '${ApiConfig.platformInfo}: ${snapshot.data ?? "Loading..."}',
                                    style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),

                        if (formMode == 'login') buildLoginForm(),
                        if (formMode == 'signup') buildSignUpForm(),
                        if (formMode == 'forgot') buildForgotPasswordForm(),

                        if (message.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: message.startsWith('✅') ? Colors.green.shade50 : Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: message.startsWith('✅') ? Colors.green.shade200 : Colors.red.shade200,
                              ),
                            ),
                            child: SingleChildScrollView(
                              child: Text(
                                message,
                                style: TextStyle(
                                  color: message.startsWith('✅') ? Colors.green.shade700 : Colors.red.shade700,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 12,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildLoginForm() {
    return Column(
      children: [
        TextField(
          controller: _usernameController,
          decoration: const InputDecoration(
            labelText: 'Username',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.person),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _passwordController,
          decoration: const InputDecoration(
            labelText: 'Password',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.lock),
          ),
          obscureText: true,
          onSubmitted: (_) => handleLogin(),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: isLoading ? null : handleLogin,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: isLoading
                ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
            )
                : const Text('Login', style: TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => switchMode('forgot'),
          child: const Text('Forgot Password?'),
        ),
        TextButton(
          onPressed: () => switchMode('signup'),
          child: const Text('Don\'t have an account? Sign Up'),
        ),
      ],
    );
  }

  Widget buildSignUpForm() {
    return Column(
      children: [
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Full Name',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.person_outline),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _usernameController,
          decoration: const InputDecoration(
            labelText: 'Username',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.person),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _emailController,
          decoration: const InputDecoration(
            labelText: 'Email',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.email),
          ),
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: selectedRole,
          decoration: const InputDecoration(
            labelText: 'Role',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.people),
          ),
          items: const [
            DropdownMenuItem(value: 'PARENT', child: Text('Parent')),
            DropdownMenuItem(value: 'CHILD', child: Text('Child')),
          ],
          onChanged: (value) => setState(() => selectedRole = value!),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _passwordController,
          decoration: const InputDecoration(
            labelText: 'Password',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.lock),
          ),
          obscureText: true,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _confirmPasswordController,
          decoration: const InputDecoration(
            labelText: 'Confirm Password',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.lock_outline),
          ),
          obscureText: true,
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: isLoading ? null : handleSignUp,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: isLoading
                ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
            )
                : const Text('Sign Up', style: TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => switchMode('login'),
          child: const Text('Already have an account? Login'),
        ),
      ],
    );
  }

  Widget buildForgotPasswordForm() {
    return Column(
      children: [
        TextField(
          controller: _forgotEmailController,
          decoration: const InputDecoration(
            labelText: 'Email',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.email),
            hintText: 'Enter your registered email',
          ),
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: isLoading ? null : handleForgotPassword,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
            ),
            child: isLoading
                ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
            )
                : const Text('Reset Password', style: TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => switchMode('login'),
          child: const Text('Back to Login'),
        ),
      ],
    );
  }

  String get formTitle {
    switch (formMode) {
      case 'signup':
        return 'Create Account';
      case 'forgot':
        return 'Reset Password';
      default:
        return 'Welcome Back';
    }
  }

  void switchMode(String mode) {
    setState(() {
      formMode = mode;
      message = '';
    });
    _clearForm();
  }

  void _clearForm() {
    _usernameController.clear();
    _passwordController.clear();
    _nameController.clear();
    _emailController.clear();
    _confirmPasswordController.clear();
    _forgotEmailController.clear();
    selectedRole = 'PARENT';
  }
}
