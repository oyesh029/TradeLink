import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/glass/glass.dart';
import '../../widgets/glass/liquid_glass.dart';
import '../../widgets/layout/responsive_layout.dart';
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

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final useRail = ResponsiveBreakpoints.useNavigationRail(context);
    final stack = IndexedStack(
      index: _currentIndex,
      children: [
        for (var i = 0; i < _screens.length; i++)
          AnimatedOpacity(
            opacity: i == _currentIndex ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: _screens[i],
          ),
      ],
    );

    final Widget shell = useRail
        ? Scaffold(
            backgroundColor: Colors.transparent,
            body: Row(
              children: [
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Glass.fillStrong(context),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: Glass.stroke(context)),
                          ),
                          child: NavigationRail(
                            backgroundColor: Colors.transparent,
                            selectedIndex: _currentIndex,
                            onDestinationSelected: _selectTab,
                            labelType: NavigationRailLabelType.all,
                            selectedIconTheme: IconThemeData(color: Glass.accent(context)),
                            unselectedIconTheme: IconThemeData(color: Glass.muted(context)),
                            destinations: [
                              for (final item in _items)
                                NavigationRailDestination(
                                  icon: Icon(item.$1),
                                  selectedIcon: Icon(item.$2),
                                  label: Text(item.$3),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(child: stack),
              ],
            ),
          )
        : Scaffold(
            backgroundColor: Colors.transparent,
            extendBody: true,
            body: stack,
            bottomNavigationBar: SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: LiquidGlassSurface(
                radius: 34,
                blurSigma: 28,
                strokeWidth: 1.35,
                child: SizedBox(
                  height: 70,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final tabWidth = constraints.maxWidth / _items.length;
                      final reducedMotion = MediaQuery.disableAnimationsOf(context);
                      return Stack(
                        children: [
                          // Sliding Liquid Glass droplet pill behind the active tab
                          AnimatedPositioned(
                            duration: reducedMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 340),
                            curve: Curves.easeOutBack,
                            left: _currentIndex * tabWidth + 6,
                            top: 7,
                            bottom: 7,
                            width: (tabWidth - 12).clamp(24.0, double.infinity),
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(28),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: Glass.dark(context)
                                        ? [
                                            const Color(0xFF5EEAD4).withValues(alpha: 0.24),
                                            const Color(0xFF38BDF8).withValues(alpha: 0.14),
                                          ]
                                        : [
                                            Colors.white.withValues(alpha: 0.88),
                                            const Color(0xFFBAE6FD).withValues(alpha: 0.45),
                                          ],
                                  ),
                                  border: Border.all(
                                    color: (Glass.dark(context)
                                            ? const Color(0xFF99F6E4)
                                            : Colors.white)
                                        .withValues(alpha: Glass.dark(context) ? 0.36 : 0.90),
                                    width: 1.1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Glass.accent(context).withValues(alpha: 0.18),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              for (var i = 0; i < _items.length; i++)
                                Expanded(
                                  child: _NavItem(
                                    icon: _items[i].$1,
                                    activeIcon: _items[i].$2,
                                    label: _items[i].$3,
                                    selected: i == _currentIndex,
                                    onTap: () => _selectTab(i),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          );

    // Native Android back gesture: return to Home tab first before exiting app.
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) {
          _selectTab(0);
        }
      },
      child: shell,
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
          AnimatedScale(
            scale: selected ? 1.08 : 1.0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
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
