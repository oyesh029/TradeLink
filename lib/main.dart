import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/security/session_manager.dart';
import 'firebase_options.dart';
import 'services/backend_coordinator.dart';
import 'services/biometric_auth_service.dart';
import 'services/firebase_auth_service.dart';
import 'services/supabase/supabase_backend.dart';
import 'screens/access/01_splash_screen.dart';
import 'screens/access/02_account_type_screen.dart';
import 'state/trade_state.dart';
import 'theme/app_theme.dart';
import 'widgets/glass/glass.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('TradeLink Firebase init warning: $e');
  }
  // Supabase is optional: enabled when SUPABASE_URL / key are provided.
  await SupabaseBackend.instance.initialize();

  // Never let an unexpected error kill the app silently in production.
  // In release mode, log only the error type so no PII/tokens leak (CWE-532).
  FlutterError.onError = (details) {
    if (kReleaseMode) {
      debugPrint('TradeLink error: ${details.exception.runtimeType}');
    } else {
      FlutterError.presentError(details);
    }
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    if (kReleaseMode) {
      debugPrint('TradeLink uncaught error: ${error.runtimeType}');
    } else {
      debugPrint('TradeLink uncaught error: $error');
    }
    return true;
  };
  // True edge-to-edge display on Android phones (renders behind gesture pill & cutout).
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  runApp(const TradeLinkApp());
}

class TradeLinkApp extends StatefulWidget {
  const TradeLinkApp({super.key});

  @override
  State<TradeLinkApp> createState() => _TradeLinkAppState();
}

class _TradeLinkAppState extends State<TradeLinkApp> with WidgetsBindingObserver {
  final TradeState _tradeState = TradeState();
  final SessionManager _sessionManager = SessionManager.instance;
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_tradeState.initDatabase());
    BackendCoordinator.instance.start(_tradeState);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sessionManager.checkTimeout();
    } else if (state == AppLifecycleState.paused) {
      _sessionManager.recordActivity();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tradeState.dispose();
    super.dispose();
  }

  Future<void> _unlockWithBiometrics() async {
    final result = await BiometricAuthService.instance.authenticate(
      reason: 'Verify your identity to unlock your TradeLink session',
    );
    if (result.success) {
      _sessionManager.unlock();
    }
  }

  Future<void> _signOutFromLock() async {
    await FirebaseAuthService.instance.signOut();
    _sessionManager.endSession();
    _tradeState.logout();
    _navKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AccountTypeScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return TradeStateInherited(
      notifier: _tradeState,
      child: AnimatedBuilder(
        animation: Listenable.merge([_tradeState, _sessionManager]),
        builder: (context, _) {
          return Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => _sessionManager.recordActivity(),
            child: MaterialApp(
              navigatorKey: _navKey,
              title: 'TradeLink | Import Export Commission Agent Platform',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: _tradeState.currentUser.darkMode ? ThemeMode.dark : ThemeMode.light,
              // Shared glass canvas behind every route (custom PageRouteBuilder
              // routes rely on it; MaterialPageRoutes also paint their own).
              builder: (context, child) {
                final isDark = _tradeState.currentUser.darkMode;
                final overlay = SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
                  statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
                  systemNavigationBarColor: Colors.transparent,
                  systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
                  systemNavigationBarContrastEnforced: false,
                );
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: overlay,
                  child: GlassBackground(
                    child: Stack(
                      children: [
                        child ?? const SizedBox.shrink(),
                        if (_sessionManager.isLocked)
                          _SessionLockOverlay(
                            onBiometricUnlock: _unlockWithBiometrics,
                            onSignInAgain: _signOutFromLock,
                          ),
                      ],
                    ),
                  ),
                );
              },
              home: const SplashScreen(),
            ),
          );
        },
      ),
    );
  }
}

class _SessionLockOverlay extends StatelessWidget {
  const _SessionLockOverlay({
    required this.onBiometricUnlock,
    required this.onSignInAgain,
  });

  final VoidCallback onBiometricUnlock;
  final VoidCallback onSignInAgain;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.85),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: GlassCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 40),
                  const SizedBox(height: 12),
                  const Text(
                    'Session Locked',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your TradeLink session was locked after inactivity to protect your trade data.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 20),
                  GlassButton(
                    label: 'Unlock with Biometrics',
                    icon: Icons.fingerprint_rounded,
                    onPressed: onBiometricUnlock,
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: onSignInAgain,
                    child: const Text('Sign in with password'),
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
