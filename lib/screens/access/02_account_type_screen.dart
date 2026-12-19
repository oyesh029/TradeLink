import 'package:flutter/material.dart';

import '../../database/local_database_service.dart';
import '../../models/trade_models.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/theme_toggle_button.dart';
import '../../widgets/tradelink_brand_logo.dart';
import '../insights/privacy_policy_screen.dart';
import '02_login_screen.dart';
import '03_registration_screen.dart';

/// Step 1 of 2: pick one of three roles, then continue.
class AccountTypeScreen extends StatefulWidget {
  final UserRole initialRole;

  const AccountTypeScreen({super.key, this.initialRole = UserRole.agent});

  @override
  State<AccountTypeScreen> createState() => _AccountTypeScreenState();
}

class _AccountTypeScreenState extends State<AccountTypeScreen> {
  late UserRole _selectedRole = widget.initialRole;

  static const _roles = [
    (UserRole.agent, 'Commission Agent', 'Broker deals between buyers and suppliers', Icons.handshake_outlined),
    (UserRole.importer, 'Importer (Buyer)', 'Source products and track orders', Icons.south_west_rounded),
    (UserRole.exporter, 'Exporter (Supplier)', 'List products and win buyers', Icons.north_east_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedRole();
  }

  Future<void> _loadSavedRole() async {
    final savedRole = await LocalDatabaseService.instance.getLastSelectedRole();
    if (savedRole != null && mounted) setState(() => _selectedRole = savedRole);
  }

  void _proceedToLogin() {
    LocalDatabaseService.instance.saveLastSelectedRole(_selectedRole);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LoginScreen(selectedRole: _selectedRole)),
    );
  }

  String _shortTitle(UserRole role) => switch (role) {
        UserRole.importer => 'Importer',
        UserRole.exporter => 'Exporter',
        UserRole.admin => 'Admin',
        UserRole.agent => 'Commission Agent',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            const Positioned(top: 12, right: 16, child: ThemeToggleButton()),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: TradeLinkLogo(size: 52)),
                      const SizedBox(height: 28),
                      Text(
                        'STEP 1 OF 2 • SELECT ACCOUNT TYPE',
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
                        'Select Account Type',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.6,
                          color: Glass.text(context),
                        ),
                      ),
                      const SizedBox(height: 28),
                      for (final (role, title, caption, icon) in _roles)
                        _RoleOption(
                          title: title,
                          caption: caption,
                          icon: icon,
                          selected: role == _selectedRole,
                          onTap: () => setState(() => _selectedRole = role),
                        ),
                      const SizedBox(height: 18),
                      GlassButton(
                        label: 'Continue as ${_shortTitle(_selectedRole)}',
                        onPressed: _proceedToLogin,
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const RegistrationScreen()),
                          ),
                          child: const Text('Create an account'),
                        ),
                      ),
                      const PrivacyPolicyLink(),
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
}

class _RoleOption extends StatelessWidget {
  final String title;
  final String caption;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleOption({
    required this.title,
    required this.caption,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = Glass.dark(context) ? AppColors.tradeTeal : AppColors.deepNavy;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Glass.radius + 2),
          border: Border.all(
            color: selected ? accent.withValues(alpha: 0.7) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: GlassCard(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          tint: selected ? accent : null,
          child: Row(
            children: [
              Icon(icon, size: 22, color: selected ? accent : Glass.muted(context)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: Glass.text(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(caption, style: TextStyle(fontSize: 12.5, color: Glass.muted(context))),
                  ],
                ),
              ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: selected ? 1 : 0,
                child: Icon(Icons.check_circle_rounded, color: accent, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
