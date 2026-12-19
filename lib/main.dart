import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'firebase_options.dart';
import 'services/backend_coordinator.dart';
import 'services/supabase/supabase_backend.dart';
import 'screens/access/01_splash_screen.dart';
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
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    if (kReleaseMode) debugPrint('TradeLink error: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('TradeLink uncaught error: $error');
    return true;
  };
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const TradeLinkApp());
}

class TradeLinkApp extends StatefulWidget {
  const TradeLinkApp({super.key});

  @override
  State<TradeLinkApp> createState() => _TradeLinkAppState();
}

class _TradeLinkAppState extends State<TradeLinkApp> {
  final TradeState _tradeState = TradeState();

  @override
  void initState() {
    super.initState();
    unawaited(_tradeState.initDatabase());
    BackendCoordinator.instance.start(_tradeState);
  }

  @override
  void dispose() {
    _tradeState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TradeStateInherited(
      notifier: _tradeState,
      child: AnimatedBuilder(
        animation: _tradeState,
        builder: (context, _) {
          return MaterialApp(
            title: 'TradeLink | Import Export Commission Agent Platform',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: _tradeState.currentUser.darkMode ? ThemeMode.dark : ThemeMode.light,
            // Shared glass canvas behind every route (custom PageRouteBuilder
            // routes rely on it; MaterialPageRoutes also paint their own).
            builder: (context, child) => GlassBackground(child: child ?? const SizedBox.shrink()),
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}
