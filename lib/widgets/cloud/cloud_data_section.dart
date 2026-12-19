import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../screens/access/02_login_screen.dart';
import '../../screens/insights/privacy_policy_screen.dart';
import '../../services/backend_coordinator.dart';
import '../../services/supabase/supabase_backend.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../glass/glass.dart';

/// Settings section: backend status, sample data, audit trail, privacy and
/// in-app account deletion (required by Google Play for apps with accounts).
class CloudDataSection extends StatefulWidget {
  const CloudDataSection({super.key});

  @override
  State<CloudDataSection> createState() => _CloudDataSectionState();
}

class _CloudDataSectionState extends State<CloudDataSection> {
  bool _busy = false;

  Future<void> _run(String done, Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showGlassToast(context, done);
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        showGlassToast(
          context,
          e.code == 'requires-recent-login'
              ? 'For security, sign out and sign in again, then retry.'
              : e.message ?? e.code,
          error: true,
        );
      }
    } catch (e) {
      if (mounted) showGlassToast(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _deleteAccount() async {
    final ok = await _confirm(
      'Delete account permanently?',
      'This deletes your TradeLink account, every trade record in the cloud, uploaded '
          'documents and your audit history. This cannot be undone.',
      'Delete account',
    );
    if (!ok || !mounted) return;
    final state = TradeStateInherited.of(context);
    await _run('Your account and data were deleted', () async {
      await BackendCoordinator.instance.deleteAccount();
      state.logout();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    });
  }

  void _showAuditTrail() {
    showGlassSheet<void>(
      context,
      title: 'Audit trail',
      builder: (_) => FutureBuilder<List<Map<String, dynamic>>>(
        future: SupabaseBackend.instance.recentEvents(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.hasError) {
            return EmptyState(icon: Icons.cloud_off_rounded, message: 'Audit trail unavailable: ${snap.error}');
          }
          final events = snap.data ?? const [];
          if (events.isEmpty) {
            return const EmptyState(icon: Icons.history_rounded, message: 'No activity recorded yet');
          }
          return ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final e in events)
                  GlassTile(
                    icon: switch (e['action']) {
                      'create' => Icons.add_circle_outline_rounded,
                      'delete' => Icons.remove_circle_outline_rounded,
                      _ => Icons.edit_outlined,
                    },
                    title: '${e['action']} · ${e['collection']}',
                    subtitle: '${e['record_id'] ?? ''} · ${'${e['created_at']}'.replaceFirst('T', ' ').split('.').first}',
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final backend = BackendCoordinator.instance;
    final cloud = state.isCloudWorkspace;

    Widget status(String label, bool ok, String detail) => ListTile(
          leading: Icon(
            ok ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
            color: ok ? AppColors.successGreen : Glass.muted(context),
          ),
          title: Text(label),
          subtitle: Text(detail, style: TextStyle(fontSize: 12, color: Glass.muted(context))),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Cloud & data'),
        GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              status(
                'Firebase',
                cloud,
                cloud
                    ? 'Live sync on · Auth + Firestore'
                    : backend.firebaseReady
                        ? 'Signed in offline · local demo data'
                        : 'Unavailable on this device',
              ),
              status(
                'Supabase',
                backend.supabaseReady,
                backend.supabaseReady
                    ? 'Storage, audit trail & reference data'
                    : backend.supabaseConfigured
                        ? 'Configured but unreachable'
                        : 'Not configured for this build',
              ),
              if (cloud && !state.hasWorkspaceData)
                ListTile(
                  leading: const Icon(Icons.cloud_download_outlined),
                  title: const Text('Load sample workspace'),
                  enabled: !_busy,
                  onTap: () => _run('Sample workspace loaded', backend.loadSampleWorkspace),
                ),
              if (cloud && state.hasWorkspaceData)
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text('Clear workspace data'),
                  enabled: !_busy,
                  onTap: () async {
                    final ok = await _confirm(
                      'Clear workspace?',
                      'Deletes every order, RFQ, invoice and other trade record in your cloud workspace. '
                          'Clients, suppliers and tasks are kept.',
                      'Clear',
                    );
                    if (ok) await _run('Workspace cleared', backend.clearWorkspace);
                  },
                ),
              if (cloud && backend.supabaseReady)
                ListTile(
                  leading: const Icon(Icons.history_rounded),
                  title: const Text('Audit trail'),
                  onTap: _showAuditTrail,
                ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy policy'),
                onTap: () => PrivacyPolicyScreen.open(context),
              ),
              if (cloud)
                ListTile(
                  leading: const Icon(Icons.delete_forever_outlined, color: AppColors.alertRed),
                  title: const Text('Delete account', style: TextStyle(color: AppColors.alertRed)),
                  enabled: !_busy,
                  onTap: _deleteAccount,
                ),
            ],
          ),
        ),
        if (AppConfig.environment != 'production')
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              'Build: ${AppConfig.environment}',
              style: TextStyle(fontSize: 11, color: Glass.muted(context)),
            ),
          ),
        const SizedBox(height: 10),
      ],
    );
  }
}
