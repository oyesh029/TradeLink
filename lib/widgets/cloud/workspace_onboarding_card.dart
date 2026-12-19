import 'package:flutter/material.dart';

import '../../services/backend_coordinator.dart';
import '../../state/trade_state.dart';
import '../glass/glass.dart';

/// Shown on the dashboard when a signed-in user's cloud workspace is empty.
class WorkspaceOnboardingCard extends StatefulWidget {
  const WorkspaceOnboardingCard({super.key});

  @override
  State<WorkspaceOnboardingCard> createState() =>
      _WorkspaceOnboardingCardState();
}

class _WorkspaceOnboardingCardState extends State<WorkspaceOnboardingCard> {
  bool _loading = false;

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      await BackendCoordinator.instance.loadSampleWorkspace();
      if (mounted) {
        showGlassToast(
          context,
          'Sample workspace loaded to your cloud account',
        );
      }
    } catch (e) {
      if (mounted) {
        showGlassToast(context, 'Could not load sample data: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    if (!state.isCloudWorkspace ||
        !state.cloudReady ||
        state.hasWorkspaceData) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: GlassCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your cloud workspace is empty',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Glass.text(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Start adding clients and deals, or load a sample workspace to explore every module.',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: Glass.muted(context),
              ),
            ),
            const SizedBox(height: 16),
            GlassButton(
              label: 'Load sample workspace',
              icon: Icons.cloud_download_outlined,
              loading: _loading,
              onPressed: _loading ? null : _load,
            ),
          ],
        ),
      ),
    );
  }
}
