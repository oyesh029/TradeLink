import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api/tradelink_api_client.dart';
import '../../services/backend_coordinator.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/smooth_motion.dart';

/// Live operations console for the pure-Dart TradeLink API gateway
/// (`bin/tradelink_server.dart`).
///
/// Displays `/healthz`, `/v1/metrics/json` (`p50`/`p95`/`p99`, cache hit ratio),
/// circuit breaker and job queue state, plus 1-tap actions to sync reference
/// data, push workspace records, sign in via Argon2id, inspect audit logs, and
/// trigger/verify server backups.
class BackendOpsScreen extends StatefulWidget {
  const BackendOpsScreen({super.key, this.clientOverride});

  final TradeLinkApiClient? clientOverride;

  @override
  State<BackendOpsScreen> createState() => _BackendOpsScreenState();
}

class _BackendOpsScreenState extends State<BackendOpsScreen> {
  late final TradeLinkApiClient _api = widget.clientOverride ?? TradeLinkApiClient.instance;

  bool _loading = false;
  BackendHealth? _health;
  Map<String, dynamic>? _metrics;
  List<Map<String, dynamic>> _auditLogs = const [];
  List<String> _backups = const [];
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _statusMessage = null;
    });
    final health = await _api.checkHealth();
    Map<String, dynamic>? metrics;
    var logs = const <Map<String, dynamic>>[];
    var backups = const <String>[];
    if (health.online) {
      try {
        metrics = await _api.fetchMetricsJson();
      } catch (_) {}
      if (_api.isAuthenticated) {
        try {
          logs = await _api.fetchAuditLogs();
        } catch (_) {}
        try {
          backups = await _api.listBackups();
        } catch (_) {}
      }
    }
    if (!mounted) return;
    setState(() {
      _health = health;
      _metrics = metrics;
      _auditLogs = logs;
      _backups = backups;
      _loading = false;
    });
  }

  Future<void> _syncRef() async {
    HapticFeedback.selectionClick();
    final res = await BackendCoordinator.instance.syncFromDartBackend();
    if (!mounted) return;
    setState(() => _statusMessage = res.message);
    showGlassToast(context, res.message, error: !res.ok);
    await _refresh();
  }

  Future<void> _pushWorkspace() async {
    if (!_api.isAuthenticated) {
      showGlassToast(context, 'Sign in to the backend first.', error: true);
      return;
    }
    HapticFeedback.mediumImpact();
    final state = TradeStateInherited.of(context);
    try {
      final result = await _api.pushWorkspaceSync(
        clients: [
          for (final c in state.clients)
            {
              'companyName': c.companyName,
              'country': c.country,
              'role': c.role,
              'email': c.email,
            },
        ],
        tasks: [
          for (final t in state.tasks)
            {
              'title': t.title,
              'priority': t.priority,
              'isDone': t.isDone,
            },
        ],
      );
      if (!mounted) return;
      final msg =
          'Synced +${result['createdClients']} clients, +${result['createdTasks']} tasks';
      setState(() => _statusMessage = msg);
      showGlassToast(context, msg);
      await _refresh();
    } catch (e) {
      if (mounted) showGlassToast(context, 'Sync failed: $e', error: true);
    }
  }

  Future<void> _runBackup() async {
    HapticFeedback.mediumImpact();
    try {
      final info = await _api.triggerBackup();
      if (!mounted) return;
      final msg = 'Backup saved: ${info['fileName']} (${info['bytes']} B)';
      setState(() => _statusMessage = msg);
      showGlassToast(context, msg);
      await _refresh();
    } catch (e) {
      if (mounted) showGlassToast(context, 'Backup requires admin auth: $e', error: true);
    }
  }

  void _showAuthSheet() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final companyCtrl = TextEditingController();
    var isRegister = true;
    var role = 'agent';
    var busy = false;

    showGlassSheet<void>(
      context,
      title: 'Backend Argon2id Auth',
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PillTabs(
              options: const ['Register', 'Sign In'],
              selected: isRegister ? 'Register' : 'Sign In',
              onChanged: (v) => setSheet(() => isRegister = v == 'Register'),
            ),
            const SizedBox(height: 12),
            if (isRegister) ...[
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: companyCtrl,
                decoration: const InputDecoration(labelText: 'Company'),
              ),
              const SizedBox(height: 10),
              PillTabs(
                options: const ['agent', 'importer', 'exporter', 'admin'],
                selected: role,
                onChanged: (v) => setSheet(() => role = v),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password (8+ chars)'),
            ),
            const SizedBox(height: 16),
            GlassButton(
              label: isRegister ? 'Register on Server' : 'Sign In to Server',
              loading: busy,
              onPressed: busy
                  ? null
                  : () async {
                      setSheet(() => busy = true);
                      try {
                        if (isRegister) {
                          await _api.register(
                            fullName: nameCtrl.text.trim(),
                            email: emailCtrl.text.trim(),
                            password: passCtrl.text,
                            companyName: companyCtrl.text.trim().isEmpty
                                ? 'TradeLink Mobile'
                                : companyCtrl.text.trim(),
                            role: role,
                          );
                        } else {
                          await _api.login(
                            email: emailCtrl.text.trim(),
                            password: passCtrl.text,
                          );
                        }
                        if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                        if (mounted) {
                          showGlassToast(context, 'Authenticated with Dart backend');
                          await _refresh();
                        }
                      } catch (e) {
                        setSheet(() => busy = false);
                        if (mounted) showGlassToast(context, '$e', error: true);
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final health = _health;
    final online = health?.online == true;
    final m = _metrics;
    final p50 = (m?['p50Ms'] as num?)?.toDouble() ?? 0;
    final p95 = (m?['p95Ms'] as num?)?.toDouble() ?? 0;
    final p99 = (m?['p99Ms'] as num?)?.toDouble() ?? 0;
    final slo = (m?['p95SloMs'] as num?)?.toDouble() ?? 500;
    final hitRate = (m?['cacheHitRatePct'] as num?)?.toDouble() ?? 0;
    final requests = (m?['requestsTotal'] as num?)?.toInt() ?? 0;
    final errors = (m?['errorsTotal'] as num?)?.toInt() ?? 0;

    return GlassScaffold(
      title: 'Server Console',
      subtitle: _api.baseUrl.isEmpty ? 'Not configured' : _api.baseUrl,
      actions: [
        GlassIconButton(
          icon: Icons.refresh_rounded,
          tooltip: 'Refresh telemetry',
          onPressed: _refresh,
        ),
      ],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          SmoothReveal(
            child: GlassCard(
              tint: online ? AppColors.successGreen : AppColors.gold,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusPill(
                        online && health != null ? 'ONLINE · ${health.latencyMs} ms' : 'OFFLINE',
                        color: online ? AppColors.successGreen : AppColors.gold,
                      ),
                      if (online && health != null)
                        StatusPill('Breaker: ${health.circuitState}', color: AppColors.tradeTeal),
                      if (online && health != null)
                        StatusPill('Queue: ${health.queuePending}', color: AppColors.oceanBlue),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    online && health != null
                        ? 'Pure-Dart Gateway v${health.version.isEmpty ? '2.0.0' : health.version}'
                        : 'Running on local offline engine',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Glass.text(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    online && health != null
                        ? 'Instance ${health.instanceId} · runtime ${health.runtime}'
                        : 'Start server with `dart run bin/tradelink_server.dart` then tap refresh.',
                    style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                  ),
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _statusMessage!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.tradeTeal,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (online && m != null) ...[
            StatRow([
              StatTile(label: 'Requests', value: '$requests', color: AppColors.oceanBlue),
              StatTile(label: 'Cache Hit', value: '${hitRate.toStringAsFixed(0)}%', color: AppColors.successGreen),
            ]),
            const SizedBox(height: 10),
            GlassCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Latency Quantiles (SLO ${slo.toInt()} ms)',
                          style: TextStyle(fontWeight: FontWeight.w700, color: Glass.text(context)),
                        ),
                      ),
                      StatusPill(
                        errors == 0 ? '0 errors' : '$errors 5xx',
                        color: errors == 0 ? AppColors.successGreen : AppColors.alertRed,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _LatencyRow('p50', p50, slo, AppColors.successGreen),
                  const SizedBox(height: 8),
                  _LatencyRow('p95', p95, slo, p95 <= slo ? AppColors.tradeTeal : AppColors.alertRed),
                  const SizedBox(height: 8),
                  _LatencyRow('p99', p99, slo, AppColors.oceanBlue),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          const SectionHeader('Actions'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    _api.isAuthenticated ? Icons.verified_user_rounded : Icons.login_rounded,
                    color: _api.isAuthenticated ? AppColors.successGreen : Glass.accent(context),
                  ),
                  title: Text(
                    _api.isAuthenticated
                        ? 'Signed in as ${_api.currentBackendUser?['email'] ?? 'user'}'
                        : 'Sign in / Register (Argon2id)',
                  ),
                  subtitle: Text(
                    _api.isAuthenticated
                        ? 'Role: ${_api.currentBackendUser?['role'] ?? 'agent'}'
                        : 'Authenticate with the Dart backend server',
                  ),
                  trailing: _api.isAuthenticated
                      ? TextButton(
                          onPressed: () async {
                            await _api.logout();
                            if (mounted) await _refresh();
                          },
                          child: const Text('Logout'),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: _api.isAuthenticated ? null : _showAuthSheet,
                ),
                ListTile(
                  leading: const Icon(Icons.sync_rounded),
                  title: const Text('Sync FX & HS Codes'),
                  subtitle: const Text('Pull Redis-cached market data into app'),
                  onTap: online ? _syncRef : null,
                ),
                ListTile(
                  leading: const Icon(Icons.cloud_upload_outlined),
                  title: const Text('Push Local Clients & Tasks'),
                  subtitle: const Text('Deduplicated sync into server tenant store'),
                  onTap: online ? _pushWorkspace : null,
                ),
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('Create Server Snapshot'),
                  subtitle: const Text('Admin-only timestamped JSON backup'),
                  onTap: online ? _runBackup : null,
                ),
              ],
            ),
          ),
          if (_backups.isNotEmpty) ...[
            const SizedBox(height: 10),
            const SectionHeader('Backups'),
            for (final name in _backups.take(5))
              GlassTile(
                icon: Icons.archive_outlined,
                title: name,
                subtitle: 'Tap to verify snapshot JSON integrity',
                onTap: () async {
                  final messengerCtx = this.context;
                  try {
                    final v = await _api.verifyBackup(name);
                    if (!mounted || !messengerCtx.mounted) return;
                    showGlassToast(
                      messengerCtx,
                      v['valid'] == true
                          ? 'Valid snapshot · ${v['usersCount']} users'
                          : 'Invalid snapshot: ${v['error']}',
                      error: v['valid'] != true,
                    );
                  } catch (e) {
                    if (mounted && messengerCtx.mounted) showGlassToast(messengerCtx, '$e', error: true);
                  }
                },
              ),
          ],
          if (_auditLogs.isNotEmpty) ...[
            const SizedBox(height: 10),
            const SectionHeader('Recent Audit Trail'),
            for (final log in _auditLogs.take(8))
              GlassTile(
                icon: Icons.history_rounded,
                title: '${log['action']}',
                subtitle: '${log['resource']} · ${log['resourceId']}',
              ),
          ],
        ],
      ),
    );
  }
}

class _LatencyRow extends StatelessWidget {
  const _LatencyRow(this.label, this.ms, this.slo, this.color);

  final String label;
  final double ms;
  final double slo;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = (ms / (slo <= 0 ? 500 : slo)).clamp(0.0, 1.0);
    return Row(
      children: [
        SizedBox(
          width: 34,
          child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Glass.muted(context))),
        ),
        Expanded(child: GlassProgress(value: ratio, color: color)),
        const SizedBox(width: 10),
        SizedBox(
          width: 62,
          child: Text(
            '${ms.toStringAsFixed(1)} ms',
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Glass.text(context)),
          ),
        ),
      ],
    );
  }
}
