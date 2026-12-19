import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../widgets/glass/glass.dart';

/// Module 23: Alerts grouped by day, with a single "mark all read".
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _filter = 'All';

  IconData _icon(String category) => switch (category) {
        'Payments' => Icons.payments_outlined,
        'Orders' => Icons.receipt_long_outlined,
        _ => Icons.notifications_none_rounded,
      };

  void _open(NotificationModel n) {
    TradeStateInherited.of(context).markNotificationRead(n.notificationId);
    showGlassSheet<void>(
      context,
      title: n.title,
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(n.detail, style: TextStyle(fontSize: 14.5, height: 1.45, color: Glass.text(context))),
          const SizedBox(height: 12),
          Text('${n.category} · ${n.timeAgo}', style: TextStyle(fontSize: 12.5, color: Glass.muted(context))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final list = state.notifications.where((n) => _filter == 'All' || n.category == _filter).toList();
    final groups = <String, List<NotificationModel>>{};
    for (final n in list) {
      groups.putIfAbsent(n.group, () => []).add(n);
    }
    final hasUnread = state.notifications.any((n) => !n.isRead);

    return GlassScaffold(
      title: 'Alerts',
      actions: [
        if (hasUnread)
          GlassIconButton(
            icon: Icons.done_all_rounded,
            tooltip: 'Mark all read',
            onPressed: state.markAllNotificationsRead,
          ),
      ],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          PillTabs(
            options: const ['All', 'Orders', 'Payments', 'System'],
            selected: _filter,
            onChanged: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 8),
          if (list.isEmpty)
            const EmptyState(icon: Icons.notifications_off_outlined, message: "You're all caught up")
          else
            for (final entry in groups.entries) ...[
              SectionHeader(entry.key),
              for (final n in entry.value)
                GlassTile(
                  icon: _icon(n.category),
                  title: n.title,
                  subtitle: n.timeAgo,
                  color: n.isRead ? Glass.muted(context) : null,
                  trailing: n.isRead
                      ? null
                      : Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: Glass.accent(context), shape: BoxShape.circle),
                        ),
                  onTap: () => _open(n),
                ),
            ],
        ],
      ),
    );
  }
}
