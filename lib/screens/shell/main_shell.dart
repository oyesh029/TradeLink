import 'dart:ui';

import 'package:flutter/material.dart';

import '../../widgets/glass/glass.dart';
import '../core/04_dashboard_screen.dart';
import '../core/05_client_management_screen.dart';
import '../deal_cycle/12_orders_screen.dart';
import '../logistics/14_shipment_tracking_screen.dart';
import 'modules_directory_sheet.dart';

/// Root shell with a floating frosted navigation bar.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  static const _screens = [
    DashboardScreen(),
    ClientManagementScreen(),
    OrdersScreen(),
    ShipmentTrackingScreen(),
    FinanceHubScreen(),
  ];

  static const _items = [
    (Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 'Home'),
    (Icons.people_outline_rounded, Icons.people_rounded, 'Clients'),
    (Icons.handshake_outlined, Icons.handshake_rounded, 'Deals'),
    (Icons.directions_boat_outlined, Icons.directions_boat_rounded, 'Logistics'),
    (Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded, 'Finance'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                color: Glass.fillStrong(context),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Glass.stroke(context)),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < _items.length; i++)
                    Expanded(
                      child: _NavItem(
                        icon: _items[i].$1,
                        activeIcon: _items[i].$2,
                        label: _items[i].$3,
                        selected: i == _currentIndex,
                        onTap: () => setState(() => _currentIndex = i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? Glass.accent(context) : Glass.muted(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.12) : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(selected ? activeIcon : icon, size: 22, color: color),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
