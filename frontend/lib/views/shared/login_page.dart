import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:minor_pay/services/ApiConfig.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({Key? key}) : super(key: key);

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  String username = '';
  String password = '';
  String message = '';
  bool isLoading = false;

  Future<void> handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      message = '';
      isLoading = true;
    });

    try {
      final apiUrl = await ApiConfig.apiUrl;

      final response = await http.post(
        Uri.parse('$apiUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      );

      final responseData = jsonDecode(response.body);
      final accessToken = responseData['accessToken'];
      final refreshToken = responseData['refreshToken'];
      final userData = responseData['user'];

      if (accessToken != null) {
        SharedPreferences prefs = await SharedPreferences.getInstance();

        // Store tokens
        await prefs.setString('accessToken', accessToken);
        if (refreshToken != null) {
          await prefs.setString('refreshToken', refreshToken);
        }

        // Extract role
        String? role;
        if (userData != null && userData['role'] != null) {
          role = userData['role'].toString();
        }

        // Fallback: Extract from JWT if needed
        if (role == null || role.isEmpty) {
          try {
            final decoded = _jwtDecode(accessToken);
            role = decoded['role']?.toString();
          } catch (_) {}
        }

        // Store role and user data
        if (role != null && role.isNotEmpty) {
          await prefs.setString('role', role);
          await prefs.setString('userRole', role);
        }

        if (userData != null) {
          await prefs.setString('userId', userData['id']?.toString() ?? '');
          await prefs.setString('userName', userData['name']?.toString() ?? '');
          await prefs.setString('userEmail', userData['email']?.toString() ?? '');
          await prefs.setString('username', userData['username']?.toString() ?? '');
          await prefs.setDouble('userBalance', (userData['balance'] as num?)?.toDouble() ?? 0.0);
        }

        // Navigation logic
        if (role != null) {
          await Future.delayed(const Duration(milliseconds: 200));

          if (!mounted) return;

          if (role == "PARENT") {
            Navigator.pushReplacementNamed(context, '/parent-dashboard');
          } else if (role == "CHILD") {
            Navigator.pushReplacementNamed(context, '/child-dashboard');
          } else if (role == "ADMIN") {
            Navigator.pushReplacementNamed(context, '/admin-dashboard');
          } else {
            setState(() => message = "Unknown user role: $role");
          }
        } else {
          setState(() => message = "Role extraction failed");
        }
      } else {
        setState(() => message = responseData['message'] ?? "Invalid login credentials.");
      }
    } catch (error) {
      setState(() => message = "Login failed. Please try again.");
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Map<String, dynamic> _jwtDecode(String token) {
    final parts = token.split('.');
    if (parts.length != 3) {
      throw Exception('Invalid JWT format');
    }

    String payload = parts[1];

    while (payload.length % 4 != 0) {
      payload += '=';
    }

    payload = payload.replaceAll('-', '+').replaceAll('_', '/');

    final decoded = utf8.decode(base64Decode(payload));
    return jsonDecode(decoded);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Minor Pay Login'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.blue, Colors.blue.shade300],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Card(
                margin: const EdgeInsets.all(24),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.account_balance_wallet,
                          size: 64,
                          color: Colors.blue,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Minor Pay',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                        const Text(
                          'Welcome Back',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 32),
                        TextFormField(
                          decoration: const InputDecoration(
                            labelText: 'Username',
                            prefixIcon: Icon(Icons.person),
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (v) => username = v,
                          validator: (v) => v!.isEmpty ? 'Enter username' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          decoration: const InputDecoration(
                            labelText: 'Password',
                            prefixIcon: Icon(Icons.lock),
                            border: OutlineInputBorder(),
                          ),
                          obscureText: true,
                          onChanged: (v) => password = v,
                          validator: (v) => v!.isEmpty ? 'Enter password' : null,
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: isLoading ? null : handleLogin,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                            ),
                            child: isLoading
                                ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                                : const Text(
                              'Login',
                              style: TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextButton(
                          onPressed: () {
                            // Add forgot password functionality
                          },
                          child: const Text('Forgot Password?'),
                        ),
                        TextButton(
                          onPressed: () {
                            // Add sign up functionality
                          },
                          child: const Text("Don't have an account? Sign Up"),
                        ),
                        if (message.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.red),
                            ),
                            child: Text(
                              message,
                              style: const TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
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
}