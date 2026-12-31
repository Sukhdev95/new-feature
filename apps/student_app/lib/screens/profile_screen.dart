import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:async';
import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'testkosh_theme.dart';

import 'auth_screen.dart';
import '../widgets/ask_help_sheet.dart';
import '../services/fcm_service.dart';
// App की भाषा प्राप्त करने और बदलने की Service
import '../services/language_service.dart';
// भाषा चुनने का Widget
import '../widgets/language_selector.dart';
import '../widgets/theme_selector.dart';
import '../widgets/delete_account.dart';

// Student की Profile और Logout Screen
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Supabase Database से कनेक्शन
  final supabase = Supabase.instance.client;

  // Student की Profile जानकारी लाने के लिए Future और Local Cache
  late Future<Map<String, dynamic>?> profileFuture;
  Map<String, dynamic>? _cachedProfile;

  bool _isNetworkError(Object error) {
    if (error is TimeoutException || error is AuthRetryableFetchException) {
      return true;
    }
    final text = error.toString().toLowerCase();
    return text.contains('socketexception') ||
        text.contains('clientexception') ||
        text.contains('failed host lookup') ||
        text.contains('network is unreachable') ||
        text.contains('connection refused') ||
        text.contains('connection reset') ||
        text.contains('connection closed') ||
        text.contains('timed out') ||
        text.contains('no address associated');
  }

  Map<String, dynamic> _metadataProfile(User user) {
    return {
      'id': user.id,
      'full_name': user.userMetadata?['full_name'],
      'mobile_number': user.userMetadata?['mobile_number'],
    };
  }

  @override
  void initState() {
    super.initState();

    // Screen खुलते ही Profile Database से लाएँ
    profileFuture = loadProfile();
  }

  // Supabase profiles Table से Student की जानकारी प्राप्त करना
  Future<Map<String, dynamic>?> loadProfile() async {
    final user = supabase.auth.currentUser;

    // अगर कोई User Login नहीं है तो null लौटाएँ
    if (user == null) return null;

    try {
      final response = await supabase
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));

      final metaPriority = user.userMetadata?['profile_meta_priority'] == true;
      final merged = <String, dynamic>{
        ..._metadataProfile(user),
        ...?response,
        if (metaPriority) ..._metadataProfile(user),
      };
      // यदि पहले auth metadata से update हुआ है तो उसे भी सुरक्षित रखें
      final metaName = user.userMetadata?['full_name']?.toString().trim();
      final dbName = merged['full_name']?.toString().trim();
      if ((dbName == null || dbName.isEmpty) &&
          metaName != null &&
          metaName.isNotEmpty) {
        merged['full_name'] = metaName;
      }
      final metaMobile = user.userMetadata?['mobile_number']?.toString().trim();
      final dbMobile = merged['mobile_number']?.toString().trim();
      if ((dbMobile == null || dbMobile.isEmpty) &&
          metaMobile != null &&
          metaMobile.isNotEmpty) {
        merged['mobile_number'] = metaMobile;
      }

      _cachedProfile = merged;
      return merged;
    } catch (error) {
      debugPrint('PROFILE LOAD ERROR: $error');
      // नेटवर्क न होने पर भी cached profile या active session metadata दिखाएँ
      if (_cachedProfile != null) return _cachedProfile;
      final fallback = _metadataProfile(user);
      _cachedProfile = fallback;
      return fallback;
    }
  }

  Future<void> _refreshProfile({bool silent = false}) async {
    final user = supabase.auth.currentUser;
    if (user == null) return;
    try {
      final response = await supabase
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      if (!mounted) return;
      final metaPriority = user.userMetadata?['profile_meta_priority'] == true;
      final merged = <String, dynamic>{
        ..._metadataProfile(user),
        ...?_cachedProfile,
        ...?response,
        if (metaPriority) ..._metadataProfile(user),
      };
      setState(() {
        _cachedProfile = merged;
        profileFuture = Future.value(merged);
      });
    } catch (error) {
      debugPrint('PROFILE REFRESH ERROR: $error');
      if (!silent && mounted) {
        final language = LanguageService.of(context);
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              language.text(
                hi: 'इंटरनेट कनेक्शन नहीं है। सहेजी गई प्रोफाइल दिखाई जा रही है।',
                en: 'No internet connection. Showing saved profile.',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _openEditProfileDialog(Map<String, dynamic>? profile) async {
    final language = LanguageService.of(context);
    final user = supabase.auth.currentUser;
    if (user == null) return;

    final nameController = TextEditingController(
      text: (profile?['full_name'] ?? user.userMetadata?['full_name'] ?? '')
          .toString(),
    );
    final mobileController = TextEditingController(
      text: (profile?['mobile_number'] ??
              user.userMetadata?['mobile_number'] ??
              '')
          .toString(),
    );

    bool isSaving = false;
    String? errorText;
    bool isOfflineError = false;
    Map<String, dynamic>? savedValues;
    bool savedToTable = false;

    final updated = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                language.text(hi: 'प्रोफाइल संपादित करें', en: 'Edit Profile'),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      enabled: !isSaving,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: language.text(hi: 'पूरा नाम', en: 'Full Name'),
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: mobileController,
                      enabled: !isSaving,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: language.text(
                          hi: 'मोबाइल नंबर',
                          en: 'Mobile Number',
                        ),
                        prefixIcon: const Icon(Icons.phone_outlined),
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: this.context.tk.errorSoft,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: this.context.tk.error.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              isOfflineError
                                  ? Icons.wifi_off_rounded
                                  : Icons.error_outline_rounded,
                              color: this.context.tk.error,
                              size: 17,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                errorText!,
                                style: TextStyle(
                                  color: this.context.tk.error,
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isSaving ? null : () => Navigator.pop(dialogContext, false),
                  child: Text(language.text(hi: 'रद्द करें', en: 'Cancel')),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final trimmedName = nameController.text.trim();
                          final trimmedMobile = mobileController.text.trim();
                          final digitsOnly =
                              trimmedMobile.replaceAll(RegExp(r'\D'), '');

                          if (trimmedName.length < 2) {
                            setDialogState(() {
                              isOfflineError = false;
                              errorText = language.text(
                                hi: 'कृपया सही पूरा नाम दर्ज करें।',
                                en: 'Please enter a valid full name.',
                              );
                            });
                            return;
                          }
                          if (trimmedMobile.isNotEmpty &&
                              (digitsOnly.length < 10 ||
                                  digitsOnly.length > 15)) {
                            setDialogState(() {
                              isOfflineError = false;
                              errorText = language.text(
                                hi: 'कृपया मान्य मोबाइल नंबर दर्ज करें।',
                                en: 'Please enter a valid mobile number.',
                              );
                            });
                            return;
                          }

                          setDialogState(() {
                            isSaving = true;
                            isOfflineError = false;
                            errorText = null;
                          });

                          final normalizedMobile =
                              trimmedMobile.isEmpty ? null : trimmedMobile;
                          bool savedInProfilesTable = false;
                          bool savedInAuthMetadata = false;
                          Object? lastError;

                          // 1) पहले सीधे profiles table पर UPDATE चलाएँ (upsert से
                          // INSERT RLS / NOT NULL constraint error आ सकता है)।
                          try {
                            final updatedRows = await supabase
                                .from('profiles')
                                .update({
                                  'full_name': trimmedName,
                                  'mobile_number': normalizedMobile,
                                })
                                .eq('id', user.id)
                                .select('id')
                                .timeout(const Duration(seconds: 10));

                            if (updatedRows.isNotEmpty) {
                              savedInProfilesTable = true;
                            } else {
                              // Row मौजूद न हो तो insert प्रयास करें।
                              await supabase.from('profiles').insert({
                                'id': user.id,
                                'full_name': trimmedName,
                                'mobile_number': normalizedMobile,
                              }).timeout(const Duration(seconds: 10));
                              savedInProfilesTable = true;
                            }
                          } catch (error) {
                            debugPrint('PROFILE TABLE SAVE ERROR: $error');
                            lastError = error;
                            if (_isNetworkError(error)) {
                              if (!dialogContext.mounted) return;
                              setDialogState(() {
                                isSaving = false;
                                isOfflineError = true;
                                errorText = language.text(
                                  hi: 'इंटरनेट कनेक्शन नहीं है। कृपया नेटवर्क चालू करके दोबारा प्रयास करें।',
                                  en: 'No internet connection. Please reconnect and try again.',
                                );
                              });
                              return;
                            }
                          }

                          // 2) Auth userMetadata भी अपडेट करें (और यदि profiles table
                          // पर student write RLS बंद हो, तो भी प्रोफाइल सुरक्षित रूप से सेव हो जाए)।
                          try {
                            await supabase.auth
                                .updateUser(
                                  UserAttributes(
                                    data: {
                                      'full_name': trimmedName,
                                      'mobile_number': trimmedMobile,
                                      'profile_meta_priority':
                                          !savedInProfilesTable,
                                    },
                                  ),
                                )
                                .timeout(const Duration(seconds: 10));
                            savedInAuthMetadata = true;
                          } catch (error) {
                            debugPrint('PROFILE AUTH METADATA ERROR: $error');
                            lastError ??= error;
                            if (!savedInProfilesTable &&
                                _isNetworkError(error)) {
                              if (!dialogContext.mounted) return;
                              setDialogState(() {
                                isSaving = false;
                                isOfflineError = true;
                                errorText = language.text(
                                  hi: 'इंटरनेट कनेक्शन नहीं है। कृपया नेटवर्क चालू करके दोबारा प्रयास करें।',
                                  en: 'No internet connection. Please reconnect and try again.',
                                );
                              });
                              return;
                            }
                          }

                          if (savedInProfilesTable || savedInAuthMetadata) {
                            savedToTable = savedInProfilesTable;
                            savedValues = {
                              'full_name': trimmedName,
                              'mobile_number': normalizedMobile,
                            };
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                            return;
                          }

                          if (!dialogContext.mounted) return;
                          final offline =
                              lastError != null && _isNetworkError(lastError);
                          setDialogState(() {
                            isSaving = false;
                            isOfflineError = offline;
                            errorText = offline
                                ? language.text(
                                    hi: 'इंटरनेट कनेक्शन नहीं है। कृपया नेटवर्क चालू करके दोबारा प्रयास करें।',
                                    en: 'No internet connection. Please reconnect and try again.',
                                  )
                                : language.text(
                                    hi: 'प्रोफाइल सेव नहीं हो सकी। कृपया थोड़ी देर बाद प्रयास करें।',
                                    en: 'Could not save profile. Please try again shortly.',
                                  );
                          });
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(language.text(hi: 'सेव करें', en: 'Save')),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    mobileController.dispose();

    if (updated == true && mounted) {
      if (savedValues != null) {
        final nextProfile = <String, dynamic>{
          ...?_cachedProfile,
          ...savedValues!,
        };
        setState(() {
          _cachedProfile = nextProfile;
          profileFuture = Future.value(nextProfile);
        });
      }
      // यदि profiles table अपडेट हुई हो तो background में server से sync करें
      if (savedToTable) {
        await _refreshProfile(silent: true);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            language.text(
              hi: 'प्रोफाइल सफलतापूर्वक अपडेट हो गई।',
              en: 'Profile updated successfully.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _openChangePasswordDialog() async {
    final language = LanguageService.of(context);
    final user = supabase.auth.currentUser;
    if (user == null) return;

    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();

    bool showNewPassword = false;
    bool showConfirmPassword = false;
    bool isSaving = false;
    String? errorText;

    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                language.text(hi: 'पासवर्ड बदलें', en: 'Change Password'),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: newPasswordController,
                      obscureText: !showNewPassword,
                      decoration: InputDecoration(
                        labelText: language.text(
                          hi: 'नया पासवर्ड',
                          en: 'New Password',
                        ),
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          onPressed: () {
                            setDialogState(() {
                              showNewPassword = !showNewPassword;
                            });
                          },
                          icon: Icon(
                            showNewPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmPasswordController,
                      obscureText: !showConfirmPassword,
                      decoration: InputDecoration(
                        labelText: language.text(
                          hi: 'नए पासवर्ड की पुष्टि करें',
                          en: 'Confirm New Password',
                        ),
                        prefixIcon: const Icon(Icons.lock_reset_rounded),
                        suffixIcon: IconButton(
                          onPressed: () {
                            setDialogState(() {
                              showConfirmPassword = !showConfirmPassword;
                            });
                          },
                          icon: Icon(
                            showConfirmPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorText!,
                        style: TextStyle(
                          color: this.context.tk.error,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isSaving ? null : () => Navigator.pop(dialogContext, false),
                  child: Text(language.text(hi: 'रद्द करें', en: 'Cancel')),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final newPassword = newPasswordController.text;
                          final confirmPassword = confirmPasswordController.text;

                          if (newPassword.length < 6) {
                            setDialogState(() {
                              errorText = language.text(
                                hi: 'नया पासवर्ड कम से कम 6 अक्षरों का होना चाहिए।',
                                en: 'New password must be at least 6 characters long.',
                              );
                            });
                            return;
                          }
                          if (newPassword != confirmPassword) {
                            setDialogState(() {
                              errorText = language.text(
                                hi: 'दोनों पासवर्ड एक जैसे होने चाहिए।',
                                en: 'Both passwords must match.',
                              );
                            });
                            return;
                          }

                          setDialogState(() {
                            isSaving = true;
                            errorText = null;
                          });

                          try {
                            await supabase.auth
                                .updateUser(
                                  UserAttributes(password: newPassword),
                                )
                                .timeout(const Duration(seconds: 10));
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          } on AuthException catch (error) {
                            if (!dialogContext.mounted) return;
                            final msg = error.message.toLowerCase();
                            setDialogState(() {
                              isSaving = false;
                              if (_isNetworkError(error)) {
                                errorText = language.text(
                                  hi: 'इंटरनेट कनेक्शन नहीं है। कृपया नेटवर्क चालू करके दोबारा प्रयास करें।',
                                  en: 'No internet connection. Please reconnect and try again.',
                                );
                              } else if (msg.contains('same password') ||
                                  msg.contains('different from the old password')) {
                                errorText = language.text(
                                  hi: 'नया पासवर्ड पुराने पासवर्ड से अलग होना चाहिए।',
                                  en: 'New password must be different from your current password.',
                                );
                              } else if (msg.contains('rate limit') ||
                                  msg.contains('too many requests')) {
                                errorText = language.text(
                                  hi: 'बहुत अधिक प्रयास हो गए हैं। कृपया थोड़ी देर बाद प्रयास करें।',
                                  en: 'Too many attempts. Please wait a moment and try again.',
                                );
                              } else {
                                errorText = language.text(
                                  hi: 'पासवर्ड अपडेट नहीं हो पाया। कृपया पुनः लॉगिन करके प्रयास करें।',
                                  en: 'Could not update password. Please sign in again and retry.',
                                );
                              }
                            });
                          } catch (_) {
                            if (!dialogContext.mounted) return;
                            setDialogState(() {
                              isSaving = false;
                              errorText = language.text(
                                hi: 'इंटरनेट कनेक्शन नहीं है। कृपया नेटवर्क जांचकर दोबारा प्रयास करें।',
                                en: 'No internet connection. Please check your network and try again.',
                              );
                            });
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(language.text(hi: 'अपडेट करें', en: 'Update')),
                ),
              ],
            );
          },
        );
      },
    );

    newPasswordController.dispose();
    confirmPasswordController.dispose();

    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            language.text(
              hi: 'पासवर्ड सफलतापूर्वक बदल दिया गया।',
              en: 'Password updated successfully.',
            ),
          ),
        ),
      );
    }
  }

  // GitHub Pages पर प्रकाशित TestKosh Legal Pages खोलें।
  static const String _legalBaseUrl =
      'https://sukhdev95.github.io/testkosh-legal/';

  Future<void> _openLegalPage(String page) async {
    final language = LanguageService.of(context);
    final uri = Uri.parse('$_legalBaseUrl$page');

    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              language.text(
                hi: 'पेज नहीं खुल पाया। कृपया बाद में प्रयास करें।',
                en: 'Could not open the page. Please try again later.',
              ),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              language.text(
                hi: 'पेज खोलने में समस्या आई।',
                en: 'Unable to open the page.',
              ),
            ),
          ),
        );
      }
    }
  }

  // Logout से पहले Confirmation लेना
  Future<void> logoutStudent() async {
    // Logout Dialog में चुनी हुई भाषा का उपयोग करें
    final language = LanguageService.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
          language.text(hi: 'लॉगआउट', en: 'Logout'),
        ),
          content: Text(
            language.text(
              hi: 'क्या आप वाकई अपने Account से Logout करना चाहते हैं?',
              en: 'Are you sure you want to log out of your account?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: Text(
                language.text(hi: 'रद्द करें', en: 'Cancel'),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: Text(
                language.text(hi: 'लॉगआउट', en: 'Logout')),
            ),
          ],
        );
      },
    );

    if (confirm != true || !mounted) return;

    try {
      // Logout से पहले इस Device का FCM Token mapping हटाएँ।
      try {
        await FcmService.instance.removeDeviceToken();
      } catch (_) {
        // Token cleanup fail होने पर भी Student Logout कर सके।
      }

      // Supabase से Student का Session समाप्त करना
      try {
        await FlutterLocalNotificationsPlugin().cancel(id: 7001);
      } catch (_) {}
      await supabase.auth.signOut();

      if (!mounted) return;

      // Logout के बाद Login Screen पर भेजना
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const AuthScreen(),
        ),
        (route) => false,
      );
    } on AuthException catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              language.text(
                hi: 'लॉगआउट नहीं हो पाया। कृपया पुनः प्रयास करें।',
                en: 'Could not log out. Please try again.',
              ),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              language.text(
                hi: 'लॉगआउट नहीं हो पाया।',
                en: 'Could not log out.',
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final navy = tk.primary;

    // वर्तमान में चुनी हुई भाषा प्राप्त करें
    final language = LanguageService.of(context);

    // वर्तमान Login User की जानकारी
    final user = supabase.auth.currentUser;

    return Scaffold(
      backgroundColor: tk.background,
      appBar: AppBar(
        backgroundColor: tk.surface,
        foregroundColor: navy,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          language.text(hi: 'मेरी प्रोफाइल', en: 'My Profile'),
          style: TextStyle(
            color: navy,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.none,
          ),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>?>(
      future: profileFuture,

      builder: (context, snapshot) {
        // पहली बार Database से जानकारी आने तक Loading दिखाएँ (cache हो तो flash न हो)
        if (snapshot.connectionState == ConnectionState.waiting &&
            _cachedProfile == null) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        // Database से जानकारी लाने में समस्या और कोई cache भी न हो
        if (snapshot.hasError && _cachedProfile == null && user == null) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  language.text(
                    hi: 'प्रोफाइल लोड नहीं हो पाई।',
                    en: 'Could not load profile.',
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      profileFuture = loadProfile();
                    });
                  },
                  child: Text(language.text(hi: 'दोबारा प्रयास करें', en: 'Retry')),
                ),
              ],
            ),
          );
        }

        // Database / Cached Profile की जानकारी प्राप्त करना
        final profile = _cachedProfile ?? snapshot.data;

        // Database में नाम न मिलने पर चुनी हुई भाषा में Student दिखाएँ
        final rawName = (profile?['full_name'] ??
                user?.userMetadata?['full_name'] ??
                '')
            .toString()
            .trim();
        final name = rawName.isNotEmpty
            ? rawName
            : language.text(hi: 'विद्यार्थी', en: 'Student');

        // Database में Mobile Number न मिलने पर यह Message दिखाएँ
        final mobile = profile?['mobile_number'] ??
            user?.userMetadata?['mobile_number'] ??
            language.text(hi: 'उपलब्ध नहीं', en: 'Not available');

        // Short Student ID (e.g. TK-1001)
        final studentCode = (profile?['student_code'] ?? '').toString().trim();

        // Login User का Email प्राप्त करें
        final email = user?.email ??
            language.text(hi: 'उपलब्ध नहीं', en: 'Not available');

        return RefreshIndicator(
          color: navy,
          onRefresh: _refreshProfile,
          child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Compact Profile Header: कम ऊँचाई में Avatar और Student Details
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [tk.header, tk.header],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: navy.withValues(alpha: 0.12),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      height: 54,
                      width: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.55),
                          width: 1.5,
                        ),
                      ),
                      child: Icon(
                        Icons.person_rounded,
                        color: tk.onHeader,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name.toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tk.onHeader,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.none,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tk.onHeader.withValues(alpha: 0.8),
                              fontSize: 12,
                              decoration: TextDecoration.none,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  language.text(
                                    hi: 'विद्यार्थी अकाउंट',
                                    en: 'Student Account',
                                  ),
                                  style: TextStyle(
                                    color: tk.onHeader,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ),
                              if (studentCode.isNotEmpty)
                                InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () {
                                    Clipboard.setData(
                                      ClipboardData(text: studentCode),
                                    );
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            language.text(
                                              hi: 'Student ID कॉपी हो गई: $studentCode',
                                              en: 'Student ID copied: $studentCode',
                                            ),
                                          ),
                                          duration: const Duration(seconds: 2),
                                        ),
                                      );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.35),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'ID: $studentCode',
                                          style: TextStyle(
                                            color: tk.onHeader,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.3,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.copy_rounded,
                                          size: 11,
                                          color: tk.onHeader.withValues(alpha: 0.85),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _profileSectionTitle(
                    language.text(
                      hi: 'व्यक्तिगत जानकारी',
                      en: 'Personal Information',
                    ),
                    Icons.badge_outlined,
                  ),
                  TextButton.icon(
                    onPressed: () => _openEditProfileDialog(profile),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: Text(
                      language.text(hi: 'संपादित करें', en: 'Edit'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: BoxDecoration(
                  color: tk.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: tk.border),
                ),
                child: Column(
                  children: [
                    profileItem(
                      Icons.person_outline_rounded,
                      language.text(hi: 'पूरा नाम', en: 'Full Name'),
                      name.toString(),
                    ),
                    Divider(height: 1, color: tk.border),
                    profileItem(
                      Icons.phone_outlined,
                      language.text(hi: 'मोबाइल नंबर', en: 'Mobile Number'),
                      mobile.toString(),
                    ),
                    Divider(height: 1, color: tk.border),
                    profileItem(
                      Icons.email_outlined,
                      language.text(hi: 'ईमेल पता', en: 'Email Address'),
                      email,
                    ),
                    Divider(height: 1, color: tk.border),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _openChangePasswordDialog,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        child: Row(
                          children: [
                            Container(
                              height: 40,
                              width: 40,
                              decoration: BoxDecoration(
                                color: tk.primarySoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.lock_reset_rounded,
                                color: tk.primary,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    language.text(
                                      hi: 'पासवर्ड बदलें',
                                      en: 'Change Password',
                                    ),
                                    style: TextStyle(
                                      color: tk.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    language.text(
                                      hi: 'अपने खाते का पासवर्ड सुरक्षित रूप से अपडेट करें',
                                      en: 'Update your account password securely',
                                    ),
                                    style: TextStyle(
                                      color: tk.textMuted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: tk.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 22),
              _profileSectionTitle(
                language.text(hi: 'ऐप सेटिंग्स', en: 'App Settings'),
                Icons.settings_outlined,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                decoration: BoxDecoration(
                  color: tk.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tk.border),
                ),
                child: Row(
                  children: [
                    Container(
                      height: 42,
                      width: 42,
                      decoration: BoxDecoration(
                        color: tk.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.language_rounded, color: navy, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        language.text(hi: 'ऐप की भाषा', en: 'App Language'),
                        style: TextStyle(
                          color: tk.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    const LanguageSelector(),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Container(
                decoration: BoxDecoration(
                  color: tk.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tk.border),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          height: 42,
                          width: 42,
                          decoration: BoxDecoration(
                            color: tk.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.brightness_6_rounded, color: navy, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            language.text(hi: 'ऐप की थीम', en: 'App Theme'),
                            style: TextStyle(
                              color: tk.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const ThemeSelector(),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              _profileSectionTitle(
                language.text(hi: 'कानूनी जानकारी और सहायता', en: 'Legal & Support'),
                Icons.gavel_rounded,
                
              ),
                    ListTile(
                      leading: Icon(Icons.support_agent_rounded, color: tk.accent),
                      title: Text(
                        language.text(hi: 'मदद / समस्या बताएँ (Ask)', en: 'Ask / Report an Issue'),
                        style: TextStyle(
                          color: tk.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        language.text(
                          hi: 'ऐप या टेस्ट से जुड़ी किसी भी समस्या की शिकायत करें',
                          en: 'Get help or report an app/question issue',
                        ),
                        style: TextStyle(color: tk.textMuted, fontSize: 11),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: tk.textMuted),
                      onTap: () => showAskHelpSheet(context),
                    ),
                    Divider(height: 1, color: tk.border),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: tk.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tk.border),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(Icons.privacy_tip_outlined, color: navy),
                      title: Text(
                        language.text(hi: 'गोपनीयता नीति', en: 'Privacy Policy'),
                        style: TextStyle(
                          color: tk.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: Icon(Icons.open_in_new_rounded, color: tk.textMuted, size: 18),
                      onTap: () => _openLegalPage('privacy-policy.html'),
                    ),
                    Divider(height: 1, color: tk.border),
                    ListTile(
                      leading: Icon(Icons.description_outlined, color: navy),
                      title: Text(
                        language.text(hi: 'उपयोग की शर्तें', en: 'Terms of Use'),
                        style: TextStyle(
                          color: tk.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: Icon(Icons.open_in_new_rounded, color: tk.textMuted, size: 18),
                      onTap: () => _openLegalPage('terms.html'),
                    ),
                    Divider(height: 1, color: tk.border),
                    ListTile(
                      leading: Icon(Icons.delete_forever_outlined, color: tk.error),
                      title: Text(
                        language.text(hi: 'खाता हटाएँ', en: 'Delete Account'),
                        style: TextStyle(
                          color: tk.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        language.text(
                          hi: 'खाता और उससे जुड़ा डेटा हटाने का अनुरोध',
                          en: 'Request deletion of your account and linked data',
                        ),
                        style: TextStyle(color: tk.textMuted, fontSize: 11),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: tk.textMuted, size: 18),
                      onTap: () => confirmAndDeleteAccount(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Container(
                decoration: BoxDecoration(
                  color: tk.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tk.errorSoft),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                  leading: Container(
                    height: 40,
                    width: 40,
                    decoration: BoxDecoration(
                      color: tk.errorSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.logout_rounded, color: tk.error),
                  ),
                  title: Text(
                    language.text(hi: 'लॉगआउट', en: 'Logout'),
                    style: TextStyle(
                      color: tk.error,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  subtitle: Text(
                    language.text(
                      hi: 'इस डिवाइस से अपना अकाउंट साइन आउट करें',
                      en: 'Sign out of your account on this device',
                    ),
                    style: TextStyle(
                      color: tk.textMuted,
                      fontSize: 11,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: tk.textMuted),
                  onTap: logoutStudent,
                ),
              ),
              const SizedBox(height: 22),
              Center(
                child: Text(
                  language.text(
                    hi: 'TestKosh • आपकी तैयारी, आपकी सफलता',
                    en: 'TestKosh • Your Preparation, Your Success',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: tk.textMuted,
                    fontSize: 11,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ],
          ),
        ),
        );
      },
      ),
    );
  }

  // Profile के Section Heading और Icon के लिए Reusable Widget
  Widget _profileSectionTitle(String title, IconData icon) {
    final tk = context.tk;
    return Row(
      children: [
        Icon(icon, color: tk.primary, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            color: tk.primary,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // Profile की जानकारी दिखाने के लिए Reusable Widget
  Widget profileItem(IconData icon, String title, String value) {
    final tk = context.tk;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: Row(
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: tk.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: tk.primary, size: 21),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: tk.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tk.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}