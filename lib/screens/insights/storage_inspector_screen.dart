import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/trade_models.dart';
import '../../services/api/tradelink_api_client.dart';
import '../../services/backend_coordinator.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../viewmodels/storage_inspector_view_model.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/smooth_motion.dart';

/// Live 4-layer storage & database inspector for demos, QA, and viva defense.
///
/// Shows exactly where TradeLink stores data:
/// 1. Local SQLite (`tradelink_local.db`) — offline-first tables & row previews
/// 2. Pure-Dart Backend (`data/tradelink_server_db.json` + `data/backups/`)
/// 3. Firebase Firestore (`users/{uid}/...`)
/// 4. Supabase Postgres (`public.*`) + private Storage bucket (`trade-documents`)
class StorageInspectorScreen extends StatefulWidget {
  const StorageInspectorScreen({super.key});

  @override
  State<StorageInspectorScreen> createState() => _StorageInspectorScreenState();
}

class _StorageInspectorScreenState extends State<StorageInspectorScreen> {
  final StorageInspectorViewModel _vm = StorageInspectorViewModel();
  String _tab = 'Layers';
  bool _loading = true;
  List<Map<String, dynamic>> _users = const [];
  List<ClientModel> _dbClients = const [];
  List<TradeDocumentModel> _dbDocs = const [];
  List<Map<String, dynamic>> _loginLogs = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final snapshot = await _vm.loadSnapshot();
    if (!mounted) return;
    if (snapshot == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _users = snapshot.users;
      _dbClients = snapshot.clients;
      _dbDocs = snapshot.documents;
      _loginLogs = snapshot.loginLogs;
      _loading = false;
    });
  }

  String _maskHash(String raw) {
    if (raw.isEmpty) return '(not set)';
    if (raw.startsWith(r'$argon2id$')) return r'$argon2id$v=19$… [protected]';
    if (raw.length > 10) return '${raw.substring(0, 8)}… [protected]';
    return '[protected]';
  }

  Future<void> _copySnapshot(TradeState state) async {
    HapticFeedback.mediumImpact();
    final api = TradeLinkApiClient.instance;
    final payload = const JsonEncoder.withIndent('  ').convert({
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'storageLayers': {
        'sqliteLocalDb': {
          'file': 'tradelink_local.db',
          'tables': {
            'users': _users.length,
            'clients': _dbClients.length,
            'trade_documents': _dbDocs.length,
            'login_logs_recent': _loginLogs.length,
          },
        },
        'dartBackendServer': {
          'file': 'data/tradelink_server_db.json',
          'backupsDir': 'data/backups/',
          'url': api.baseUrl,
          'online': api.lastHealth?.online ?? false,
        },
        'firebaseFirestore': {
          'path': 'users/${state.cloudUserId ?? state.currentUser.userId}/...',
          'attached': BackendCoordinator.instance.cloudAttached,
        },
        'supabase': {
          'tables': [
            'public.audit_events',
            'public.fx_rates',
            'public.hs_codes',
            'public.user_roles',
            'public.role_permissions',
            'public.idempotency_keys',
            'public.job_queue',
            'public.api_rate_limits',
          ],
          'storageBucket': 'trade-documents (private, max 10 MB)',
        },
      },
      'activeWorkspaceCounts': {
        'user': state.currentUser.email,
        'clients': state.clients.length,
        'orders': state.orders.length,
        'invoices': state.invoices.length,
        'documents': state.documents.length,
        'tasks': state.tasks.length,
      },
    });
    await Clipboard.setData(ClipboardData(text: payload));
    if (mounted) showGlassToast(context, 'Redacted storage snapshot copied to clipboard');
  }

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final api = TradeLinkApiClient.instance;
    final coord = BackendCoordinator.instance;

    return GlassScaffold(
      title: 'Storage Inspector',
      subtitle: 'Live 4-layer data architecture map',
      actions: [
        GlassIconButton(
          icon: Icons.copy_all_rounded,
          tooltip: 'Copy JSON snapshot',
          onPressed: () => _copySnapshot(state),
        ),
        GlassIconButton(
          icon: Icons.refresh_rounded,
          tooltip: 'Refresh database',
          onPressed: _load,
        ),
      ],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          SmoothReveal(
            child: GlassCard(
              tint: AppColors.tradeTeal,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: const [
                      StatusPill('Argon2id', color: AppColors.successGreen),
                      StatusPill('Tenant-Isolated', color: AppColors.oceanBlue),
                      StatusPill('Offline-First', color: AppColors.tradeTeal),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Active Account: ${state.currentUser.email}',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Glass.text(context)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'SQLite holds ${_users.length} users · ${_dbClients.length} clients · ${_dbDocs.length} documents · ${_loginLogs.length} recent logins.',
                    style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          StatRow([
            StatTile(label: 'SQLite Rows', value: '${_users.length + _dbClients.length + _dbDocs.length + _loginLogs.length}', color: AppColors.tradeTeal),
            StatTile(label: 'Workspace Items', value: '${state.clients.length + state.orders.length + state.invoices.length + state.documents.length}', color: AppColors.oceanBlue),
          ]),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: PillTabs(
              options: const ['Layers', 'Users', 'Clients', 'Docs', 'Logins'],
              selected: _tab,
              onChanged: (v) {
                HapticFeedback.selectionClick();
                setState(() => _tab = v);
              },
            ),
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
            )
          else ...switch (_tab) {
              'Users' => [
                  const SectionHeader('SQLite · users (hashes redacted)'),
                  if (_users.isEmpty)
                    const EmptyState(icon: Icons.person_off_outlined, message: 'No local SQLite users yet')
                  else
                    for (final u in _users)
                      GlassTile(
                        icon: Icons.verified_user_outlined,
                        title: '${u['full_name'] ?? u['email']}',
                        subtitle:
                            '${u['email']} · ${u['role']} · ${u.containsKey('password') ? _maskHash('${u['password']}') : 'password stripped by query (Argon2id)'}',
                        color: AppColors.successGreen,
                      ),
                ],
              'Clients' => [
                  const SectionHeader('SQLite · clients'),
                  if (_dbClients.isEmpty)
                    const EmptyState(icon: Icons.people_outline, message: 'No SQLite clients stored')
                  else
                    for (final c in _dbClients)
                      GlassTile(
                        icon: Icons.business_outlined,
                        title: c.companyName,
                        subtitle: '${c.country} · ${c.role} · ${c.email}',
                        color: AppColors.oceanBlue,
                      ),
                ],
              'Docs' => [
                  const SectionHeader('SQLite · trade_documents'),
                  if (_dbDocs.isEmpty)
                    const EmptyState(icon: Icons.folder_open_outlined, message: 'No local documents stored')
                  else
                    for (final d in _dbDocs)
                      GlassTile(
                        icon: Icons.description_outlined,
                        title: d.title,
                        subtitle: '${d.category} · ${d.orderNumber} · ${d.status}',
                        color: AppColors.gold,
                      ),
                ],
              'Logins' => [
                  const SectionHeader('SQLite · login_logs'),
                  if (_loginLogs.isEmpty)
                    const EmptyState(icon: Icons.history_rounded, message: 'No login events recorded yet')
                  else
                    for (final l in _loginLogs)
                      () {
                        final ok = '${l['status'] ?? ''}'.toUpperCase() == 'SUCCESS' ||
                            l['success'] == 1 ||
                            l['success'] == true;
                        return GlassTile(
                          icon: ok
                              ? Icons.check_circle_outline_rounded
                              : Icons.error_outline_rounded,
                          title: '${l['email'] ?? 'unknown'}',
                          subtitle: '${l['role'] ?? ''} · ${l['status'] ?? ''} · ${l['timestamp'] ?? ''}',
                          color: ok ? AppColors.successGreen : AppColors.alertRed,
                        );
                      }(),
                ],
              _ => [
                  const SectionHeader('4-Layer Storage Architecture'),
                  _LayerCard(
                    badge: 'LAYER 1 · ALWAYS ON',
                    title: 'Local SQLite Database',
                    path: 'tradelink_local.db (App Documents)',
                    detail: 'Tables: users (Argon2id), clients, trade_documents, app_preferences, login_logs.',
                    accent: AppColors.successGreen,
                    icon: Icons.storage_rounded,
                  ),
                  _LayerCard(
                    badge: api.lastHealth?.online == true ? 'LAYER 2 · ONLINE' : 'LAYER 2 · STANDBY',
                    title: 'Pure-Dart Backend Server',
                    path: 'data/tradelink_server_db.json + data/backups/',
                    detail: 'Tenant-isolated users, clients, orders, invoices, ledger, documents, tasks & auditLogs.',
                    accent: AppColors.tradeTeal,
                    icon: Icons.dns_rounded,
                  ),
                  _LayerCard(
                    badge: coord.cloudAttached ? 'LAYER 3 · SYNCED' : 'LAYER 3 · CLOUD READY',
                    title: 'Firebase Firestore',
                    path: 'users/{uid}/clients, suppliers, tasks, audit_events',
                    detail: 'Protected by owner-only RBAC firestore.rules with real-time snapshot listeners.',
                    accent: AppColors.oceanBlue,
                    icon: Icons.cloud_sync_rounded,
                  ),
                  _LayerCard(
                    badge: coord.supabaseReady ? 'LAYER 4 · CONNECTED' : 'LAYER 4 · MIGRATED',
                    title: 'Supabase Postgres & Storage',
                    path: 'public.* tables + private bucket "trade-documents"',
                    detail: 'audit_events, fx_rates, hs_codes, user_roles, idempotency_keys, job_queue, api_rate_limits.',
                    accent: const Color(0xFF6366F1),
                    icon: Icons.table_chart_outlined,
                  ),
                ],
            },
        ],
      ),
    );
  }
}

class _LayerCard extends StatelessWidget {
  const _LayerCard({
    required this.badge,
    required this.title,
    required this.path,
    required this.detail,
    required this.accent,
    required this.icon,
  });

  final String badge;
  final String title;
  final String path;
  final String detail;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        tint: accent,
        radius: 20,
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: Glass.dark(context) ? 0.22 : 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, size: 22, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    badge,
                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: accent),
                  ),
                  const SizedBox(height: 2),
                  Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Glass.text(context))),
                  const SizedBox(height: 3),
                  Text(
                    path,
                    style: TextStyle(fontSize: 11.5, fontFamily: 'monospace', color: Glass.text(context).withValues(alpha: 0.85)),
                  ),
                  const SizedBox(height: 4),
                  Text(detail, style: TextStyle(fontSize: 12, height: 1.35, color: Glass.muted(context))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
