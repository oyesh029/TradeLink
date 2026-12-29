import 'security_service.dart';

/// A single immutable entry inside [AuditHashChain].
class AuditChainEntry {
  const AuditChainEntry({
    required this.index,
    required this.timestampIso,
    required this.actor,
    required this.event,
    required this.success,
    required this.prevHash,
    required this.entryHash,
  });

  final int index;
  final String timestampIso;
  final String actor;
  final String event;
  final bool success;
  final String prevHash;
  final String entryHash;

  AuditChainEntry copyWith({
    String? timestampIso,
    String? actor,
    String? event,
    bool? success,
    String? prevHash,
    String? entryHash,
  }) =>
      AuditChainEntry(
        index: index,
        timestampIso: timestampIso ?? this.timestampIso,
        actor: actor ?? this.actor,
        event: event ?? this.event,
        success: success ?? this.success,
        prevHash: prevHash ?? this.prevHash,
        entryHash: entryHash ?? this.entryHash,
      );
}

/// Tamper-evident SHA-256 hash chain for security & authentication audit logs.
///
/// Every appended event binds cryptographically to the previous event's hash.
/// Modifying, deleting, or reordering any historical entry breaks the chain
/// and causes [verifyIntegrity] to return `false`.
class AuditHashChain {
  static const String genesisHash =
      '0000000000000000000000000000000000000000000000000000000000000000';

  final List<AuditChainEntry> _entries = [];

  List<AuditChainEntry> get entries => List.unmodifiable(_entries);

  String get headHash => _entries.isEmpty ? genesisHash : _entries.last.entryHash;

  /// Appends a redacted security event and returns the sealed [AuditChainEntry].
  AuditChainEntry append({
    required String rawActor,
    required String event,
    required bool success,
    DateTime? timestamp,
  }) {
    final ts = (timestamp ?? DateTime.now().toUtc()).toIso8601String();
    final safeActor = SecurityService.redactIdentifier(rawActor);
    final safeEvent = SecurityService.sanitizePlainText(event, maxLength: 60);
    final prev = headHash;
    final hash = computeHash(
      index: _entries.length,
      timestampIso: ts,
      actor: safeActor,
      event: safeEvent,
      success: success,
      prevHash: prev,
    );
    final entry = AuditChainEntry(
      index: _entries.length,
      timestampIso: ts,
      actor: safeActor,
      event: safeEvent,
      success: success,
      prevHash: prev,
      entryHash: hash,
    );
    _entries.add(entry);
    return entry;
  }

  static String computeHash({
    required int index,
    required String timestampIso,
    required String actor,
    required String event,
    required bool success,
    required String prevHash,
  }) {
    return SecurityService.sha256Hex(
      '$index|$timestampIso|$actor|$event|${success ? 1 : 0}|$prevHash',
    );
  }

  /// Verifies the full cryptographic linkage from genesis to head.
  bool verifyIntegrity([List<AuditChainEntry>? candidate]) {
    final list = candidate ?? _entries;
    var expectedPrev = genesisHash;
    for (var i = 0; i < list.length; i++) {
      final e = list[i];
      if (e.index != i) return false;
      if (!SecurityService.constantTimeEquals(e.prevHash, expectedPrev)) {
        return false;
      }
      final recomputed = computeHash(
        index: e.index,
        timestampIso: e.timestampIso,
        actor: e.actor,
        event: e.event,
        success: e.success,
        prevHash: e.prevHash,
      );
      if (!SecurityService.constantTimeEquals(e.entryHash, recomputed)) {
        return false;
      }
      expectedPrev = e.entryHash;
    }
    return true;
  }

  void clear() => _entries.clear();
}
