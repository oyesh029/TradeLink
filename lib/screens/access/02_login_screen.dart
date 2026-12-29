import 'package:flutter/material.dart';
import '../../config/app_config.dart';
import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/hover_fx.dart';
import '../../widgets/theme_toggle_button.dart';
import '../../widgets/tradelink_brand_logo.dart';
import '../insights/privacy_policy_screen.dart';
import '../logistics/logistics_story_screen.dart';
import '../shell/main_shell.dart';
import '02_account_type_screen.dart';
import '03_registration_screen.dart';

class LoginScreen extends StatefulWidget {
  final UserRole selectedRole;

  const LoginScreen({
    super.key,
    this.selectedRole = UserRole.agent,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthViewModel _authVm = AuthViewModel();
  late UserRole _activeRole;
  late TextEditingController _emailController;
  late TextEditingController _passwordController;
  bool _obscurePassword = true;

  bool get _isLoading => _authVm.isBusy;
  String? get _errorMessage => _authVm.errorMessage;

  @override
  void initState() {
    super.initState();
    _activeRole = widget.selectedRole;
    _authVm.addListener(_onVmChanged);
    // Offline demo builds pre-fill the classroom account; production never does.
    final prefill = AppConfig.demoAccountsEnabled && !_authVm.isFirebaseReady;
    _emailController = TextEditingController(text: prefill ? DemoAccounts.phone : '');
    _passwordController = TextEditingController(text: prefill ? DemoAccounts.password : '');
  }

  void _onVmChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _authVm.removeListener(_onVmChanged);
    _authVm.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _navigateToRegistration() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const RegistrationScreen()),
    );

    if (!mounted) return;

    if (result != null && result['registered'] == true) {
      setState(() {
        _emailController.text =
            result['email'] as String? ?? result['phone'] as String? ?? '';
        _passwordController.text = result['password'] as String? ?? '';
        final returnedRole = result['role'] as UserRole?;
        if (returnedRole != null) {
          _activeRole = returnedRole;
        }
      });
      _authVm.clearError();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Account registered in Firebase Auth! You can now sign in.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.successGreen,
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _performLogin() async {
    final identifier = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final state = TradeStateInherited.of(context);

    final result = await _authVm.signIn(
      identifier: identifier,
      password: password,
      role: _activeRole,
    );
    if (!mounted) return;

    if (result.success) {
      if (result.profile != null) {
        state.setCurrentUser(result.profile!);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                result.usedFirebase ? Icons.verified_user : Icons.check_circle,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  result.usedFirebase
                      ? (result.message ?? 'Signed in via Firebase Auth')
                      : '${result.message ?? 'Authenticated'} (${_getRoleTitle(_activeRole)})',
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.successGreen,
          duration: const Duration(seconds: 2),
        ),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainShell()),
      );
    } else if (!result.usedFirebase || _authVm.isFirebaseReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  result.usedFirebase
                      ? (result.message ?? 'Authentication failed.')
                      : 'No user exists with these credentials. Please register as a new user.',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.alertRed,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Register Now',
            textColor: Colors.white,
            onPressed: () => _navigateToRegistration(),
          ),
        ),
      );
    }
  }

  Future<void> _performBiometricLogin() async {
    String email = _emailController.text.trim().toLowerCase();
    if (email.isEmpty) {
      final lastEmail = await _authVm.getLastBiometricEmail();
      if (lastEmail != null && lastEmail.isNotEmpty) {
        email = lastEmail;
        _emailController.text = email;
      }
    }

    final isEnrolled = await _authVm.isBiometricEnabled(email);

    if (!isEnrolled) {
      if (!mounted) return;
      final isDark = TradeStateInherited.of(context).isDarkMode;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: isDark ? AppColors.sheetDark : AppColors.sheetLight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.fingerprint, color: AppColors.gold, size: 24),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Biometrics Not Enabled',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.textPrimaryDark : AppColors.deepNavy,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Biometric login (Fingerprint / Face ID) is currently turned OFF for ${email.isEmpty ? "your account" : email}.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.textPrimaryDark : AppColors.deepNavy,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceDark : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isDark ? AppColors.borderDark : const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'How to enable:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.tradeTeal : AppColors.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '1. Sign in normally with your password.\n2. Open Settings & Profile.\n3. Toggle ON "Fingerprint / Face ID Biometric Login".\n4. Return here anytime for instant 1-tap biometric unlock!',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Got It, Sign In with Password',
                style: TextStyle(
                  color: isDark ? AppColors.tradeTeal : AppColors.deepNavy,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
      return;
    }

    final bioResult = await _authVm.signInWithBiometrics(email);
    if (!mounted) return;

    if (bioResult.success && bioResult.profile != null) {
      final state = TradeStateInherited.of(context);
      state.setCurrentUser(bioResult.profile!);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.verified, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  bioResult.message ?? 'Biometric Verified! Welcome back, ${bioResult.profile!.fullName}',
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.successGreen,
          duration: const Duration(seconds: 2),
        ),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainShell()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(bioResult.message ?? 'Biometric verification cancelled or failed.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
    }
  }

  Future<void> _performGoogleLogin() async {
    final state = TradeStateInherited.of(context);
    final result = await _authVm.signInWithGoogle(role: _activeRole);
    if (!mounted) return;

    if (result.success) {
      if (result.profile != null) {
        state.setCurrentUser(result.profile!);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.verified_user, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(result.message ?? 'Signed in with Google'),
              ),
            ],
          ),
          backgroundColor: AppColors.successGreen,
          duration: const Duration(seconds: 2),
        ),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainShell()),
      );
    } else if (result.message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message!),
          backgroundColor: AppColors.alertRed,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  void _showPhoneOtpDialog() {
    final phoneCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    PhoneVerificationSession? session;
    String? dialogError;
    bool sending = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Continue with Phone (OTP)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                session == null
                    ? 'Enter your mobile number with country code. Firebase sends a 6-digit OTP via SMS (WhatsApp OTP requires a WhatsApp Business API server).'
                    : 'Enter the 6-digit verification code sent to ${phoneCtrl.text.trim()}.',
                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight),
              ),
              const SizedBox(height: 14),
              if (session == null)
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone number (e.g. +923001234567)',
                    prefixIcon: Icon(Icons.phone_outlined),
                    border: OutlineInputBorder(),
                  ),
                )
              else
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: '6-digit OTP code',
                    prefixIcon: Icon(Icons.sms_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
              if (dialogError != null) ...[
                const SizedBox(height: 8),
                Text(
                  dialogError!,
                  style: const TextStyle(fontSize: 12, color: AppColors.alertRed),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: sending
                  ? null
                  : () async {
                      if (session == null) {
                        setDialog(() {
                          sending = true;
                          dialogError = null;
                        });
                        final res = await _authVm.sendPhoneOtp(
                          phoneNumber: phoneCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        if (res.error != null || res.session == null) {
                          setDialog(() {
                            sending = false;
                            dialogError = res.error ?? 'Could not send OTP.';
                          });
                          return;
                        }
                        if (res.session!.autoVerifiedUser != null) {
                          final verify = await _authVm.verifyPhoneOtp(
                            phoneNumber: phoneCtrl.text,
                            session: res.session!,
                            smsCode: '',
                            role: _activeRole,
                          );
                          if (!mounted) return;
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (verify.success && verify.profile != null) {
                            TradeStateInherited.of(context)
                                .setCurrentUser(verify.profile!);
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(builder: (_) => const MainShell()),
                            );
                          }
                          return;
                        }
                        setDialog(() {
                          session = res.session;
                          sending = false;
                        });
                      } else {
                        setDialog(() {
                          sending = true;
                          dialogError = null;
                        });
                        final verify = await _authVm.verifyPhoneOtp(
                          phoneNumber: phoneCtrl.text,
                          session: session!,
                          smsCode: otpCtrl.text,
                          role: _activeRole,
                        );
                        if (!ctx.mounted) return;
                        if (!verify.success) {
                          setDialog(() {
                            sending = false;
                            dialogError = verify.message ?? 'Invalid code.';
                          });
                          return;
                        }
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        if (verify.profile != null) {
                          TradeStateInherited.of(context)
                              .setCurrentUser(verify.profile!);
                        }
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(verify.message ?? 'Signed in via Phone OTP'),
                            backgroundColor: AppColors.successGreen,
                          ),
                        );
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (_) => const MainShell()),
                        );
                      }
                    },
              child: Text(
                sending
                    ? 'Please wait...'
                    : (session == null ? 'Send OTP' : 'Verify & Sign In'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showForgotPasswordDialog() {
    final resetCtrl = TextEditingController(text: _emailController.text.trim());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your registered email address. Firebase Auth will send a password reset link to your inbox.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondaryLight),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: resetCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Registered Email',
                prefixIcon: Icon(Icons.email_outlined),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final targetEmail = resetCtrl.text.trim();
              final err = await _authVm.sendPasswordReset(targetEmail);
              if (!mounted) return;
              if (err != null) {
                if (err.contains('valid email')) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(err), backgroundColor: AppColors.alertRed),
                  );
                  return;
                }
                if (ctx.mounted) Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(err), backgroundColor: AppColors.alertRed),
                );
                return;
              }
              if (ctx.mounted) Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Password reset link sent to $targetEmail.'),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            },
            child: const Text('Send Reset Link'),
          ),
        ],
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 920;
    final backendLabel = _authVm.isFirebaseReady
        ? 'Secured by Firebase Auth & Cloud Firestore'
        : 'Local Database: ${_authVm.databaseEngine}';

    final formColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isWide) ...[
          const Center(child: TradeLinkLogo(size: 50)),
          const SizedBox(height: 22),
        ],
        Text(
          'STEP 2 OF 2 • SIGN IN CREDENTIALS',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.3,
            color: Glass.dark(context) ? AppColors.tradeTeal : AppColors.oceanBlue,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Welcome Back',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: isWide ? 30 : 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
            color: Glass.text(context),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: HoverLift(
            lift: -1.5,
            scale: 1.02,
            child: GestureDetector(
              onTap: _backToRoleSelection,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: _getRoleColor(_activeRole).withValues(alpha: Glass.dark(context) ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: _getRoleColor(_activeRole).withValues(alpha: 0.38),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_getRoleIcon(_activeRole), size: 15, color: _getRoleColor(_activeRole)),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _getRoleTitle(_activeRole),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Glass.text(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.swap_horiz_rounded, size: 14, color: Glass.muted(context)),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        GlassCard(
          radius: 26,
          padding: EdgeInsets.all(isWide ? 24 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: _authVm.isFirebaseReady ? 'Email' : 'Email or phone',
                  prefixIcon: const Icon(Icons.alternate_email_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _performLogin(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _showForgotPasswordDialog,
                  child: const Text('Forgot password?'),
                ),
              ),
              if (_errorMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.alertRed.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, size: 16, color: AppColors.alertRed),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(fontSize: 12.5, color: AppColors.alertRed, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              GlassButton(
                label: 'Sign In as ${_getRoleTitle(_activeRole)}',
                loading: _isLoading,
                onPressed: _performLogin,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: Divider(color: Glass.muted(context).withValues(alpha: 0.3))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      'or continue with',
                      style: TextStyle(fontSize: 12, color: Glass.muted(context)),
                    ),
                  ),
                  Expanded(child: Divider(color: Glass.muted(context).withValues(alpha: 0.3))),
                ],
              ),
              const SizedBox(height: 12),
              GlassButton(
                label: 'Continue with Google',
                icon: Icons.g_mobiledata_rounded,
                secondary: true,
                onPressed: _isLoading ? null : _performGoogleLogin,
              ),
              const SizedBox(height: 10),
              GlassButton(
                label: 'Continue with Phone (SMS OTP)',
                icon: Icons.sms_outlined,
                secondary: true,
                onPressed: _isLoading ? null : _showPhoneOtpDialog,
              ),
              const SizedBox(height: 10),
              GlassButton(
                label: 'Use biometrics',
                icon: Icons.fingerprint_rounded,
                secondary: true,
                onPressed: _isLoading ? null : _performBiometricLogin,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('New here?', style: TextStyle(fontSize: 13.5, color: Glass.muted(context))),
            TextButton(
              onPressed: _navigateToRegistration,
              child: const Text('Create an account'),
            ),
          ],
        ),
        const PrivacyPolicyLink(),
        Text(
          backendLabel,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: Glass.muted(context).withValues(alpha: 0.85)),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  isWide ? 48 : 24,
                  isWide ? 76 : 70,
                  isWide ? 48 : 24,
                  28,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isWide ? 1120 : 440),
                  child: isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 10,
                              child: _LoginTrustShowcase(
                                roleTitle: _getRoleTitle(_activeRole),
                                roleColor: _getRoleColor(_activeRole),
                                roleIcon: _getRoleIcon(_activeRole),
                                onWatchJourney: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const LogisticsStoryScreen()),
                                ),
                              ),
                            ),
                            const SizedBox(width: 48),
                            Expanded(flex: 9, child: formColumn),
                          ],
                        )
                      : formColumn,
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  GlassBackButton(onPressed: _backToRoleSelection),
                  if (isWide) ...[
                    const SizedBox(width: 14),
                    const TradeLinkLogo(size: 30),
                    const SizedBox(width: 8),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: 'Trade', style: TextStyle(color: Glass.text(context))),
                          const TextSpan(text: 'Link', style: TextStyle(color: AppColors.tradeTeal)),
                        ],
                      ),
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                    ),
                  ],
                  const Spacer(),
                  const ThemeToggleButton(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _backToRoleSelection() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => AccountTypeScreen(initialRole: _activeRole)),
      );
    }
  }

  Color _getRoleColor(UserRole role) {
    switch (role) {
      case UserRole.importer:
        return AppColors.oceanBlue;
      case UserRole.exporter:
        return AppColors.gold;
      case UserRole.admin:
        return const Color(0xFF6366F1);
      case UserRole.agent:
        return AppColors.tradeTeal;
    }
  }

  String _getRoleTitle(UserRole role) {
    switch (role) {
      case UserRole.importer:
        return 'Importer (Buyer)';
      case UserRole.exporter:
        return 'Exporter (Supplier)';
      case UserRole.admin:
        return 'Administrator';
      case UserRole.agent:
        return 'Commission Agent';
    }
  }

  IconData _getRoleIcon(UserRole role) {
    switch (role) {
      case UserRole.importer:
        return Icons.south_west_rounded;
      case UserRole.exporter:
        return Icons.north_east_rounded;
      case UserRole.admin:
        return Icons.admin_panel_settings_outlined;
      case UserRole.agent:
        return Icons.handshake_outlined;
    }
  }
}

class _LoginTrustShowcase extends StatelessWidget {
  const _LoginTrustShowcase({
    required this.roleTitle,
    required this.roleColor,
    required this.roleIcon,
    required this.onWatchJourney,
  });

  final String roleTitle;
  final Color roleColor;
  final IconData roleIcon;
  final VoidCallback onWatchJourney;

  @override
  Widget build(BuildContext context) {
    final isDark = Glass.dark(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: roleColor.withValues(alpha: isDark ? 0.18 : 0.10),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: roleColor.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(roleIcon, size: 15, color: roleColor),
              const SizedBox(width: 8),
              Text(
                '$roleTitle Workspace',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: roleColor),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            colors: isDark
                ? const [Colors.white, Color(0xFF99F6E4), Color(0xFF38BDF8)]
                : const [AppColors.deepNavy, AppColors.oceanBlue, AppColors.tradeTeal],
          ).createShader(bounds),
          child: const Text(
            'Your global trade desk, secured end to end.',
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              height: 1.08,
              letterSpacing: -1.2,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Access live vessel tracking, HS duty intelligence, quotations, L/C workflows, and your built-in TradeLink AI advisor in one unified command center.',
          style: TextStyle(fontSize: 15.5, height: 1.5, color: Glass.muted(context)),
        ),
        const SizedBox(height: 28),
        const _SecurityFeatureRow(
          icon: Icons.shield_outlined,
          title: 'Argon2id & Zero-Trust RBAC',
          subtitle: 'RFC 9106 password hashing with server-enforced roles.',
          color: AppColors.tradeTeal,
        ),
        const SizedBox(height: 14),
        const _SecurityFeatureRow(
          icon: Icons.offline_bolt_outlined,
          title: 'Offline-First Resilience',
          subtitle: 'Keep working port-side with idempotent background sync.',
          color: AppColors.oceanBlue,
        ),
        const SizedBox(height: 14),
        const _SecurityFeatureRow(
          icon: Icons.auto_awesome_rounded,
          title: 'Built-in Trade AI Assistant',
          subtitle: 'Instant answers on HS codes, Incoterms, laws, and live deals.',
          color: AppColors.gold,
        ),
        const SizedBox(height: 28),
        HoverLift(
          child: GlassCard(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            onTap: onWatchJourney,
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.deepNavy, AppColors.tradeTeal],
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Explore the 4-Act Trade Journey',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Glass.text(context),
                        ),
                      ),
                      Text(
                        'Interactive reach-stacker to container vessel showcase',
                        style: TextStyle(fontSize: 12, color: Glass.muted(context)),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_rounded, size: 18, color: Glass.accent(context)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SecurityFeatureRow extends StatelessWidget {
  const _SecurityFeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: Glass.dark(context) ? 0.18 : 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Glass.text(context)),
              ),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
