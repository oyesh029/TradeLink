import 'package:flutter/material.dart';
import '../../config/app_config.dart';
import '../../database/local_database_service.dart';
import '../../services/biometric_auth_service.dart';
import '../../services/firebase_auth_service.dart';
import '../../utils/client_validators.dart';
import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/theme_toggle_button.dart';
import '../../widgets/tradelink_brand_logo.dart';
import '../insights/privacy_policy_screen.dart';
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
  late UserRole _activeRole;
  late TextEditingController _emailController;
  late TextEditingController _passwordController;
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _activeRole = widget.selectedRole;
    // Offline demo builds pre-fill the classroom account; production never does.
    final prefill = AppConfig.demoAccountsEnabled && !FirebaseAuthService.instance.isFirebaseReady;
    _emailController = TextEditingController(text: prefill ? DemoAccounts.phone : '');
    _passwordController = TextEditingController(text: prefill ? DemoAccounts.password : '');
  }

  @override
  void dispose() {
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
        _errorMessage = null;
      });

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

    if (FirebaseAuthService.instance.isFirebaseReady) {
      final emailError = ClientValidators.validateEmail(identifier);
      if (emailError != null) {
        setState(() => _errorMessage = emailError);
        return;
      }
      final passError = ClientValidators.validatePassword(password);
      if (passError != null) {
        setState(() => _errorMessage = passError);
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final state = TradeStateInherited.of(context);

    // Primary path: Real Firebase Authentication (Lab 3 & Lab 4)
    if (FirebaseAuthService.instance.isFirebaseReady) {
      try {
        final fbUser = await FirebaseAuthService.instance
            .signInWithEmailAndPassword(email: identifier, password: password);
        final profile = await FirebaseAuthService.instance.fetchUserProfile(
          fbUser,
          fallbackRole: _activeRole,
        );
        if (!mounted) return;
        if (profile != null) {
          state.setCurrentUser(profile);
        }
        await LocalDatabaseService.instance.saveLastSelectedRole(_activeRole);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.verified_user, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Signed in via Firebase Auth as ${profile?.fullName ?? fbUser.email}',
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
      } on AuthServiceException catch (e) {
        if (!mounted) return;
        setState(() => _errorMessage = e.message);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(e.message, style: const TextStyle(fontWeight: FontWeight.w600)),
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
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
      return;
    }

    // Fallback for offline/widget test environments without Firebase initialized
    final authenticatedUser = await LocalDatabaseService.instance.authenticateUser(
      email: identifier,
      password: password,
      expectedRole: _activeRole,
    );

    if (!mounted) return;

    if (authenticatedUser != null) {
      state.setCurrentUser(authenticatedUser);
      await LocalDatabaseService.instance.saveLastSelectedRole(_activeRole);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Authenticated via Local DB as ${authenticatedUser.fullName} (${_getRoleTitle(_activeRole)})'),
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
      setState(() {
        _errorMessage = 'No user exists with credentials "$identifier". Please register as a new user.';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'No user exists with these credentials. Please register as a new user.',
                  style: TextStyle(fontWeight: FontWeight.w600),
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

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _performBiometricLogin() async {
    String email = _emailController.text.trim().toLowerCase();
    if (email.isEmpty) {
      final lastEmail = await LocalDatabaseService.instance.getLastBiometricEmail();
      if (lastEmail != null && lastEmail.isNotEmpty) {
        email = lastEmail;
        _emailController.text = email;
      }
    }

    final isEnrolled = await BiometricAuthService.instance.isBiometricEnabledForUser(email);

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
              Text(
                'Biometrics Not Enabled',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isDark ? AppColors.textPrimaryDark : AppColors.deepNavy,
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

    setState(() => _isLoading = true);
    final bioResult = await BiometricAuthService.instance.authenticate(
      reason: 'Scan fingerprint or Face ID to access TradeLink Enterprise Platform',
    );

    if (!mounted) return;

    if (bioResult.success) {
      final user = await LocalDatabaseService.instance.authenticateViaBiometrics(email: email);
      if (!mounted) return;
      if (user != null) {
        final state = TradeStateInherited.of(context);
        state.setCurrentUser(user);
        await LocalDatabaseService.instance.saveLastSelectedRole(user.role);
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.verified, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Biometric Verified! Welcome back, ${user.fullName}'),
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
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(bioResult.errorMessage ?? 'Biometric verification cancelled or failed.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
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
              final err = ClientValidators.validateEmail(targetEmail);
              if (err != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(err), backgroundColor: AppColors.alertRed),
                );
                return;
              }
              Navigator.pop(ctx);
              try {
                if (FirebaseAuthService.instance.isFirebaseReady) {
                  await FirebaseAuthService.instance.sendPasswordResetEmail(targetEmail);
                }
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Password reset link sent to $targetEmail.'),
                    backgroundColor: AppColors.successGreen,
                  ),
                );
              } on AuthServiceException catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(e.message), backgroundColor: AppColors.alertRed),
                );
              }
            },
            child: const Text('Send Reset Link'),
          ),
        ],
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final backendLabel = FirebaseAuthService.instance.isFirebaseReady
        ? 'Secured by Firebase Auth & Cloud Firestore'
        : 'Local Database: ${LocalDatabaseService.instance.databaseEngine}';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 12,
              left: 16,
              child: GlassBackButton(onPressed: _backToRoleSelection),
            ),
            const Positioned(top: 12, right: 16, child: ThemeToggleButton()),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: TradeLinkLogo(size: 48)),
                      const SizedBox(height: 26),
                      Text(
                        'STEP 2 OF 2 • SIGN IN CREDENTIALS',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                          color: Glass.muted(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Welcome Back',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.7,
                          color: Glass.text(context),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: GestureDetector(
                          onTap: _backToRoleSelection,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: Glass.fill(context),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(color: Glass.stroke(context)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(_getRoleIcon(_activeRole), size: 15, color: Glass.accent(context)),
                                const SizedBox(width: 8),
                                Text(
                                  _getRoleTitle(_activeRole),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Glass.text(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      GlassCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                labelText: FirebaseAuthService.instance.isFirebaseReady
                                    ? 'Email'
                                    : 'Email or phone',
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
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Text(
                                  _errorMessage!,
                                  style: const TextStyle(fontSize: 13, color: AppColors.alertRed),
                                ),
                              ),
                            GlassButton(
                              label: 'Sign In as ${_getRoleTitle(_activeRole)}',
                              loading: _isLoading,
                              onPressed: _performLogin,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      GlassButton(
                        label: 'Use biometrics',
                        icon: Icons.fingerprint_rounded,
                        secondary: true,
                        onPressed: _isLoading ? null : _performBiometricLogin,
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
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
                        style: TextStyle(fontSize: 11.5, color: Glass.muted(context).withValues(alpha: 0.8)),
                      ),
                    ],
                  ),
                ),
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
