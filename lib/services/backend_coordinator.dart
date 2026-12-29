import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../state/trade_state.dart';
import 'api/tradelink_api_client.dart';
import 'firebase_auth_service.dart';
import 'supabase/supabase_backend.dart';
import 'sync/firestore_trade_sync.dart';
import 'sync/trade_sync.dart';
import 'trade_repositories.dart';

/// Connects the in-memory [TradeState] to the live backends.
///
/// * Signed in with Firebase → the user's Firestore workspace is attached and
///   streamed in real time; every change is also written to the Supabase audit
///   trail when Supabase is configured.
/// * Signed out / offline login → the bundled demo workspace is used and
///   nothing leaves the device.
class BackendCoordinator extends ChangeNotifier {
  BackendCoordinator._();
  static final BackendCoordinator instance = BackendCoordinator._();

  TradeState? _state;
  FirestoreTradeSync? _firestore;
  StreamSubscription<User?>? _authSub;

  bool get firebaseReady => FirebaseAuthService.instance.isFirebaseReady;
  bool get supabaseReady => SupabaseBackend.instance.isReady;
  bool get supabaseConfigured => SupabaseBackend.instance.isConfigured;
  bool get cloudAttached => _firestore != null;
  String? get uid => _firestore?.uid;

  /// Call once after Firebase / Supabase initialisation.
  void start(TradeState state) {
    _state = state;
    if (supabaseReady) unawaited(refreshReferenceData());
    if (!firebaseReady) return;
    _authSub ??= FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) {
        _detach();
      } else if (_firestore?.uid != user.uid) {
        _attach(user.uid);
      }
    });
  }

  void _attach(String uid) {
    final state = _state;
    if (state == null) return;
    _firestore?.stop();
    final firestore = FirestoreTradeSync(db: FirebaseFirestore.instance, uid: uid);
    _firestore = firestore;
    state.attachSync(
      CompositeSyncSink([
        firestore,
        if (supabaseReady) SupabaseBackend.instance.auditSink(uid),
      ]),
      uid: uid,
    );
    firestore.start(state);
    notifyListeners();
  }

  void _detach() {
    _firestore?.stop();
    _firestore = null;
    _state?.detachSync();
    notifyListeners();
  }

  /// Pulls FX rates and HS tariff codes from Supabase Postgres or the pure-Dart
  /// TradeLink API gateway (falls back cleanly to bundled offline data).
  Future<void> refreshReferenceData() async {
    final state = _state;
    if (state == null) return;
    if (supabaseReady) {
      try {
        final rates = await SupabaseBackend.instance.fetchFxRates();
        if (rates.isNotEmpty) state.setCurrencyRates(rates);
      } catch (e) {
        debugPrint('TradeLink: FX rates unavailable, using bundled rates ($e)');
      }
      try {
        final codes = await SupabaseBackend.instance.searchHsCodes('');
        if (codes.isNotEmpty) state.setHsCatalog(codes);
      } catch (e) {
        debugPrint('TradeLink: HS codes unavailable, using bundled catalogue ($e)');
      }
      return;
    }
    if (TradeLinkApiClient.instance.lastHealth?.online == true) {
      await syncFromDartBackend();
    }
  }

  /// Fetches live FX rates and HS tariff catalog directly from `bin/tradelink_server.dart`.
  Future<({bool ok, int fxCount, int hsCount, String message})> syncFromDartBackend() async {
    final state = _state;
    if (state == null) return (ok: false, fxCount: 0, hsCount: 0, message: 'App state not initialized.');
    try {
      final api = TradeLinkApiClient.instance;
      final rates = await api.fetchFxRates();
      final codes = await api.searchHsCodes('');
      if (rates.isNotEmpty) state.setCurrencyRates(rates);
      if (codes.isNotEmpty) state.setHsCatalog(codes);
      return (
        ok: true,
        fxCount: rates.length,
        hsCount: codes.length,
        message: 'Synced ${rates.length} FX rates & ${codes.length} HS codes',
      );
    } catch (e) {
      return (ok: false, fxCount: 0, hsCount: 0, message: 'Sync failed: $e');
    }
  }

  /// Fills an empty cloud workspace with the sample trade data.
  Future<void> loadSampleWorkspace() async {
    final firestore = _requireCloud();
    final demo = TradeState();
    await firestore.seed(demo.exportWorkspace(), demo.workspaceJson());
  }

  /// Deletes all trade records of the signed-in user (keeps the account).
  Future<void> clearWorkspace() async {
    await _requireCloud().clearWorkspace();
  }

  /// Permanently deletes the account: Firestore data, Supabase files and
  /// audit events, then the Firebase Auth user (Play Store requirement).
  Future<void> deleteAccount() async {
    final firestore = _requireCloud();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Not signed in.');
    await SupabaseBackend.instance.deleteUserData(user.uid);
    await firestore.clearWorkspace(extraCollections: const ['clients', 'suppliers', 'tasks']);
    await firestore.deleteProfile();
    await user.delete();
    TradeRepositories.reset();
  }

  FirestoreTradeSync _requireCloud() {
    final f = _firestore;
    if (f == null) {
      throw StateError('Sign in with a cloud account to use this feature.');
    }
    return f;
  }

  @visibleForTesting
  Future<void> disposeForTest() async {
    await _authSub?.cancel();
    _authSub = null;
    await _firestore?.stop();
    _firestore = null;
    _state = null;
  }
}
