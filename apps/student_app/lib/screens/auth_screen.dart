
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

import 'home_screen.dart';

// Firebase Push Notification Service
import '../services/fcm_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLogin = true;
  bool _isLoading = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;

  Color get navy => context.tk.primary;
  Color get orange => context.tk.accent;

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;

if (_isLogin) {
  // Student Login
  await supabase.auth.signInWithPassword(
    email: _emailController.text.trim(),
    password: _passwordController.text,
  );

  // Login सफल होने के बाद FCM Initialize करें।
  // इससे Device Token Supabase में Save होगा।
  await FcmService.instance.initialize();

  if (!mounted) return;

  _showMessage('Login successful!');

  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => HomeScreen()),
    (route) => false,
  );
  WidgetsBinding.instance.addPostFrameCallback((_) {
    FcmService.instance.consumePendingNotificationNavigation();
  });
} else {
        // Student Registration
        final response = await supabase.auth.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          
          // Email Verification के बाद App पर वापस आने का URL
          emailRedirectTo: 'testkosh://login-callback/',
          
          // Student की जानकारी Supabase में सेव होगी
          data: {
            'full_name': _nameController.text.trim(),
          
            'mobile_number': _mobileController.text.trim(),
          },
        );

        if (!mounted) return;

    if (response.session != null) {
      // Registration के साथ Session मिल गया है।
      // अब Firebase Notification Initialize करें।
      await FcmService.instance.initialize();

      if (!mounted) return;

      _showMessage('Registration successful!');

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => HomeScreen()),
        (route) => false,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        FcmService.instance.consumePendingNotificationNavigation();
      });
    } else {
      // Email Verification जरूरी है।
      // Verification के बाद Login करने पर FCM Initialize होगा।
      _showMessage(
        'Registration successful! Email पर भेजे गए confirmation link को खोलें।',
      );

      setState(() => _isLogin = true);
    }
      }
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (error) {
      if (mounted) {
        _showMessage('कुछ समस्या हुई। कृपया दोबारा प्रयास करें।');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();

    if (email.isEmpty || !email.contains('@')) {
      _showMessage('पहले अपना सही Email दर्ज करें।');
      return;
    }

    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email);

      if (mounted) {
        _showMessage('Password reset link आपके Email पर भेज दिया गया है।');
      }
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) _showMessage('Password reset नहीं हो पाया।');
    }
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
    String? prefixText,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: navy),
      suffixIcon: suffixIcon,
      prefixText: prefixText,
      filled: true,
      fillColor: context.tk.background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: context.tk.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: navy, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: this.context.tk.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 20),

                    // TestKosh Logo
                    Center(
                      child: Container(
                        height: 75,
                        width: 75,
                        decoration: BoxDecoration(
                          // Logo को premium gradient और soft shadow दें।
                          gradient: LinearGradient(
                            colors: [navy, this.context.tk.primary],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: navy.withValues(alpha: 0.20),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.menu_book_rounded,
                          color: Colors.white,
                          size: 42,
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),

                    Text(
                      'TestKosh',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: navy,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      'Prepare Smart. Achieve More.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: this.context.tk.textSecondary,
                        fontSize: 14,
                      ),
                    ),

                    const SizedBox(height: 30),

                    Text(
                      _isLogin ? 'Student Login' : 'Create Account',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        color: navy,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      _isLogin
                          ? 'अपने अकाउंट में Login करें'
                          : 'TestKosh पर अपना नया अकाउंट बनाएँ',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: this.context.tk.textSecondary),
                    ),

                    const SizedBox(height: 25),

                    // Full Name
                    if (!_isLogin) ...[
                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: _inputDecoration(
                          label: 'पूरा नाम',
                          icon: Icons.person_outline,
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'अपना पूरा नाम दर्ज करें';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Mobile Number
                      TextFormField(
                        controller: _mobileController,
                        keyboardType: TextInputType.phone,
                        maxLength: 10,
                        decoration: _inputDecoration(
                          label: 'मोबाइल नंबर',
                          icon: Icons.phone_android,
                          prefixText: '+91 ',
                        ).copyWith(counterText: ''),
                        validator: (value) {
                          if (value == null ||
                              !RegExp(r'^[6-9][0-9]{9}$')
                                  .hasMatch(value.trim())) {
                            return 'सही 10 अंकों का मोबाइल नंबर दर्ज करें';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Email
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _inputDecoration(
                        label: 'Email Address',
                        icon: Icons.email_outlined,
                      ),
                      validator: (value) {
                        if (value == null ||
                            !RegExp(r'^[^@]+@[^@]+\.[^@]+$')
                                .hasMatch(value.trim())) {
                          return 'सही Email Address दर्ज करें';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Password
                    TextFormField(
                      controller: _passwordController,
                      obscureText: !_showPassword,
                      decoration: _inputDecoration(
                        label: 'Password',
                        icon: Icons.lock_outline,
                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(() {
                              _showPassword = !_showPassword;
                            });
                          },
                          icon: Icon(
                            _showPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.length < 6) {
                          return 'Password कम से कम 6 अक्षर का होना चाहिए';
                        }
                        return null;
                      },
                    ),

                    // Confirm Password
                    if (!_isLogin) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _confirmPasswordController,
                        obscureText: !_showConfirmPassword,
                        decoration: _inputDecoration(
                          label: 'Confirm Password',
                          icon: Icons.lock_reset,
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() {
                                _showConfirmPassword =
                                    !_showConfirmPassword;
                              });
                            },
                            icon: Icon(
                              _showConfirmPassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value != _passwordController.text) {
                            return 'दोनों Password एक जैसे होने चाहिए';
                          }
                          return null;
                        },
                      ),
                    ],

                    if (_isLogin)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _forgotPassword,
                          child: Text(
                            'Forgot Password?',
                            style: TextStyle(color: navy),
                          ),
                        ),
                      ),

                    const SizedBox(height: 18),

                    // Submit Button
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _submitForm,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: orange,
                          foregroundColor: Colors.white,
                          elevation: 3,
                          shadowColor: orange.withValues(alpha: 0.28),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _isLoading
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : Text(
                                _isLogin ? 'Login करें' : 'Register करें',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Switch Login / Registration
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _isLogin
                              ? 'नया अकाउंट नहीं है? '
                              : 'पहले से अकाउंट है? ',
                        ),
                        TextButton(
                          onPressed: _isLoading
                              ? null
                              : () {
                                  setState(() {
                                    _isLogin = !_isLogin;
                                    _formKey.currentState?.reset();
                                  });
                                },
                          child: Text(
                            _isLogin ? 'Register करें' : 'Login करें',
                            style: TextStyle(
                              color: navy,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}