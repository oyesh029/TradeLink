import 'package:flutter/material.dart';
import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../utils/client_validators.dart';
import '../../viewmodels/registration_view_model.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/layout/responsive_layout.dart';
import '../../widgets/theme_toggle_button.dart';
import '../insights/privacy_policy_screen.dart';
import '../shell/main_shell.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _vm = RegistrationViewModel();
  final _nameController = TextEditingController();
  final _companyController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  UserRole _role = UserRole.agent;
  bool _agreeTerms = true;
  bool _enableFaceId = false;
  bool _obscurePassword = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_onPasswordChanged);
  }

  void _onPasswordChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _vm.dispose();
    _passwordController.removeListener(_onPasswordChanged);
    _nameController.dispose();
    _companyController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);

    final rawPassword = _passwordController.text.trim();
    final registeredPhone = _phoneController.text.trim();
    final registeredEmail = _emailController.text.trim();
    final fullName = _nameController.text.trim();
    final companyName = _companyController.text.trim();

    try {
      final result = await _vm.register(
        fullName: fullName,
        companyName: companyName,
        phone: registeredPhone,
        email: registeredEmail,
        password: rawPassword,
        role: _role,
        enableBiometrics: _enableFaceId,
      );

      if (!mounted) return;
      if (!result.success || result.profile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.errorMessage ?? 'Registration failed.'),
            backgroundColor: AppColors.alertRed,
          ),
        );
        return;
      }

      final state = TradeStateInherited.of(context);
      state.setCurrentUser(result.profile!);

      if (Navigator.canPop(context)) {
        Navigator.pop(context, {
          'registered': true,
          'phone': registeredPhone,
          'email': registeredEmail,
          'password': rawPassword,
          'role': _role,
        });
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const MainShell()),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  (double score, String label, Color color) _passwordStrength(String value) {
    if (value.isEmpty) return (0, 'Enter a strong password', Glass.muted(context));
    var score = 0;
    if (value.length >= 8) score++;
    if (value.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(value) && RegExp(r'[a-z]').hasMatch(value)) score++;
    if (RegExp(r'\d').hasMatch(value)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(value)) score++;
    return switch (score) {
      <= 1 => (0.25, 'Weak · add length & mix', AppColors.alertRed),
      2 => (0.50, 'Fair · add digits or symbols', AppColors.gold),
      3 || 4 => (0.78, 'Strong password', AppColors.oceanBlue),
      _ => (1.0, 'Fortress-grade', AppColors.successGreen),
    };
  }

  static const Map<UserRole, (String, IconData, Color, List<String>)> _rolePerks = {
    UserRole.agent: (
      'Commission Agent',
      Icons.handshake_outlined,
      AppColors.tradeTeal,
      [
        'Manage buyer & factory pipelines in one place',
        'Automate commission ledgers, quotes & L/Cs',
        'Ask TradeLink AI about HS codes & Incoterms',
      ],
    ),
    UserRole.importer: (
      'Importer (Buyer)',
      Icons.south_west_rounded,
      AppColors.oceanBlue,
      [
        'Compare factory quotes & track live RFQs',
        'Estimate landed customs duties before shipping',
        'Follow containers port-to-port in real time',
      ],
    ),
    UserRole.exporter: (
      'Exporter (Supplier)',
      Icons.north_east_rounded,
      AppColors.gold,
      [
        'Respond faster to verified international buyers',
        'Upload B/Ls, packing lists & certificates securely',
        'Track invoices, settlements & escrow balances',
      ],
    ),
    UserRole.admin: (
      'Administrator',
      Icons.admin_panel_settings_outlined,
      Color(0xFF6366F1),
      [
        'Oversee multi-tenant users and RBAC permissions',
        'Monitor p95 latency, audit trails & compliance',
        'Configure trade reference data and backups',
      ],
    ),
  };

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 920;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final (strength, strengthLabel, strengthColor) = _passwordStrength(_passwordController.text);

    final formWidget = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PillTabs(
            options: _roleLabels.values.toList(),
            selected: _roleLabels[_role]!,
            onChanged: (label) => setState(() {
              _role = _roleLabels.entries.firstWhere((e) => e.value == label).key;
            }),
          ),
          const SizedBox(height: 16),
          GlassCard(
            radius: 26,
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _field(_nameController, 'Full name', Icons.person_outline_rounded,
                    ClientValidators.validateContactPerson),
                _field(_companyController, 'Company', Icons.business_outlined,
                    ClientValidators.validateCompanyName),
                _field(_phoneController, 'Mobile (+ country code)', Icons.phone_outlined,
                    ClientValidators.validatePhone,
                    keyboardType: TextInputType.phone),
                _field(_emailController, 'Email', Icons.alternate_email_rounded,
                    ClientValidators.validateEmail,
                    keyboardType: TextInputType.emailAddress),
                _field(
                  _passwordController,
                  'Password',
                  Icons.lock_outline_rounded,
                  ClientValidators.validatePassword,
                  obscure: _obscurePassword,
                  last: true,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0; i < 4; i++) ...[
                      Expanded(
                        child: AnimatedContainer(
                          duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 220),
                          height: 4,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            color: strength >= (i + 1) * 0.25
                                ? strengthColor
                                : Glass.muted(context).withValues(alpha: 0.2),
                          ),
                        ),
                      ),
                      if (i < 3) const SizedBox(width: 5),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  strengthLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _passwordController.text.isEmpty ? Glass.muted(context) : strengthColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassCard(
            blur: false,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _enableFaceId,
                  title: const Text('Biometric sign-in', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    'Unlock faster with Face ID or fingerprint',
                    style: TextStyle(fontSize: 12, color: Glass.muted(context)),
                  ),
                  onChanged: (val) => setState(() => _enableFaceId = val),
                ),
                Divider(height: 1, color: Glass.muted(context).withValues(alpha: 0.16)),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _agreeTerms,
                  title: Text(
                    'I have read and agree to the Privacy Policy',
                    style: TextStyle(fontSize: 13.5, color: Glass.muted(context)),
                  ),
                  onChanged: (val) => setState(() => _agreeTerms = val ?? false),
                ),
                const PrivacyPolicyLink(label: 'Read the privacy policy'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          GlassButton(
            label: 'Create account',
            icon: Icons.arrow_forward_rounded,
            loading: _isSubmitting,
            onPressed: _agreeTerms ? _handleRegister : null,
          ),
        ],
      ),
    );

    final (roleTitle, roleIcon, roleColor, perks) = _rolePerks[_role]!;

    return GlassScaffold(
      title: 'Create account',
      subtitle: 'Join the TradeLink network',
      actions: const [ThemeToggleButton()],
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(isWide ? 40 : 20, 10, isWide ? 40 : 20, 32),
        child: AdaptiveContentFrame(
          maxWidth: isWide ? 1060 : 480,
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 9,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12, right: 32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: roleColor.withValues(alpha: Glass.dark(context) ? 0.18 : 0.10),
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(color: roleColor.withValues(alpha: 0.35)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(roleIcon, size: 15, color: roleColor),
                                  const SizedBox(width: 8),
                                  Text(
                                    roleTitle,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: roleColor),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            ShaderMask(
                              blendMode: BlendMode.srcIn,
                              shaderCallback: (bounds) => LinearGradient(
                                colors: Glass.dark(context)
                                    ? const [Colors.white, Color(0xFF99F6E4)]
                                    : const [AppColors.deepNavy, AppColors.tradeTeal],
                              ).createShader(bounds),
                              child: const Text(
                                'Launch your cross-border workspace in under a minute.',
                                style: TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  height: 1.1,
                                  letterSpacing: -1.0,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Every account ships with encrypted local storage, cloud sync readiness, and your tailored module deck.',
                              style: TextStyle(fontSize: 14.5, height: 1.5, color: Glass.muted(context)),
                            ),
                            const SizedBox(height: 24),
                            GlassCard(
                              radius: 22,
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'INCLUDED FOR ${roleTitle.toUpperCase()}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.1,
                                      color: roleColor,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  for (final perk in perks)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Icon(Icons.check_circle_rounded, size: 18, color: roleColor),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              perk,
                                              style: TextStyle(fontSize: 13.5, color: Glass.text(context)),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(flex: 10, child: formWidget),
                  ],
                )
              : formWidget,
        ),
      ),
    );
  }

  static const Map<UserRole, String> _roleLabels = {
    UserRole.agent: 'Agent',
    UserRole.importer: 'Importer',
    UserRole.exporter: 'Exporter',
    UserRole.admin: 'Admin',
  };

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon,
    String? Function(String?) validator, {
    TextInputType? keyboardType,
    bool obscure = false,
    bool last = false,
    Widget? suffixIcon,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscure,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20),
          suffixIcon: suffixIcon,
        ),
      ),
    );
  }
}
