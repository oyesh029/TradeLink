import 'package:flutter/material.dart';
import '../../database/local_database_service.dart';
import '../../models/trade_models.dart';
import '../../services/firebase_auth_service.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../utils/client_validators.dart';
import '../../widgets/glass/glass.dart';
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
  final _nameController = TextEditingController();
  final _companyController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  UserRole _role = UserRole.agent;
  bool _agreeTerms = true;
  bool _enableFaceId = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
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
      String uid = 'usr-${DateTime.now().millisecondsSinceEpoch}';

      if (FirebaseAuthService.instance.isFirebaseReady) {
        final fbUser = await FirebaseAuthService.instance
            .registerWithEmailAndPassword(
          email: registeredEmail,
          password: rawPassword,
          fullName: fullName,
          phone: registeredPhone,
          companyName: companyName,
          role: _role,
        );
        uid = fbUser.uid;
      }

      final newUser = UserProfile(
        userId: uid,
        fullName: fullName,
        email: registeredEmail,
        companyName: companyName,
        phone: registeredPhone,
        role: _role,
        accountTier:
            _role == UserRole.admin ? 'Superadmin' : 'Verified Firebase Account',
        faceIdLogin: _enableFaceId,
      );

      await LocalDatabaseService.instance.registerUser(newUser, rawPassword);
      await LocalDatabaseService.instance.saveLastSelectedRole(_role);

      if (!mounted) return;
      final state = TradeStateInherited.of(context);
      state.setCurrentUser(newUser);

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
    } on AuthServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.alertRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      title: 'Create account',
      subtitle: 'Join the TradeLink network',
      actions: const [ThemeToggleButton()],
      body: SingleChildScrollView(
        padding: Glass.pagePadding,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Form(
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
                  const SizedBox(height: 18),
                  GlassCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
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
                        _field(_passwordController, 'Password', Icons.lock_outline_rounded,
                            ClientValidators.validatePassword,
                            obscure: true, last: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  GlassCard(
                    blur: false,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _enableFaceId,
                          title: const Text('Biometric sign-in', style: TextStyle(fontSize: 14.5)),
                          onChanged: (val) => setState(() => _enableFaceId = val),
                        ),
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
                  const SizedBox(height: 22),
                  GlassButton(
                    label: 'Create account',
                    loading: _isSubmitting,
                    onPressed: _agreeTerms ? _handleRegister : null,
                  ),
                ],
              ),
            ),
          ),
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
        ),
      ),
    );
  }
}
