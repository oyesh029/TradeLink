import '../core/mvvm/base_view_model.dart';
import '../domain/models/models.dart';
import '../services/supabase/supabase_backend.dart';

/// MVVM ViewModel for Module 16 (`CustomsHsScreen`).
///
/// Queries live Supabase HS codes when ready and falls back cleanly to local
/// reference data provided by the caller.
class CustomsHsViewModel extends BaseViewModel {
  CustomsHsViewModel({SupabaseBackend? supabase})
      : _supabase = supabase ?? SupabaseBackend.instance;

  final SupabaseBackend _supabase;

  Future<List<HsCodeModel>> search(
    String query, {
    required List<HsCodeModel> Function(String) localFallback,
  }) async {
    if (!_supabase.isReady) {
      return localFallback(query);
    }
    setBusy(true);
    setError(null);
    try {
      return await _supabase.searchHsCodes(query);
    } catch (_) {
      return localFallback(query);
    } finally {
      setBusy(false);
    }
  }
}
