
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/app_config.dart';
import '../../core/api/pagination.dart';
import '../../core/api/resilient_api_client.dart';
import '../../core/performance/response_cache.dart';
import '../../core/security/security_service.dart';
import '../../models/trade_codecs.dart';
import '../../models/trade_models.dart';
import '../firebase_auth_service.dart';
import '../sync/trade_sync.dart';

/// Supabase (PostgreSQL + Storage) half of the TradeLink backend.
///
/// Firebase Auth stays the single identity provider: Supabase is configured
/// with Firebase as a *third-party auth* provider, so the Firebase ID token
/// is sent with every request and Postgres Row Level Security checks
/// `auth.jwt() ->> 'sub'` (the Firebase UID). Responsibilities:
///  * **Storage** – private bucket for trade document files (PDF, images).
///  * **audit_events** – append-only compliance trail of every change.
///  * **fx_rates / hs_codes** – shared reference data served from Postgres.
class SupabaseBackend extends ChangeNotifier {
  SupabaseBackend._();
  static final SupabaseBackend instance = SupabaseBackend._();

  bool _ready = false;
  String? lastError;

  final TtlCache<String, List<CurrencyRateModel>> _fxCache =
      TtlCache(maxEntries: 8, defaultTtl: const Duration(minutes: 5));
  final TtlCache<String, List<HsCodeModel>> _hsCache =
      TtlCache(maxEntries: 64, defaultTtl: const Duration(minutes: 15));
  final ResilientApiClient _apiClient = ResilientApiClient(
    name: 'supabase',
    defaultTimeout: const Duration(seconds: 8),
    uploadTimeout: const Duration(seconds: 30),
  );

  bool get isReady => _ready;
  bool get isConfigured => AppConfig.supabaseConfigured;
  ResilientApiClient get apiClient => _apiClient;
  double get fxCacheHitRatio => _fxCache.hitRatio;

  void clearCaches() {
    _fxCache.clear();
    _hsCache.clear();
  }

  SupabaseClient get _client => Supabase.instance.client;

  Future<void> initialize() async {
    if (!isConfigured || _ready) return;
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabasePublishableKey,
        accessToken: () async {
          if (!FirebaseAuthService.instance.isFirebaseReady) return null;
          return FirebaseAuth.instance.currentUser?.getIdToken();
        },
      );
      _ready = true;
      lastError = null;
    } catch (e) {
      lastError = '$e';
      debugPrint('TradeLink Supabase init warning: $e');
    }
    notifyListeners();
  }

  void _requireReady() {
    if (!_ready) {
      throw const SupabaseUnavailable(
        'Supabase is not configured for this build. Add SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY.',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Audit trail
  // ---------------------------------------------------------------------------

  Future<void> logEvent({
    required String ownerUid,
    required String action,
    required String collection,
    String? recordId,
    Json payload = const {},
  }) async {
    if (!_ready) return;
    await _client.from('audit_events').insert({
      'owner_uid': ownerUid,
      'action': action,
      'collection': collection,
      'record_id': recordId,
      'payload': payload,
    });
  }

  /// Most recent audit events of the signed-in user (newest first).
  Future<List<Json>> recentEvents({int limit = 30}) async {
    final page = await recentEventsPaginated(PageRequest(pageSize: limit.clamp(1, 200)));
    return page.items;
  }

  /// Paginated audit events using PostgREST range bounds + exact count.
  Future<PageResult<Json>> recentEventsPaginated(PageRequest request) async {
    _requireReady();
    return _apiClient.execute(
      operation: 'recentEventsPaginated',
      call: (_) async {
        final from = request.offset;
        final to = from + request.pageSize - 1;
        final rows = await _client
            .from('audit_events')
            .select('id, action, collection, record_id, created_at')
            .order('created_at', ascending: false)
            .range(from, to);
        final items = List<Json>.from(rows);
        return PageResult<Json>(
          items: items,
          hasMore: items.length == request.pageSize,
          nextCursor: items.length == request.pageSize ? '${from + items.length}' : null,
          offset: from,
          pageSize: request.pageSize,
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Document storage
  // ---------------------------------------------------------------------------

  static const int maxDocumentBytes = 10 * 1024 * 1024;
  static const Set<String> allowedDocumentExtensions = {
    'pdf', 'png', 'jpg', 'jpeg', 'webp', 'doc', 'docx', 'xls', 'xlsx',
  };

  /// Uploads [bytes] to `trade-documents/{uid}/...` and returns the object path.
  Future<String> uploadDocument({
    required String ownerUid,
    required String fileName,
    required Uint8List bytes,
  }) async {
    _requireReady();
    if (!SecurityService.isSafePathSegment(ownerUid)) {
      throw const SupabaseUnavailable('Invalid user storage path.');
    }
    if (bytes.isEmpty || bytes.length > maxDocumentBytes) {
      throw const SupabaseUnavailable('Document must be between 1 byte and 10 MB.');
    }
    final baseName = fileName.split(RegExp(r'[/\\]')).last;
    final ext = baseName.contains('.') ? baseName.split('.').last.toLowerCase() : '';
    if (!allowedDocumentExtensions.contains(ext)) {
      throw const SupabaseUnavailable(
        'Unsupported file type. Allowed: PDF, PNG, JPG, DOC, DOCX, XLS, XLSX.',
      );
    }
    if (!SecurityService.matchesFileMagicBytes(ext, bytes)) {
      throw const SupabaseUnavailable(
        'File contents do not match the declared file type.',
      );
    }
    final safe = baseName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path = '$ownerUid/${DateTime.now().millisecondsSinceEpoch}_$safe';
    await _client.storage.from(AppConfig.documentsBucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentTypeFor(baseName), upsert: false),
        );
    return path;
  }

  /// Short-lived (10 min) signed HTTPS link for viewing a private document.
  Future<String> signedUrl(String path) async {
    _requireReady();
    if (!SecurityService.isSafeStorageObjectPath(path)) {
      throw const SupabaseUnavailable('Invalid document path.');
    }
    final url = await _client.storage.from(AppConfig.documentsBucket).createSignedUrl(path, 600);
    if (!SecurityService.isSafeHttpsUrl(url)) {
      throw const SupabaseUnavailable('Refused non-HTTPS document link.');
    }
    return url;
  }

  Future<void> deleteDocumentFile(String path) async {
    if (!_ready || !SecurityService.isSafeStorageObjectPath(path)) return;
    await _client.storage.from(AppConfig.documentsBucket).remove([path]);
  }

  /// Deletes every stored file and audit event of [ownerUid] (account deletion).
  Future<void> deleteUserData(String ownerUid) async {
    if (!_ready) return;
    if (!SecurityService.isSafePathSegment(ownerUid)) {
      throw const SupabaseUnavailable('Invalid user storage path.');
    }
    final bucket = _client.storage.from(AppConfig.documentsBucket);
    final files = await bucket.list(path: ownerUid);
    if (files.isNotEmpty) {
      final safePaths = [
        for (final f in files)
          if (SecurityService.isSafePathSegment(f.name)) '$ownerUid/${f.name}',
      ];
      if (safePaths.isNotEmpty) {
        await bucket.remove(safePaths);
      }
    }
    await _client.from('audit_events').delete().eq('owner_uid', ownerUid);
  }

  static String contentTypeFor(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    return switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'doc' => 'application/msword',
      'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls' => 'application/vnd.ms-excel',
      'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      _ => 'application/octet-stream',
    };
  }

  // ---------------------------------------------------------------------------
  // Reference data
  // ---------------------------------------------------------------------------

  Future<List<CurrencyRateModel>> fetchFxRates({bool forceRefresh = false}) async {
    _requireReady();
    if (forceRefresh) _fxCache.invalidate('all');
    return _fxCache.getOrLoad(
      'all',
      () => _apiClient.execute(
        operation: 'fetchFxRates',
        call: (_) async {
          final rows = await _client.from('fx_rates').select().order('code');
          return [
            for (final r in rows)
              CurrencyRateModel(
                code: '${r['code']}',
                name: '${r['name']}',
                rateToUsd: (r['rate_to_usd'] as num).toDouble(),
                dailyChangePct: (r['daily_change_pct'] as num? ?? 0).toDouble(),
                sparkline: [
                  for (final v in (r['sparkline'] as List? ?? const []))
                    (v as num).toDouble(),
                ],
              ),
          ];
        },
      ),
    );
  }

  /// Strict sanitizer preventing PostgREST filter/SQL metacharacter injection.
  static String sanitizeSearchQuery(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9.\s-]'), '');
    return cleaned.length > 64 ? cleaned.substring(0, 64) : cleaned;
  }

  Future<List<HsCodeModel>> searchHsCodes(String query) async {
    final page = await searchHsCodesPaginated(query, const PageRequest(pageSize: 25));
    return page.items;
  }

  Future<PageResult<HsCodeModel>> searchHsCodesPaginated(
    String query,
    PageRequest request,
  ) async {
    _requireReady();
    final q = sanitizeSearchQuery(query);
    final cacheKey = '$q|${request.offset}|${request.pageSize}';
    final cached = _hsCache.get(cacheKey);
    if (cached != null) {
      return PageResult<HsCodeModel>(
        items: cached,
        hasMore: cached.length == request.pageSize,
        nextCursor: cached.length == request.pageSize
            ? '${request.offset + cached.length}'
            : null,
        offset: request.offset,
        pageSize: request.pageSize,
      );
    }

    final items = await _apiClient.execute(
      operation: 'searchHsCodes',
      call: (_) async {
        var req = _client.from('hs_codes').select();
        if (q.isNotEmpty) {
          req = req.or('hs_code.ilike.$q%,description.ilike.%$q%');
        }
        final rows = await req
            .order('hs_code')
            .range(request.offset, request.offset + request.pageSize - 1);
        return [for (final r in rows) hsFromRow(r)];
      },
    );

    _hsCache.set(cacheKey, items);
    return PageResult<HsCodeModel>(
      items: items,
      hasMore: items.length == request.pageSize,
      nextCursor: items.length == request.pageSize
          ? '${request.offset + items.length}'
          : null,
      offset: request.offset,
      pageSize: request.pageSize,
    );
  }

  static HsCodeModel hsFromRow(Map<String, dynamic> r) => HsCodeModel(
        hsCode: '${r['hs_code']}',
        description: '${r['description']}',
        customsDutyPct: (r['customs_duty_pct'] as num? ?? 0).toDouble(),
        salesTaxPct: (r['sales_tax_pct'] as num? ?? 0).toDouble(),
        additionalDutyPct: (r['additional_duty_pct'] as num? ?? 0).toDouble(),
        withholdingTaxPct: (r['withholding_tax_pct'] as num? ?? 0).toDouble(),
      );

  /// Sync sink that appends an audit event for every change made in the app.
  TradeSyncSink auditSink(String ownerUid) => _SupabaseAuditSink(this, ownerUid);
}

class SupabaseUnavailable implements Exception {
  final String message;
  const SupabaseUnavailable(this.message);
  @override
  String toString() => message;
}

class _SupabaseAuditSink implements TradeSyncSink {
  final SupabaseBackend backend;
  final String uid;
  _SupabaseAuditSink(this.backend, this.uid);

  // Audit failures must never block the user's action.
  Future<void> _safe(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      debugPrint('TradeLink audit warning: $e');
    }
  }

  @override
  Future<void> upsert(String collection, String id, Json data, {int? sortKey}) => _safe(() => backend.logEvent(
        ownerUid: uid,
        action: sortKey != null ? 'create' : 'update',
        collection: collection,
        recordId: id,
        payload: data,
      ));

  @override
  Future<void> remove(String collection, String id) =>
      _safe(() => backend.logEvent(ownerUid: uid, action: 'delete', collection: collection, recordId: id));

  @override
  Future<void> saveWorkspace(Json data) => _safe(() => backend.logEvent(
        ownerUid: uid,
        action: 'update',
        collection: TradeCollections.workspace,
        recordId: TradeCollections.workspaceStateDoc,
        payload: data,
      ));
}
