import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../services/trade_repositories.dart';
import '../../config/app_config.dart';
import '../../viewmodels/settings_view_model.dart';
import '../../widgets/cloud/backend_server_card.dart';
import '../../widgets/cloud/cloud_data_section.dart';
import '../../widgets/glass/glass.dart';
import '../../services/api/tradelink_api_client.dart';
import '../access/02_login_screen.dart';
import '../logistics/logistics_story_screen.dart';
import '../logistics/visual_showcase_studio_screen.dart';
import 'ai_assistant_screen.dart';
import 'storage_inspector_screen.dart';

class SettingsProfileScreen extends StatefulWidget {
  const SettingsProfileScreen({super.key});

  @override
  State<SettingsProfileScreen> createState() => _SettingsProfileScreenState();
}

class _SettingsProfileScreenState extends State<SettingsProfileScreen> {
  final SettingsViewModel _vm = SettingsViewModel();

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final state = TradeStateInherited.of(context);
      final bioEnabled = await _vm.getBiometricPreference(state.currentUser.email);
      if (mounted && state.currentUser.faceIdLogin != bioEnabled) {
        setState(() {
          state.currentUser.faceIdLogin = bioEnabled;
        });
      }
    });
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('TradeLink Support Desk'),
        content: Text(
          AppConfig.supportEmail.isEmpty
              ? 'Questions or problems? Contact the TradeLink team through your workspace administrator.'
              : 'Questions or problems? Email ${AppConfig.supportEmail} and we will reply within one business day.',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out of TradeLink?'),
        content: const Text(
          'You will be signed out on this device. Your cloud data stays safe in your account.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _vm.signOut();
              TradeLinkApiClient.instance.clearSession();
              TradeRepositories.reset();
              if (!mounted) return;
              final state = TradeStateInherited.of(context);
              state.logout();
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertRed),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  // --- Profile Edit Dialog ---
  void _showEditProfileDialog(BuildContext context, UserProfile user, TradeState state) {
    final nameCtrl = TextEditingController(text: user.fullName);
    final companyCtrl = TextEditingController(text: user.companyName);
    final emailCtrl = TextEditingController(text: user.email);
    final phoneCtrl = TextEditingController(text: user.phone);
    final isDark = state.isDarkMode;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.sheetDark : AppColors.sheetLight,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.tealTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.badge_rounded, color: AppColors.tradeTeal, size: 20),
            ),
            const SizedBox(width: 10),
            Flexible(child: Text(
              'Edit Profile Info',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : AppColors.deepNavy,
              ),
            )),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                style: TextStyle(color: isDark ? Colors.white : AppColors.deepNavy),
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: companyCtrl,
                style: TextStyle(color: isDark ? Colors.white : AppColors.deepNavy),
                decoration: const InputDecoration(
                  labelText: 'Company / Business Entity',
                  prefixIcon: Icon(Icons.business_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailCtrl,
                style: TextStyle(color: isDark ? Colors.white : AppColors.deepNavy),
                decoration: const InputDecoration(
                  labelText: 'Email Address',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                style: TextStyle(color: isDark ? Colors.white : AppColors.deepNavy),
                decoration: const InputDecoration(
                  labelText: 'Phone / WhatsApp',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty || companyCtrl.text.trim().isEmpty) {
                return;
              }
              state.updateUserProfile(
                fullName: nameCtrl.text.trim(),
                companyName: companyCtrl.text.trim(),
                email: emailCtrl.text.trim(),
                phone: phoneCtrl.text.trim(),
              );
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Profile for ${nameCtrl.text.trim()} updated successfully!'),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.tradeTeal),
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  // --- Database Credentials Edit Dialog ---
  void _showEditCredentialsDialog(BuildContext context, UserProfile user, TradeState state) {
    final phoneCtrl = TextEditingController(text: user.phone);
    final emailCtrl = TextEditingController(text: user.email);
    final passwordCtrl = TextEditingController();
    bool obscurePassword = true;
    String? validationError;
    final isDark = state.isDarkMode;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: isDark ? AppColors.sheetDark : AppColors.sheetLight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.tealTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.security_rounded, color: AppColors.tradeTeal, size: 20),
              ),
              const SizedBox(width: 10),
              Flexible(child: Text(
                'Update Login Credentials',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : AppColors.deepNavy,
                ),
              )),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Changes are immediately saved to the local SQLite database and will be verified on your next sign-in.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: phoneCtrl,
                  style: TextStyle(color: isDark ? Colors.white : AppColors.deepNavy),
                  decoration: const InputDecoration(
                    labelText: 'Username / Phone Number',
                    hintText: 'e.g. 03000000000',
                    prefixIcon: Icon(Icons.phone_android_rounded),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  style: TextStyle(color: isDark ? Colors.white : AppColors.deepNavy),
                  decoration: const InputDecoration(
                    labelText: 'Registered Business Email',
                    hintText: 'e.g. user@tradelink.pk',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passwordCtrl,
                  obscureText: obscurePassword,
                  style: TextStyle(color: isDark ? Colors.white : AppColors.deepNavy),
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscurePassword ? Icons.visibility_off : Icons.visibility,
                        size: 20,
                      ),
                      onPressed: () => setDlgState(() => obscurePassword = !obscurePassword),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (validationError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    validationError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.alertRed,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final newPhone = phoneCtrl.text.trim();
                final newEmail = emailCtrl.text.trim();
                final newPassword = passwordCtrl.text.trim();

                final err = await _vm.validateAndSyncPasswordUpdate(
                  newPhone: newPhone,
                  newEmail: newEmail,
                  newPassword: newPassword,
                );
                if (err != null) {
                  setDlgState(() => validationError = err);
                  return;
                }

                final success = await state.updateCredentials(
                  newPhone: newPhone,
                  newEmail: newEmail,
                  newPassword: newPassword,
                );

                if (!context.mounted) return;
                Navigator.pop(ctx);

                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Row(
                        children: [
                          Icon(Icons.check_circle, color: Colors.white, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text('Login credentials successfully updated and saved in local database!'),
                          ),
                        ],
                      ),
                      backgroundColor: AppColors.successGreen,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Failed to update credentials in database.'),
                      backgroundColor: AppColors.alertRed,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.tradeTeal),
              child: const Text('Save & Update Database'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleBiometrics(UserProfile user, bool enable) async {
    if (enable) {
      final result = await _vm.enrollBiometrics(user.email);
      setState(() => user.faceIdLogin = result.success);
      if (!mounted) return;
      showGlassToast(
        context,
        result.success ? 'Biometric sign-in enabled' : (result.errorMessage ?? 'Biometric verification cancelled.'),
        error: !result.success,
      );
    } else {
      await _vm.disableBiometrics(user.email);
      setState(() => user.faceIdLogin = false);
      if (mounted) showGlassToast(context, 'Biometric sign-in disabled');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final user = state.currentUser;
    final initials = user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    final role = switch (user.role) {
      UserRole.agent => 'Commission Agent',
      UserRole.importer => 'Importer',
      UserRole.exporter => 'Exporter',
      UserRole.admin => 'Administrator',
    };

    Widget chevron() => Icon(Icons.chevron_right_rounded, color: Glass.muted(context));

    return GlassScaffold(
      title: 'Settings & Profile',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          GlassCard(
            padding: const EdgeInsets.all(20),
            onTap: () => _showEditProfileDialog(context, user, state),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [AppColors.tradeTeal, AppColors.oceanBlue],
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 27,
                    backgroundColor: Glass.dark(context) ? const Color(0xFF0A1D3D) : Colors.white,
                    child: Text(
                      initials.isEmpty ? '?' : initials,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Glass.accent(context)),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Glass.text(context)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: Glass.muted(context)),
                      ),
                      const SizedBox(height: 8),
                      StatusPill('$role · ${user.companyName}'),
                    ],
                  ),
                ),
                Icon(Icons.edit_outlined, size: 19, color: Glass.muted(context)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const SectionHeader('Security'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.key_outlined),
                  title: const Text('Database Login & Credentials'),
                  trailing: chevron(),
                  onTap: () => _showEditCredentialsDialog(context, user, state),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint_rounded),
                  title: const Text('Biometric sign-in'),
                  value: user.faceIdLogin,
                  onChanged: (v) => _toggleBiometrics(user, v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const SectionHeader('Preferences'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Dark mode'),
                  value: user.darkMode,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => user.darkMode = v);
                    state.setDarkMode(v);
                  },
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_none_rounded),
                  title: const Text('Push notifications'),
                  value: user.pushNotifications,
                  onChanged: (v) => setState(() => user.pushNotifications = v),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.mail_outline_rounded),
                  title: const Text('Weekly email digest'),
                  value: user.emailReports,
                  onChanged: (v) => setState(() => user.emailReports = v),
                ),
                ListTile(
                  leading: const Icon(Icons.payments_outlined),
                  title: const Text('Currency'),
                  trailing: DropdownButton<String>(
                    value: user.defaultCurrency,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 'USD', child: Text('USD')),
                      DropdownMenuItem(value: 'PKR', child: Text('PKR')),
                      DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                      DropdownMenuItem(value: 'AED', child: Text('AED')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => user.defaultCurrency = v);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const BackendServerCard(),
          const SizedBox(height: 10),
          const CloudDataSection(),
          const SectionHeader('Explore'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.auto_awesome_rounded, color: AppColors.tradeTeal),
                  title: const Text('TradeLink AI Copilot'),
                  subtitle: const Text('Laws, HS codes, Incoterms & live deals'),
                  trailing: chevron(),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiAssistantScreen())),
                ),
                ListTile(
                  leading: const Icon(Icons.movie_filter_outlined, color: AppColors.oceanBlue),
                  title: const Text('4-Act Trade Journey'),
                  subtitle: const Text('Animated crane, truck, plane & vessel'),
                  trailing: chevron(),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LogisticsStoryScreen())),
                ),
                ListTile(
                  leading: const Icon(Icons.blur_on_rounded, color: AppColors.gold),
                  title: const Text('Render Studio'),
                  subtitle: const Text('PBR, HDRI, fog, particles & grading'),
                  trailing: chevron(),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VisualShowcaseStudioScreen())),
                ),
                ListTile(
                  leading: const Icon(Icons.storage_rounded, color: AppColors.successGreen),
                  title: const Text('Storage & Database Inspector'),
                  subtitle: const Text('Live SQLite, Dart server, Firestore & Supabase map'),
                  trailing: chevron(),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StorageInspectorScreen())),
                ),
              ],
            ),
          ),
          const SectionHeader('Support'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.help_outline_rounded),
                  title: const Text('Help & support'),
                  trailing: chevron(),
                  onTap: _showHelpDialog,
                ),
                ListTile(
                  leading: const Icon(Icons.logout_rounded, color: AppColors.alertRed),
                  title: const Text('Sign out', style: TextStyle(color: AppColors.alertRed)),
                  onTap: _confirmLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
