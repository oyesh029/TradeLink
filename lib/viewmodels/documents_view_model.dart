import 'dart:typed_data';

import '../core/mvvm/base_view_model.dart';
import '../core/security/security_service.dart';
import '../services/supabase/supabase_backend.dart';

/// MVVM ViewModel for Module 15 (`DocumentsScreen`).
///
/// Decouples Supabase Storage upload/delete/signed-URL operations from the UI.
class DocumentsViewModel extends BaseViewModel {
  DocumentsViewModel({SupabaseBackend? supabase})
      : _supabase = supabase ?? SupabaseBackend.instance;

  final SupabaseBackend _supabase;

  bool canUpload(String? cloudUserId) =>
      _supabase.isReady && cloudUserId != null;

  Future<String> uploadDocument({
    required String ownerUid,
    required String fileName,
    required Uint8List bytes,
  }) {
    return _supabase.uploadDocument(
      ownerUid: ownerUid,
      fileName: fileName,
      bytes: bytes,
    );
  }

  void deleteStoredFile(String? storagePath) {
    if (storagePath == null) return;
    _supabase.deleteDocumentFile(storagePath).ignore();
  }

  /// Fetches a short-lived HTTPS signed URL and verifies URL safety (CWE-601).
  Future<String> getSafeSignedUrl(String storagePath) async {
    final url = await _supabase.signedUrl(storagePath);
    if (!SecurityService.isSafeHttpsUrl(url)) {
      throw const SupabaseUnavailable('Blocked unsafe document URL');
    }
    return url;
  }
}
