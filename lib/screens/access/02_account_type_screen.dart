import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../viewmodels/account_type_view_model.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/hover_fx.dart';
import '../../widgets/theme_toggle_button.dart';
import '../../widgets/tradelink_brand_logo.dart';
import '../insights/ai_assistant_screen.dart';
import '../insights/privacy_policy_screen.dart';
import '../logistics/logistics_story_screen.dart';
import '../logistics/visual_showcase_studio_screen.dart';
import '../shell/main_shell.dart';
import '02_login_screen.dart';
import '03_registration_screen.dart';

/// Step 1 of 2: Electric, interactive flagship landing & role selection page.
/// Renders a multi-section showcase website on desktop/web (>= 920dp) and a
/// vibrant stacked onboarding experience on mobile.
class AccountTypeScreen extends StatefulWidget {
  final UserRole initialRole;

  const AccountTypeScreen({super.key, this.initialRole = UserRole.agent});

  @override
  State<AccountTypeScreen> createState() => _AccountTypeScreenState();
}

class _AccountTypeScreenState extends State<AccountTypeScreen>
    with SingleTickerProviderStateMixin {
  late UserRole _selectedRole = widget.initialRole;
  final AccountTypeViewModel _vm = AccountTypeViewModel();
  final ScrollController _scrollController = ScrollController();
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward();

  static const _roles = [
    (
      UserRole.agent,
      'Commission Agent',
      'Manage buyers, factories, quotes & commissions',
      Icons.handshake_outlined,
      AppColors.tradeTeal,
    ),
    (
      UserRole.importer,
      'Importer (Buyer)',
      'Track RFQs, orders, customs duties & shipments',
      Icons.south_west_rounded,
      AppColors.oceanBlue,
    ),
    (
      UserRole.exporter,
      'Exporter (Supplier)',
      'Send quotations, upload B/Ls & settle invoices',
      Icons.north_east_rounded,
      AppColors.gold,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedRole();
  }

  @override
  void dispose() {
    _vm.dispose();
    _scrollController.dispose();
    _ambient.dispose();
    super.dispose();
  }

  Future<void> _loadSavedRole() async {
    final savedRole = await _vm.loadLastSelectedRole();
    if (savedRole != null && mounted) setState(() => _selectedRole = savedRole);
  }

  void _proceedToLogin() {
    _vm.saveSelectedRole(_selectedRole);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LoginScreen(selectedRole: _selectedRole),
      ),
    );
  }

  void _enterDemoMode() {
    HapticFeedback.mediumImpact();
    _vm.saveSelectedRole(_selectedRole);
    TradeStateInherited.of(context).loginAsRole(_selectedRole);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainShell()),
    );
  }

  void _openStory() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LogisticsStoryScreen()),
    );
  }

  void _openAi() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AiAssistantScreen()),
    );
  }

  void _openRegistration() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RegistrationScreen()),
    );
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
    );
  }

  String _shortTitle(UserRole role) => switch (role) {
        UserRole.importer => 'Importer',
        UserRole.exporter => 'Exporter',
        UserRole.admin => 'Admin',
        UserRole.agent => 'Commission Agent',
      };

  Widget _buildFormCard(BuildContext context, {bool compact = false}) {
    final isDark = Glass.dark(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: AppColors.tradeTeal.withValues(alpha: isDark ? 0.18 : 0.12),
            blurRadius: 42,
            offset: const Offset(0, 16),
          ),
          BoxShadow(
            color: const Color(0xFF4F46E5).withValues(alpha: isDark ? 0.14 : 0.08),
            blurRadius: 48,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: GlassCard(
        radius: 28,
        padding: EdgeInsets.all(compact ? 22 : 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (compact) ...[
              const Center(child: TradeLinkLogo(size: 52)),
              const SizedBox(height: 16),
            ],
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              margin: const EdgeInsets.only(bottom: 10),
              alignment: Alignment.center,
              child: Text(
                'STEP 1 OF 2 • SELECT ACCOUNT TYPE',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                  color: isDark ? const Color(0xFF5EEAD4) : AppColors.oceanBlue,
                ),
              ),
            ),
            Text(
              'Select Account Type',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 24 : 27,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.7,
                color: Glass.text(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose your workspace to unlock tailored trade modules.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Glass.muted(context)),
            ),
            const SizedBox(height: 14),
            for (final (role, title, subtitle, icon, color) in _roles)
              _RoleOption(
                title: title,
                subtitle: subtitle,
                icon: icon,
                accent: color,
                selected: role == _selectedRole,
                onTap: () => setState(() => _selectedRole = role),
              ),
            const SizedBox(height: 8),
            GlassButton(
              label: 'Continue as ${_shortTitle(_selectedRole)}',
              icon: Icons.arrow_forward_rounded,
              onPressed: _proceedToLogin,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: GlassButton(
                    label: 'Login',
                    secondary: true,
                    onPressed: _proceedToLogin,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GlassButton(
                    label: 'Sign In',
                    secondary: true,
                    onPressed: _proceedToLogin,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                TextButton.icon(
                  onPressed: _enterDemoMode,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  ),
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 15),
                  label: const Text(
                    'Try Demo',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: _openRegistration,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  ),
                  child: const Text('Create an account'),
                ),
              ],
            ),
            const PrivacyPolicyLink(),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 920;
    final isDark = Glass.dark(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            // Scrollable flagship landing experience (behind floating top bar)
            SingleChildScrollView(
              controller: _scrollController,
              padding: EdgeInsets.fromLTRB(
                isWide ? 48 : 20,
                isWide ? 82 : 64,
                isWide ? 48 : 20,
                40,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isWide ? 1240 : 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Section 1: Above-the-fold Hero
                      if (isWide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 12,
                              child: _HeroShowcase(
                                animation: _ambient,
                                onOpenStory: _openStory,
                                onOpenAi: _openAi,
                              ),
                            ),
                            const SizedBox(width: 48),
                            Expanded(
                              flex: 9,
                              child: _buildFormCard(context),
                            ),
                          ],
                        )
                      else ...[
                        _buildFormCard(context, compact: true),
                        const SizedBox(height: 18),
                        _MobileHighlightStrip(
                          onOpenStory: _openStory,
                          onOpenAi: _openAi,
                        ),
                      ],

                      // Section 2: Live FX & Corridor Ticker Strip
                      const SizedBox(height: 36),
                      const _LiveMarketTicker(),

                      // Section 3: Flagship Interactive Bento Showcase
                      const SizedBox(height: 44),
                      _BentoShowcaseSection(
                        isWide: isWide,
                        animation: _ambient,
                        onOpenStory: _openStory,
                        onOpenAi: _openAi,
                      ),

                      // Section 4: High-Impact Bottom CTA Banner (wide web showcase)
                      if (isWide) ...[
                        const SizedBox(height: 44),
                        _BottomCtaBanner(
                          onLaunch: _scrollToTop,
                          onRegister: _openRegistration,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // Floating Frosted Top Navigation Bar (always on top for hit-testing)
            if (isWide)
              Positioned(
                top: 10,
                left: 32,
                right: 32,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF07152E).withValues(alpha: 0.72)
                          : Colors.white.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                    child: Row(
                      children: [
                        const TradeLinkLogo(size: 32),
                        const SizedBox(width: 10),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Trade',
                                style: TextStyle(color: Glass.text(context)),
                              ),
                              const TextSpan(
                                text: 'Link',
                                style: TextStyle(color: AppColors.tradeTeal),
                              ),
                            ],
                          ),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.6,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const StatusPill('LIVE v4.0', color: AppColors.tradeTeal),
                        const Spacer(),
                        _TopNavButton(
                          icon: Icons.movie_filter_outlined,
                          label: 'Trade Journey',
                          onPressed: _openStory,
                        ),
                        const SizedBox(width: 8),
                        _TopNavButton(
                          icon: Icons.blur_on_rounded,
                          label: 'Render Studio',
                          color: const Color(0xFFFBBF24),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const VisualShowcaseStudioScreen()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _TopNavButton(
                          icon: Icons.auto_awesome_rounded,
                          label: 'AI Copilot',
                          color: const Color(0xFF00D4C4),
                          onPressed: _openAi,
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: _openRegistration,
                          child: const Text(
                            'Sign Up',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const ThemeToggleButton(),
                      ],
                    ),
                  ),
                ),
              )
            else
              const Positioned(
                top: 12,
                right: 16,
                child: ThemeToggleButton(),
              ),
          ],
        ),
      ),
    );
  }
}

class _TopNavButton extends StatelessWidget {
  const _TopNavButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? Glass.text(context);
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16, color: fg),
      label: Text(
        label,
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Glass.text(context)),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        backgroundColor: Glass.fill(context).withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Glass.stroke(context).withValues(alpha: 0.5)),
        ),
      ),
    );
  }
}

/// Dramatic web/desktop left-side hero showcase with electric gradient headline
/// and an interactive global shipping corridor map.
class _HeroShowcase extends StatelessWidget {
  const _HeroShowcase({
    required this.animation,
    required this.onOpenStory,
    required this.onOpenAi,
  });

  final Animation<double> animation;
  final VoidCallback onOpenStory;
  final VoidCallback onOpenAi;

  @override
  Widget build(BuildContext context) {
    final isDark = Glass.dark(context);
    final text = Glass.text(context);
    final muted = Glass.muted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Luminous announcement badge
        HoverLift(
          lift: -1.5,
          scale: 1.02,
          child: GestureDetector(
            onTap: onOpenAi,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF00D4C4).withValues(alpha: isDark ? 0.24 : 0.14),
                    const Color(0xFF4F46E5).withValues(alpha: isDark ? 0.24 : 0.12),
                  ],
                ),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: const Color(0xFF5EEAD4).withValues(alpha: 0.48),
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 15, color: Color(0xFF00D4C4)),
                  SizedBox(width: 7),
                  Text(
                    'On-Device RAG AI Trade Copilot',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.tradeTeal,
                    ),
                  ),
                  SizedBox(width: 6),
                  Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.tradeTeal),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),

        // Giant hero typography
        Text(
          'Global Trade,',
          style: TextStyle(
            fontSize: 58,
            height: 1.02,
            fontWeight: FontWeight.w900,
            letterSpacing: -2.4,
            color: text,
          ),
        ),
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Color(0xFF00E5D4), Color(0xFF38BDF8), Color(0xFF818CF8), Color(0xFFFBBF24)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(bounds),
          child: const Text(
            'Commanded.',
            style: TextStyle(
              fontSize: 60,
              height: 1.06,
              fontWeight: FontWeight.w900,
              letterSpacing: -2.4,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Text(
            'An electrifying maritime operating system connecting RFQs, Incoterms, '
            'Letters of Credit, customs intelligence, live container voyages, and automated commissions.',
            style: TextStyle(fontSize: 16, height: 1.55, color: muted),
          ),
        ),
        const SizedBox(height: 26),

        // Interactive Global Shipping Corridor Map
        _InteractiveCorridorMap(
          animation: animation,
          onOpenStory: onOpenStory,
        ),

        const SizedBox(height: 22),
        const Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            _MiniBadge(Icons.verified_user_outlined, 'Zero-Trust RBAC'),
            _MiniBadge(Icons.bolt_rounded, 'Pure Dart Speed'),
            _MiniBadge(Icons.cloud_done_outlined, 'Offline-First Sync'),
            _MiniBadge(Icons.policy_outlined, 'UCP 600 & Incoterms'),
          ],
        ),
      ],
    );
  }
}

/// Clickable global corridor map allowing visitors to inspect real shipping
/// lanes right on the landing page.
class _InteractiveCorridorMap extends StatefulWidget {
  const _InteractiveCorridorMap({
    required this.animation,
    required this.onOpenStory,
  });

  final Animation<double> animation;
  final VoidCallback onOpenStory;

  @override
  State<_InteractiveCorridorMap> createState() => _InteractiveCorridorMapState();
}

class _InteractiveCorridorMapState extends State<_InteractiveCorridorMap> {
  int _activeIndex = 0;

  static const _corridors = [
    (
      label: 'KHI → JEA',
      route: 'Karachi → Jebel Ali',
      transit: '4 days',
      vessel: 'MV Gulf Meridian',
      cargo: '40ft HC · Textiles',
      color: Color(0xFF2DD4BF),
      start: Offset(0.16, 0.56),
      ctrl: Offset(0.36, 0.16),
      end: Offset(0.56, 0.42),
    ),
    (
      label: 'SIA → RTM',
      route: 'Sialkot → Rotterdam',
      transit: '21 days',
      vessel: 'MSC TradeLink IV',
      cargo: '40ft · Sports Goods',
      color: Color(0xFF38BDF8),
      start: Offset(0.16, 0.56),
      ctrl: Offset(0.45, 0.08),
      end: Offset(0.86, 0.24),
    ),
    (
      label: 'SHA → HAM',
      route: 'Shanghai → Hamburg',
      transit: '26 days',
      vessel: 'COSCO Aurora',
      cargo: '40ft · Machinery',
      color: Color(0xFFFBBF24),
      start: Offset(0.82, 0.62),
      ctrl: Offset(0.52, 0.80),
      end: Offset(0.22, 0.26),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final active = _corridors[_activeIndex];
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF040F22), Color(0xFF092544), Color(0xFF0A3B4C)],
        ),
        border: Border.all(color: active.color.withValues(alpha: 0.45), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: active.color.withValues(alpha: 0.20),
            blurRadius: 34,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: SizedBox(
          height: 214,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Animated curved sea-lanes canvas
              AnimatedBuilder(
                animation: widget.animation,
                builder: (context, _) => CustomPaint(
                  painter: _GlobalCorridorPainter(
                    corridors: _corridors,
                    activeIndex: _activeIndex,
                    t: reducedMotion ? 0.68 : widget.animation.value,
                  ),
                ),
              ),

              // Top bar inside map: interactive corridor selector + 4-Act button
              Positioned(
                top: 14,
                left: 14,
                right: 14,
                child: Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (var i = 0; i < _corridors.length; i++)
                            GestureDetector(
                              onTap: () => setState(() => _activeIndex = i),
                              child: AnimatedContainer(
                                duration: reducedMotion
                                    ? Duration.zero
                                    : const Duration(milliseconds: 220),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: i == _activeIndex
                                      ? _corridors[i].color.withValues(alpha: 0.28)
                                      : Colors.black.withValues(alpha: 0.30),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: i == _activeIndex
                                        ? _corridors[i].color
                                        : Colors.white.withValues(alpha: 0.18),
                                  ),
                                ),
                                child: Text(
                                  _corridors[i].label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: i == _activeIndex
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.72),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    HoverLift(
                      lift: -1.5,
                      scale: 1.03,
                      child: GestureDetector(
                        onTap: widget.onOpenStory,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF00D4C4), Color(0xFF0EA5E9)],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00D4C4).withValues(alpha: 0.35),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.play_arrow_rounded, size: 15, color: Color(0xFF04101E)),
                              SizedBox(width: 3),
                              Text(
                                '4-Act Journey',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF04101E),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Bottom telemetry bar
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.36),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: _MapStat(label: active.route, value: active.vessel, accent: active.color)),
                      const SizedBox(width: 12),
                      _MapStat(label: 'Transit ETA', value: active.transit, accent: Colors.white),
                      const SizedBox(width: 12),
                      _MapStat(label: 'Load', value: active.cargo, accent: Colors.white),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapStat extends StatelessWidget {
  const _MapStat({required this.label, required this.value, required this.accent});

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10.5, color: Colors.white.withValues(alpha: 0.68)),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: accent),
        ),
      ],
    );
  }
}

class _GlobalCorridorPainter extends CustomPainter {
  const _GlobalCorridorPainter({
    required this.corridors,
    required this.activeIndex,
    required this.t,
  });

  final List<
      ({
        String label,
        String route,
        String transit,
        String vessel,
        String cargo,
        Color color,
        Offset start,
        Offset ctrl,
        Offset end,
      })> corridors;
  final int activeIndex;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    // Faint radar/latitude grid
    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.11);
    for (var i = 1; i < 6; i++) {
      final y = size.height * i / 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    for (var i = 1; i < 9; i++) {
      final x = size.width * i / 9;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    // Subtle sonar pulse circles
    final radarCenter = Offset(size.width * 0.52, size.height * 0.45);
    for (final r in [46.0, 92.0, 145.0]) {
      canvas.drawCircle(radarCenter, r, gridPaint);
    }

    // Draw corridors (inactive muted first, active glowing on top)
    for (var i = 0; i < corridors.length; i++) {
      final c = corridors[i];
      final isActive = i == activeIndex;
      final p0 = Offset(size.width * c.start.dx, size.height * c.start.dy);
      final p1 = Offset(size.width * c.ctrl.dx, size.height * c.ctrl.dy);
      final p2 = Offset(size.width * c.end.dx, size.height * c.end.dy);
      final path = Path()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(p1.dx, p1.dy, p2.dx, p2.dy);

      if (isActive) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
            ..color = c.color.withValues(alpha: 0.35),
        );
      }

      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = isActive ? 2.5 : 1.2
          ..color = c.color.withValues(alpha: isActive ? 0.95 : 0.25),
      );

      // Port hub dots
      for (final pt in [p0, p2]) {
        if (isActive) {
          canvas.drawCircle(pt, 9, Paint()..color = c.color.withValues(alpha: 0.22));
        }
        canvas.drawCircle(pt, isActive ? 4.2 : 2.6, Paint()..color = isActive ? Colors.white : c.color.withValues(alpha: 0.45));
      }

      // Traveling vessel beacon along active path
      if (isActive) {
        final metrics = path.computeMetrics().toList();
        if (metrics.isNotEmpty) {
          final m = metrics.first;
          final pos = m.getTangentForOffset(m.length * (0.15 + 0.7 * t))?.position;
          if (pos != null) {
            final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 4);
            canvas.drawCircle(
              pos,
              10 + pulse * 4,
              Paint()..color = c.color.withValues(alpha: 0.30),
            );
            canvas.drawCircle(pos, 5, Paint()..color = Colors.white);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GlobalCorridorPainter oldDelegate) =>
      oldDelegate.activeIndex != activeIndex || oldDelegate.t != t;
}

class _MobileHighlightStrip extends StatelessWidget {
  const _MobileHighlightStrip({
    required this.onOpenStory,
    required this.onOpenAi,
  });

  final VoidCallback onOpenStory;
  final VoidCallback onOpenAi;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _GradientActionChip(
            icon: Icons.movie_filter_outlined,
            label: '4-Act Journey',
            colors: const [Color(0xFF0B2545), Color(0xFF0F766E)],
            onTap: onOpenStory,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _GradientActionChip(
            icon: Icons.auto_awesome_rounded,
            label: 'Ask Trade AI',
            colors: const [Color(0xFF312E81), Color(0xFF0284C7)],
            onTap: onOpenAi,
          ),
        ),
      ],
    );
  }
}

class _GradientActionChip extends StatelessWidget {
  const _GradientActionChip({
    required this.icon,
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(colors: colors),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          boxShadow: [
            BoxShadow(
              color: colors.last.withValues(alpha: 0.28),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: const Color(0xFF99F6E4)),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveMarketTicker extends StatelessWidget {
  const _LiveMarketTicker();

  static const _items = [
    ('USD/PKR', '278.45', '+0.14%', Color(0xFF22C55E)),
    ('EUR/USD', '1.0842', '+0.22%', Color(0xFF22C55E)),
    ('AED/PKR', '75.81', '+0.09%', Color(0xFF22C55E)),
    ('CNY/USD', '0.1384', '-0.05%', Color(0xFFF59E0B)),
    ('KHI → JEA', '4 DAYS', 'ON TIME', Color(0xFF2DD4BF)),
    ('SIA → RTM', '21 DAYS', 'SAILING', Color(0xFF38BDF8)),
    ('UCP 600', 'VERIFIED', 'L/C READY', Color(0xFF818CF8)),
    ('SECURITY', 'ARGON2ID', 'ZERO-TRUST', Color(0xFF2DD4BF)),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Glass.dark(context);
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < _items.length; i++) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _items[i].$4.withValues(alpha: isDark ? 0.14 : 0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _items[i].$4.withValues(alpha: 0.28)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(color: _items[i].$4, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      _items[i].$1,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Glass.text(context),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _items[i].$2,
                      style: TextStyle(fontSize: 11.5, color: Glass.muted(context), fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _items[i].$3,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: _items[i].$4,
                      ),
                    ),
                  ],
                ),
              ),
              if (i < _items.length - 1) const SizedBox(width: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _BentoShowcaseSection extends StatelessWidget {
  const _BentoShowcaseSection({
    required this.isWide,
    required this.animation,
    required this.onOpenStory,
    required this.onOpenAi,
  });

  final bool isWide;
  final Animation<double> animation;
  final VoidCallback onOpenStory;
  final VoidCallback onOpenAi;

  @override
  Widget build(BuildContext context) {
    final journeyCard = HoverLift(
      lift: -3,
      child: GestureDetector(
        onTap: onOpenStory,
        child: Container(
          constraints: const BoxConstraints(minHeight: 220),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF041427), Color(0xFF0D3B66), Color(0xFF0E7C7B)],
            ),
            border: Border.all(color: const Color(0xFF2DD4BF).withValues(alpha: 0.38)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0E7C7B).withValues(alpha: 0.28),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: SizedBox(
                    width: 170,
                    height: 110,
                    child: CustomPaint(painter: _MiniVesselPainter()),
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const StatusPill('INTERACTIVE 4-ACT EXPERIENCE', color: Color(0xFF2DD4BF)),
                  const SizedBox(height: 12),
                  const Text(
                    'Crane to Ocean Vessel',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Text(
                      'Scroll through reach-stackers, highway freight, and deep-ocean container liners.',
                      style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.78)),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Play Showcase',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF5EEAD4),
                        ),
                      ),
                      SizedBox(width: 5),
                      Icon(Icons.arrow_forward_rounded, size: 16, color: Color(0xFF5EEAD4)),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final aiCard = HoverLift(
      lift: -3,
      child: GestureDetector(
        onTap: onOpenAi,
        child: Container(
          constraints: const BoxConstraints(minHeight: 220),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF0369A1)],
            ),
            border: Border.all(color: const Color(0xFF818CF8).withValues(alpha: 0.42)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.28),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 16, color: Color(0xFF7DD3FC)),
                  SizedBox(width: 6),
                  Text(
                    'HYBRID RAG AI',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: Color(0xFF7DD3FC),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Ask anything about global trade',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '"HS code for cotton terry towels?"',
                      style: TextStyle(fontSize: 11.5, color: Colors.white.withValues(alpha: 0.72), fontStyle: FontStyle.italic),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '→ 6302.60 · Form E & zero-rated export docs',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF5EEAD4)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final smallTiles = [
      const _BentoMiniCard(
        icon: Icons.drag_indicator_rounded,
        title: 'Drag & Drop Ops',
        subtitle: 'Drag orders, documents & tasks across live stages seamlessly.',
        accent: AppColors.gold,
        pill: 'Interactive UI',
      ),
      const _BentoMiniCard(
        icon: Icons.trending_up_rounded,
        title: 'Commission Engine',
        subtitle: 'Real-time earnings ledger, L/C tracking & CSV exports.',
        accent: AppColors.successGreen,
        pill: '+28.4% MoM',
      ),
      const _BentoMiniCard(
        icon: Icons.shield_outlined,
        title: 'Enterprise Fortress',
        subtitle: 'Argon2id, RBAC, rate limits, Redis cache & circuit breakers.',
        accent: Color(0xFF38BDF8),
        pill: '32 / 32 Built',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Column(
            children: [
              Text(
                'PLATFORM SHOWCASE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.8,
                  color: Glass.dark(context) ? const Color(0xFF5EEAD4) : AppColors.oceanBlue,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Everything modern trade desks demand',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: isWide ? 32 : 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.9,
                  color: Glass.text(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (isWide) ...[
          Row(
            children: [
              Expanded(flex: 12, child: journeyCard),
              const SizedBox(width: 18),
              Expanded(flex: 10, child: aiCard),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              for (var i = 0; i < smallTiles.length; i++) ...[
                Expanded(child: smallTiles[i]),
                if (i < smallTiles.length - 1) const SizedBox(width: 18),
              ],
            ],
          ),
        ] else ...[
          journeyCard,
          const SizedBox(height: 14),
          aiCard,
          const SizedBox(height: 14),
          for (final t in smallTiles) ...[
            t,
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }
}

class _BentoMiniCard extends StatelessWidget {
  const _BentoMiniCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.pill,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final String pill;

  @override
  Widget build(BuildContext context) {
    return HoverLift(
      lift: -2,
      child: GlassCard(
        radius: 24,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: Glass.dark(context) ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Icon(icon, size: 22, color: accent),
                ),
                const Spacer(),
                StatusPill(pill, color: accent),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: Glass.text(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: TextStyle(fontSize: 13, height: 1.45, color: Glass.muted(context)),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniVesselPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final wavePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xFF5EEAD4).withValues(alpha: 0.35);
    for (var i = 0; i < 3; i++) {
      final y = size.height * (0.68 + i * 0.13);
      final p = Path()..moveTo(0, y);
      for (double x = 0; x <= size.width; x += 24) {
        p.quadraticBezierTo(x + 12, y - 5, x + 24, y);
      }
      canvas.drawPath(p, wavePaint);
    }

    // Stylized hull silhouette
    final hull = Path()
      ..moveTo(size.width * 0.12, size.height * 0.62)
      ..lineTo(size.width * 0.90, size.height * 0.62)
      ..lineTo(size.width * 0.96, size.height * 0.50)
      ..lineTo(size.width * 0.18, size.height * 0.50)
      ..close();
    canvas.drawPath(hull, Paint()..color = const Color(0xFF0A1D3D).withValues(alpha: 0.9));

    // Colorful stacked containers
    final containerColors = [
      const Color(0xFF2DD4BF),
      const Color(0xFFFBBF24),
      const Color(0xFF38BDF8),
      const Color(0xFFFB7185),
    ];
    for (var c = 0; c < 4; c++) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * (0.24 + c * 0.14), size.height * 0.36, 18, 12),
        const Radius.circular(2),
      );
      canvas.drawRRect(rect, Paint()..color = containerColors[c]);
      if (c < 3) {
        final rect2 = RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width * (0.28 + c * 0.14), size.height * 0.23, 18, 11),
          const Radius.circular(2),
        );
        canvas.drawRRect(rect2, Paint()..color = containerColors[(c + 2) % 4].withValues(alpha: 0.9));
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BottomCtaBanner extends StatelessWidget {
  const _BottomCtaBanner({
    required this.onLaunch,
    required this.onRegister,
  });

  final VoidCallback onLaunch;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 34),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF06162D), Color(0xFF0E3B68), Color(0xFF0F766E)],
        ),
        border: Border.all(color: const Color(0xFF5EEAD4).withValues(alpha: 0.36)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F766E).withValues(alpha: 0.30),
            blurRadius: 36,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ready to elevate your trade desk?',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.9,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Run buyers, factories, logistics, finance, and AI compliance inside one breathtaking workspace.',
                  style: TextStyle(fontSize: 14.5, color: Colors.white.withValues(alpha: 0.80)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          ElevatedButton.icon(
            onPressed: onLaunch,
            icon: const Icon(Icons.rocket_launch_rounded, size: 18),
            label: const Text('Select Role', style: TextStyle(fontWeight: FontWeight.w800)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00D4C4),
              foregroundColor: const Color(0xFF04101E),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: onRegister,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.38)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            child: const Text('Create Free Account', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Glass.fill(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Glass.stroke(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.tradeTeal),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Glass.text(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  const _RoleOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: HoverLift(
        lift: -2,
        scale: 1.008,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Glass.radius + 2),
            border: Border.all(
              color: selected ? accent.withValues(alpha: 0.90) : Colors.transparent,
              width: 1.8,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.24),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : const [],
          ),
          child: GlassCard(
            blur: false,
            onTap: onTap,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            tint: selected ? accent : null,
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: selected ? 0.24 : 0.12),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: accent.withValues(alpha: selected ? 0.45 : 0.18)),
                  ),
                  child: Icon(icon, size: 22, color: accent),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Glass.text(context),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Glass.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: selected ? 1 : 0.24,
                  child: Icon(
                    selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                    color: selected ? accent : Glass.muted(context),
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
