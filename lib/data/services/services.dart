/// Data Services barrel for TradeLink's MVVM architecture.
/// Wraps external SDKs (Firebase Auth, Firestore sync, Supabase, SQLite, Biometrics).
library;

export '../../database/local_database_service.dart';
export '../../services/backend_coordinator.dart';
export '../../services/biometric_auth_service.dart';
export '../../services/csv_export.dart';
export '../../services/firebase_auth_service.dart';
export '../../services/supabase/supabase_backend.dart';
export '../../services/sync/firestore_trade_sync.dart';
export '../../services/sync/trade_sync.dart';
