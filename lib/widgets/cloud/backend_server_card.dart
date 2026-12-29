import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../screens/insights/backend_ops_screen.dart';
import '../../services/api/tradelink_api_client.dart';
import '../../services/backend_coordinator.dart';
import '../../theme/app_colors.dart';
import '../glass/glass.dart';

/// Settings card exposing live status, URL configuration, and sync controls
/// for the pure-Dart TradeLink API gateway (`bin/tradelink_server.dart`).
class BackendServerCard extends StatefulWidget {
  const BackendServerCard({super.key});

  @override
  State<BackendServerCard> createState() => _BackendServerCardState();
}

class _BackendServerCardState extends State<BackendServerCard> {
  bool _checking = false;
  bool _syncing = false;

  Future<void> _ping() async {
    if (_checking) return;
    HapticFeedback.selectionClick();
    setState(() => _checking = true);
    final health = await TradeLinkApiClient.instance.checkHealth();
    if (!mounted) return;
    setState(() => _checking = false);
    showGlassToast(
      context,
      health.online
          ? 'Dart backend online · ${health.latencyMs} ms'
          : 'Backend unreachable — offline mode active',
      error: !health.online,
    );
  }

  Future<void> _syncReference() async {
    if (_syncing) return;
    HapticFeedback.selectionClick();
    setState(() => _syncing = true);
    final result = await BackendCoordinator.instance.syncFromDartBackend();
    if (!mounted) return;
    setState(() => _syncing = false);
    showGlassToast(context, result.message, error: !result.ok);
  }

  void _editUrl() {
    final ctrl = TextEditingController(text: TradeLinkApiClient.instance.baseUrl);
    showGlassSheet<void>(
      context,
      title: 'Backend Server URL',
      builder: (sheetCtx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Run locally with `dart run bin/tradelink_server.dart`.\nAndroid emulator default: http://10.0.2.2:8080',
            style: TextStyle(fontSize: 12.5, height: 1.4, color: Glass.muted(sheetCtx)),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Gateway URL',
              hintText: 'http://10.0.2.2:8080',
              prefixIcon: Icon(Icons.dns_outlined),
            ),
          ),
          const SizedBox(height: 16),
          GlassButton(
            label: 'Save & Ping Server',
            icon: Icons.bolt_rounded,
            onPressed: () {
              TradeLinkApiClient.instance.setBaseUrl(ctrl.text);
              Navigator.pop(sheetCtx);
              _ping();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = TradeLinkApiClient.instance;
    return ListenableBuilder(
      listenable: api,
      builder: (context, _) {
        final health = api.lastHealth;
        final online = health?.online == true;
        final statusText = health == null
            ? 'Not checked · tap Ping'
            : online
                ? 'Online · ${health.latencyMs} ms · v${health.version.isEmpty ? '2.0' : health.version}'
                : 'Offline (local engine active)';
        final statusColorVal = health == null
            ? Glass.muted(context)
            : online
                ? AppColors.successGreen
                : AppColors.gold;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader('Dart Backend Server'),
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      online ? Icons.cloud_done_rounded : Icons.dns_outlined,
                      color: statusColorVal,
                    ),
                    title: Text(statusText),
                    subtitle: Text(
                      api.baseUrl.isEmpty ? 'Not configured' : api.baseUrl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: TextButton(
                      onPressed: _checking ? null : _ping,
                      child: _checking
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Ping'),
                    ),
                    onTap: _editUrl,
                  ),
                  if (online)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Row(
                        children: [
                          StatusPill('Breaker: ${health!.circuitState}', color: AppColors.tradeTeal),
                          const SizedBox(width: 8),
                          StatusPill('Queue: ${health.queuePending}', color: AppColors.oceanBlue),
                        ],
                      ),
                    ),
                  ListTile(
                    leading: const Icon(Icons.sync_rounded),
                    title: const Text('Sync FX & HS Codes'),
                    subtitle: const Text('Pull Redis-cached market data'),
                    trailing: _syncing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(Icons.chevron_right_rounded, color: Glass.muted(context)),
                    onTap: _syncing ? null : _syncReference,
                  ),
                  ListTile(
                    leading: const Icon(Icons.monitor_heart_outlined),
                    title: const Text('Open Server Console'),
                    subtitle: const Text('Metrics, Argon2id auth, sync & backups'),
                    trailing: Icon(Icons.chevron_right_rounded, color: Glass.muted(context)),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const BackendOpsScreen()),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
