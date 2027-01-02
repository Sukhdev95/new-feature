import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

import 'dart:async';
import 'home_screen.dart';

// Firebase Push Notification Service
import '../services/fcm_service.dart';
import '../services/language_service.dart';
import '../widgets/testkosh_logo.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();

  static const String _googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '1020515934320-em33tqvgalqmsv7efdgdl8j32dl2pbv7.apps.googleusercontent.com',
  );
  static bool _googleSignInInitialized = false;

  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _nameFocus = FocusNode();
  final _mobileFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmPasswordFocus = FocusNode();

  bool _isLogin = true;
  bool _isLoading = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;
  bool _needsEmailConfirmation = false;
  bool _isResendingVerification = false;

  Timer? _resendCooldownTimer;
  int _resendCooldownSeconds = 0;

  Color get navy => context.tk.primary;
  Color get orange => context.tk.accent;

  StreamSubscription<AuthState>? _authSub;
  bool _googlePending = false;

  @override
  void initState() {
    super.initState();
    try {
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
        if (!_googlePending || data.event != AuthChangeEvent.signedIn) return;
        _googlePending = false;
        await FcmService.instance.initialize();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => HomeScreen()),
          (route) => false,
        );
      });
    } catch (_) {
      // Widget tests में Supabase initialized न होने पर सुरक्षित fallback
    }
  }

  void _startResendCooldown([int seconds = 60]) {
    _resendCooldownTimer?.cancel();
    if (!mounted) return;
    setState(() => _resendCooldownSeconds = seconds);
    _resendCooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _resendCooldownSeconds = 0);
      } else {
        setState(() => _resendCooldownSeconds -= 1);
      }
    });
  }

  bool _isRateLimitError(String rawMessage) {
    final msg = rawMessage.toLowerCase();
    return msg.contains('rate limit') ||
        msg.contains('too many requests') ||
        msg.contains('for security purposes') ||
        msg.contains('over_email_send_rate_limit');
  }

  Future<void> _signInWithGoogle() async {
    final language = LanguageService.of(context);

    // Native Android/iOS in-app Google account picker when Web Client ID is configured.
    if (!kIsWeb && _googleWebClientId.isNotEmpty) {
      setState(() => _isLoading = true);
      try {
        final googleSignIn = GoogleSignIn.instance;
        if (!_googleSignInInitialized) {
          await googleSignIn.initialize(serverClientId: _googleWebClientId);
          _googleSignInInitialized = true;
        }

        final googleUser = await googleSignIn.authenticate();
        final idToken = googleUser.authentication.idToken;
        if (idToken == null || idToken.isEmpty) {
          throw const AuthException('Google ID token not received.');
        }

        await Supabase.instance.client.auth.signInWithIdToken(
          provider: OAuthProvider.google,
          idToken: idToken,
        );

        await FcmService.instance.initialize();
        if (!mounted) return;

        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => HomeScreen()),
          (route) => false,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          FcmService.instance.consumePendingNotificationNavigation();
        });
      } on GoogleSignInException catch (error) {
        if (error.code != GoogleSignInExceptionCode.canceled && mounted) {
          _showMessage(
            language.text(
              hi: 'Google लॉगिन नहीं हो सका। कृपया दोबारा प्रयास करें।',
              en: 'Google sign-in failed. Please try again.',
            ),
          );
        }
      } on AuthException catch (error) {
        if (mounted) {
          _showMessage(_friendlyAuthError(error.message, language));
        }
      } catch (_) {
        if (mounted) {
          _showMessage(
            language.text(
              hi: 'Google लॉगिन नहीं हो सका। कृपया दोबारा प्रयास करें।',
              en: 'Google sign-in failed. Please try again.',
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
      return;
    }

    // Safe fallback to OAuth flow when Web Client ID is not configured or on Web.
    _googlePending = true;
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'testkosh://login-callback/',
      );
    } catch (_) {
      _googlePending = false;
      if (mounted) {
        _showMessage(
          language.text(
            hi: 'Google लॉगिन नहीं हो सका। कृपया दोबारा प्रयास करें।',
            en: 'Google login failed. Please try again.',
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _resendCooldownTimer?.cancel();
    _nameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameFocus.dispose();
    _mobileFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmPasswordFocus.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _friendlyAuthError(String rawMessage, LanguageService language) {
    final msg = rawMessage.toLowerCase();
    if (msg.contains('invalid login credentials') ||
        msg.contains('invalid_credentials')) {
      return language.text(
        hi: 'ईमेल या पासवर्ड गलत है। कृपया दोबारा जांचकर प्रयास करें।',
        en: 'Incorrect email or password. Please check and try again.',
      );
    }
    if (msg.contains('email not confirmed')) {
      return language.text(
        hi: 'आपका ईमेल अभी सत्यापित नहीं हुआ है। कृपया ईमेल लिंक खोलें या नीचे से दोबारा भेजें।',
        en: 'Your email is not verified yet. Open the confirmation link or resend it below.',
      );
    }
    if (msg.contains('user already registered') ||
        msg.contains('already exists')) {
      return language.text(
        hi: 'यह ईमेल पहले से पंजीकृत है। कृपया सीधे लॉगिन करें।',
        en: 'This email is already registered. Please log in instead.',
      );
    }
    if (msg.contains('password should be at least') ||
        msg.contains('weak password')) {
      return language.text(
        hi: 'पासवर्ड कम से कम 6 अक्षरों का होना चाहिए।',
        en: 'Password must be at least 6 characters long.',
      );
    }
    if (_isRateLimitError(msg)) {
      return language.text(
        hi: 'बहुत अधिक प्रयास हो गए हैं। कृपया 1 मिनट प्रतीक्षा करें और ईमेल का Spam/Promotions फ़ोल्डर भी जांचें।',
        en: 'Too many attempts. Please wait 1 minute and check your email Spam/Promotions folder.',
      );
    }
    if (msg.contains('network') ||
        msg.contains('socket') ||
        msg.contains('failed host lookup') ||
        msg.contains('connection')) {
      return language.text(
        hi: 'इंटरनेट कनेक्शन उपलब्ध नहीं है। कृपया नेटवर्क जांचें।',
        en: 'No internet connection. Please check your network and try again.',
      );
    }
    return language.text(
      hi: 'प्रमाणीकरण में समस्या आई। कृपया दोबारा प्रयास करें।',
      en: 'Authentication failed. Please try again.',
    );
  }

  Future<void> _resendVerificationEmail() async {
    if (_resendCooldownSeconds > 0 || _isResendingVerification) return;
    final language = LanguageService.of(context);
    final email = _emailController.text.trim();

    if (email.isEmpty || !RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(email)) {
      _showMessage(
        language.text(
          hi: 'पहले अपना सही ईमेल पता दर्ज करें।',
          en: 'Please enter a valid email address first.',
        ),
      );
      return;
    }

    setState(() => _isResendingVerification = true);

    try {
      await Supabase.instance.client.auth.resend(
        type: OtpType.signup,
        email: email,
        emailRedirectTo: 'testkosh://login-callback/',
      );
      if (mounted) {
        _startResendCooldown(60);
        _showMessage(
          language.text(
            hi: 'सत्यापन लिंक आपके ईमेल पर दोबारा भेज दिया गया है। Inbox और Spam दोनों जांचें।',
            en: 'Verification link resent. Please check both your Inbox and Spam folder.',
          ),
        );
      }
    } on AuthException catch (error) {
      if (mounted) {
        if (_isRateLimitError(error.message)) {
          _startResendCooldown(60);
        }
        _showMessage(_friendlyAuthError(error.message, language));
      }
    } catch (_) {
      if (mounted) {
        _showMessage(
          language.text(
            hi: 'सत्यापन ईमेल नहीं भेजा जा सका। कृपया बाद में प्रयास करें।',
            en: 'Could not resend verification email. Please try again later.',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isResendingVerification = false);
      }
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    final language = LanguageService.of(context);

    setState(() {
      _isLoading = true;
      _needsEmailConfirmation = false;
    });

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

        _showMessage(
          language.text(
            hi: 'लॉगिन सफल रहा!',
            en: 'Login successful!',
          ),
        );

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

          _showMessage(
            language.text(
              hi: 'रजिस्ट्रेशन सफल रहा!',
              en: 'Registration successful!',
            ),
          );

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
            language.text(
              hi: 'रजिस्ट्रेशन सफल! ईमेल पर भेजे गए कन्फर्मेशन लिंक को खोलें।',
              en: 'Registration successful! Open the confirmation link sent to your email.',
            ),
          );

          setState(() {
            _isLogin = true;
            _needsEmailConfirmation = true;
          });
          _startResendCooldown(60);
        }
      }
    } on AuthException catch (error) {
      if (mounted) {
        if (_isLogin && error.message.toLowerCase().contains('email not confirmed')) {
          setState(() => _needsEmailConfirmation = true);
        }
        if (_isRateLimitError(error.message)) {
          _startResendCooldown(60);
        }
        _showMessage(_friendlyAuthError(error.message, language));
      }
    } catch (_) {
      if (mounted) {
        _showMessage(
          language.text(
            hi: 'कुछ समस्या हुई। कृपया इंटरनेट जांचकर दोबारा प्रयास करें।',
            en: 'Something went wrong. Please check your connection and try again.',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _forgotPassword() async {
    final language = LanguageService.of(context);
    final email = _emailController.text.trim();

    if (email.isEmpty || !RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(email)) {
      _showMessage(
        language.text(
          hi: 'पहले अपना सही ईमेल पता दर्ज करें।',
          en: 'Please enter a valid email address first.',
        ),
      );
      return;
    }

    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email, redirectTo: 'testkosh://login-callback/');

      if (mounted) {
        _showMessage(
          language.text(
            hi: 'पासवर्ड रीसेट लिंक आपके ईमेल पर भेज दिया गया है।',
            en: 'A password reset link has been sent to your email.',
          ),
        );
      }
    } on AuthException catch (error) {
      if (mounted) {
        _showMessage(_friendlyAuthError(error.message, language));
      }
    } catch (_) {
      if (mounted) {
        _showMessage(
          language.text(
            hi: 'पासवर्ड रीसेट लिंक नहीं भेजा जा सका। कृपया पुनः प्रयास करें।',
            en: 'Could not send password reset link. Please try again.',
          ),
        );
      }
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
    final tk = context.tk;
    final language = LanguageService.of(context);

    return Scaffold(
      backgroundColor: tk.background,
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
                    const SizedBox(height: 8),

                    // एक Tap से Hindi और English भाषा बदलें।
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        onPressed: () {
                          language.setLanguage(language.isHindi ? 'en' : 'hi');
                        },
                        icon: const Icon(Icons.translate_rounded),
                        tooltip: language.text(
                          hi: 'Switch to English',
                          en: 'हिंदी में बदलें',
                        ),
                      ),
                    ),

                    // Official TestKosh Brand Logo
                    Center(
                      child: Container(
                        width: 156,
                        height: 156,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: tk.border, width: 1),
                          boxShadow: [
                            BoxShadow(
                              color: navy.withValues(alpha: 0.12),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const TestKoshLogo(
                          size: 134,
                          showText: true,
                          light: false,
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    Text(
                      _isLogin
                          ? language.text(hi: 'विद्यार्थी लॉगिन', en: 'Student Login')
                          : language.text(hi: 'नया अकाउंट बनाएँ', en: 'Create Account'),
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
                          ? language.text(
                              hi: 'अपने अकाउंट में लॉगिन करें',
                              en: 'Sign in to continue your exam preparation',
                            )
                          : language.text(
                              hi: 'TestKosh पर अपना नया अकाउंट बनाएँ',
                              en: 'Create your new student account on TestKosh',
                            ),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: tk.textSecondary),
                    ),

                    const SizedBox(height: 25),

                    // Full Name
                    if (!_isLogin) ...[
                      TextFormField(
                        controller: _nameController,
                        focusNode: _nameFocus,
                        textInputAction: TextInputAction.next,
                        onFieldSubmitted: (_) => _mobileFocus.requestFocus(),
                        textCapitalization: TextCapitalization.words,
                        decoration: _inputDecoration(
                          label: language.text(hi: 'पूरा नाम', en: 'Full Name'),
                          icon: Icons.person_outline,
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return language.text(
                              hi: 'अपना पूरा नाम दर्ज करें',
                              en: 'Please enter your full name',
                            );
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Mobile Number
                      TextFormField(
                        controller: _mobileController,
                        focusNode: _mobileFocus,
                        textInputAction: TextInputAction.next,
                        onFieldSubmitted: (_) => _emailFocus.requestFocus(),
                        keyboardType: TextInputType.phone,
                        maxLength: 10,
                        decoration: _inputDecoration(
                          label: language.text(hi: 'मोबाइल नंबर', en: 'Mobile Number'),
                          icon: Icons.phone_android,
                          prefixText: '+91 ',
                        ).copyWith(counterText: ''),
                        validator: (value) {
                          if (value == null ||
                              !RegExp(r'^[6-9][0-9]{9}$')
                                  .hasMatch(value.trim())) {
                            return language.text(
                              hi: 'सही 10 अंकों का मोबाइल नंबर दर्ज करें',
                              en: 'Enter a valid 10-digit mobile number',
                            );
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Email
                    TextFormField(
                      controller: _emailController,
                      focusNode: _emailFocus,
                      textInputAction: TextInputAction.next,
                      onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                      autofillHints: const [AutofillHints.email],
                      keyboardType: TextInputType.emailAddress,
                      decoration: _inputDecoration(
                        label: language.text(hi: 'ईमेल पता', en: 'Email Address'),
                        icon: Icons.email_outlined,
                      ),
                      validator: (value) {
                        if (value == null ||
                            !RegExp(r'^[^@]+@[^@]+\.[^@]+$')
                                .hasMatch(value.trim())) {
                          return language.text(
                            hi: 'सही ईमेल पता दर्ज करें',
                            en: 'Please enter a valid email address',
                          );
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Password
                    TextFormField(
                      controller: _passwordController,
                      focusNode: _passwordFocus,
                      textInputAction:
                          _isLogin ? TextInputAction.done : TextInputAction.next,
                      onFieldSubmitted: (_) {
                        if (_isLogin) {
                          if (!_isLoading) _submitForm();
                        } else {
                          _confirmPasswordFocus.requestFocus();
                        }
                      },
                      obscureText: !_showPassword,
                      decoration: _inputDecoration(
                        label: language.text(hi: 'पासवर्ड', en: 'Password'),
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
                          return language.text(
                            hi: 'पासवर्ड कम से कम 6 अक्षर का होना चाहिए',
                            en: 'Password must be at least 6 characters',
                          );
                        }
                        return null;
                      },
                    ),

                    // Confirm Password
                    if (!_isLogin) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _confirmPasswordController,
                        focusNode: _confirmPasswordFocus,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) {
                          if (!_isLoading) _submitForm();
                        },
                        obscureText: !_showConfirmPassword,
                        decoration: _inputDecoration(
                          label: language.text(
                            hi: 'पासवर्ड की पुष्टि करें',
                            en: 'Confirm Password',
                          ),
                          icon: Icons.lock_reset,
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() {
                                _showConfirmPassword = !_showConfirmPassword;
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
                            return language.text(
                              hi: 'दोनों पासवर्ड एक जैसे होने चाहिए',
                              en: 'Both passwords must match',
                            );
                          }
                          return null;
                        },
                      ),
                    ],

                    if (_isLogin)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _isLoading ? null : _forgotPassword,
                          child: Text(
                            language.text(
                              hi: 'पासवर्ड भूल गए?',
                              en: 'Forgot Password?',
                            ),
                            style: TextStyle(color: navy),
                          ),
                        ),
                      ),

                    if (_isLogin && _needsEmailConfirmation) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: tk.accentSoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: tk.warning.withValues(alpha: 0.35)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.mark_email_unread_outlined,
                                  color: tk.warning,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    language.text(
                                      hi: 'ईमेल सत्यापन बाकी है',
                                      en: 'Email Verification Pending',
                                    ),
                                    style: TextStyle(
                                      color: tk.warning,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              language.text(
                                hi: 'लॉगिन से पहले अपने ईमेल इनबॉक्स (या स्पैम फ़ोल्डर) में आए लिंक को खोलें।',
                                en: 'Open the confirmation link in your email inbox (or spam folder) before signing in.',
                              ),
                              style: TextStyle(
                                color: tk.textSecondary,
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                onPressed: (_isResendingVerification ||
                                        _resendCooldownSeconds > 0)
                                    ? null
                                    : _resendVerificationEmail,
                                icon: _isResendingVerification
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.send_rounded, size: 16),
                                label: Text(
                                  _resendCooldownSeconds > 0
                                      ? language.text(
                                          hi: 'दोबारा भेजें (${_resendCooldownSeconds}s)',
                                          en: 'Resend in ${_resendCooldownSeconds}s',
                                        )
                                      : language.text(
                                          hi: 'सत्यापन ईमेल दोबारा भेजें',
                                          en: 'Resend Verification Email',
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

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
                                _isLogin
                                    ? language.text(hi: 'लॉगिन करें', en: 'Login')
                                    : language.text(hi: 'रजिस्टर करें', en: 'Register'),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    OutlinedButton.icon(
                      onPressed: _isLoading ? null : _signInWithGoogle,
                      icon: const Icon(Icons.g_mobiledata, size: 30),
                      label: const Text('Continue with Google'),
                    ),
                    const SizedBox(height: 12),

                    // Switch Login / Registration
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _isLogin
                              ? language.text(
                                  hi: 'नया अकाउंट नहीं है? ',
                                  en: "Don't have an account? ",
                                )
                              : language.text(
                                  hi: 'पहले से अकाउंट है? ',
                                  en: 'Already have an account? ',
                                ),
                        ),
                        TextButton(
                          onPressed: _isLoading
                              ? null
                              : () {
                                  setState(() {
                                    _isLogin = !_isLogin;
                                    _needsEmailConfirmation = false;
                                    _formKey.currentState?.reset();
                                  });
                                },
                          child: Text(
                            _isLogin
                                ? language.text(hi: 'रजिस्टर करें', en: 'Register')
                                : language.text(hi: 'लॉगिन करें', en: 'Login'),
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