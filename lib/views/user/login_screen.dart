import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_styles.dart';
import '../../providers/auth_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../providers/user_provider.dart';
import '../main_navigation_screen.dart';
import '../shared/custom_button.dart';
import '../shared/custom_text_field.dart';
import '../shared/app_logo.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  bool _isPasswordVisible = false;
  bool _otpSent = false;
  String _selectedCountryCode = '+1';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  String _buildFullPhone() {
    final raw = _phoneController.text.trim().replaceAll(RegExp(r'\s+'), '');
    if (raw.isEmpty) return '';
    return raw.startsWith('+') ? raw : '$_selectedCountryCode$raw';
  }

  Future<void> _handleSendOtp() async {
    final fullPhone = _buildFullPhone();
    if (fullPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter your mobile phone number."),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final res = await auth.requestPhoneOtp(fullPhone);
    if (!mounted) return;

    final ok = res['success'] != false && res['status'] != 'error';
    if (ok) {
      setState(() => _otpSent = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ?? "Verification code sent to $fullPhone"),
          backgroundColor: AppColors.successGreen,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ?? "Failed to send OTP."),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  void _handleLogin({bool forceLogin = false}) async {
    if (_tabController.index == 0 && !_formKey.currentState!.validate()) return;
    if (_tabController.index == 1) {
      if (_buildFullPhone().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please enter your mobile phone number."), backgroundColor: AppColors.errorRed),
        );
        return;
      }
      if (_otpController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please enter the 6-digit OTP code."), backgroundColor: AppColors.errorRed),
        );
        return;
      }
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final emailOrPhone = _tabController.index == 0
        ? _emailController.text.trim()
        : _buildFullPhone();
    final password = _tabController.index == 0 ? _passwordController.text.trim() : null;
    final otp = _tabController.index == 1 ? _otpController.text.trim() : null;

    final response = await auth.login(
      emailOrPhone,
      password,
      otp: otp,
      forceLogin: forceLogin,
    );

    if (response.success && response.token != null && mounted) {
      final userProv = Provider.of<UserProvider>(context, listen: false);
      await userProv.fetchUserProfile();
      final user = userProv.user;
      final role = (response.userRole ?? user?.role ?? '').toLowerCase();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Welcome back, ${user?.fullName ?? 'User'}!"),
          backgroundColor: AppColors.successGreen,
        ),
      );

      Provider.of<NavigationProvider>(context, listen: false).setTab(0);
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
        (route) => false,
      );
    } else if ((response.requiresConfirmation || response.isAlreadyLoggedIn) && !forceLogin && mounted) {
      _showDuplicateLoginModal();
    } else if (auth.errorMessage != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.errorMessage!),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  void _showDuplicateLoginModal() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Color(0xFFFEF3C7),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 24),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                "Active Session Detected",
                style: TextStyle(color: AppColors.textPrimaryLight, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: const Text(
          "You are already signed in on another device or session. Would you like to terminate the existing session and sign in here?",
          style: TextStyle(color: AppColors.textSecondaryLight, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel", style: TextStyle(color: AppColors.textSecondaryLight, fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _handleLogin(forceLogin: true);
            },
            child: const Text("Force Sign In", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        title: const AppLogo(height: 32, isDarkBackground: true),
        backgroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Top Tonal Curved Banner (Matching Original Web App)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFF9F7FF), Color(0xFFEEF3FF)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Column(
                children: [
                  const AppLogo(height: 44, showSubtitle: true, isDarkBackground: false),
                  const SizedBox(height: 8),
                  const Text(
                    "Your path to clarity begins here",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimaryLight,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Speak with trusted psychic advisors for peace, insight, and confidence.",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Auth Method Tabs (Email/Passkey vs OTP)
                    TabBar(
                      controller: _tabController,
                      indicatorColor: AppColors.primary,
                      labelColor: AppColors.primary,
                      unselectedLabelColor: AppColors.textSecondaryLight,
                      labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      tabs: const [
                        Tab(text: "Email / Passkey"),
                        Tab(text: "Phone OTP"),
                      ],
                    ),

                    const SizedBox(height: 20),

                    if (auth.errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorRed.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.errorRed.withOpacity(0.4)),
                        ),
                        child: Text(
                          auth.errorMessage!,
                          style: const TextStyle(color: AppColors.errorRed, fontSize: 13),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    SizedBox(
                      height: 280,
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          // Tab 1: Email & Passkey
                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                CustomTextField(
                                  controller: _emailController,
                                  labelText: "Email or Mobile Number",
                                  prefixIcon: Icons.email_outlined,
                                  keyboardType: TextInputType.emailAddress,
                                  validator: (v) => v == null || v.isEmpty ? "Email/Mobile is required" : null,
                                ),
                                const SizedBox(height: 14),
                                CustomTextField(
                                  controller: _passwordController,
                                  labelText: "Passkey / Password",
                                  prefixIcon: Icons.lock_outline_rounded,
                                  obscureText: !_isPasswordVisible,
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                                      color: AppColors.textSecondaryLight,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _isPasswordVisible = !_isPasswordVisible;
                                      });
                                    },
                                  ),
                                  validator: (v) => v == null || v.isEmpty ? "Passkey is required" : null,
                                ),
                                const SizedBox(height: 20),
                                CustomButton(
                                  text: "Sign In",
                                  isLoading: auth.isLoading,
                                  onPressed: () => _handleLogin(),
                                ),
                              ],
                            ),
                          ),

                          // Tab 2: Phone OTP
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 96,
                                    child: DropdownButtonFormField<String>(
                                      value: _selectedCountryCode,
                                      decoration: InputDecoration(
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                                        filled: true,
                                        fillColor: const Color(0xFFF8FAFC),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                        ),
                                      ),
                                      items: const ['+1', '+91', '+44', '+61', '+971']
                                          .map((c) => DropdownMenuItem(value: c, child: Text(c, style: TextStyle(fontWeight: FontWeight.w600))))
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) setState(() => _selectedCountryCode = v);
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: CustomTextField(
                                      controller: _phoneController,
                                      labelText: "Mobile Phone Number",
                                      prefixIcon: Icons.phone_android_rounded,
                                      keyboardType: TextInputType.phone,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (_otpSent) ...[
                                CustomTextField(
                                  controller: _otpController,
                                  labelText: "Enter 6-digit OTP Code",
                                  prefixIcon: Icons.pin_outlined,
                                  keyboardType: TextInputType.number,
                                ),
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: auth.isLoading ? null : _handleSendOtp,
                                    child: const Text("Resend OTP"),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              CustomButton(
                                text: _otpSent ? "Verify & Sign In" : "Send Verification OTP",
                                isLoading: auth.isLoading,
                                onPressed: () {
                                  if (!_otpSent) {
                                    _handleSendOtp();
                                  } else {
                                    _handleLogin();
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Switch to Register
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "Don't have an account?",
                  style: TextStyle(color: AppColors.textSecondaryLight),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const RegisterScreen()),
                    );
                  },
                  child: const Text(
                    "Sign Up",
                    style: TextStyle(color: AppColors.ctaGreen, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

