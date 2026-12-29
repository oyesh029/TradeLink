import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/firestore_client_model.dart';
import '../models/trade_models.dart';
import '../state/trade_state.dart';
import '../utils/client_validators.dart';
import 'client_firestore_repository.dart';
import 'user_collection_repository.dart';

/// Clients kept on this device (SQLite through [TradeState]). Same contract
/// and the same duplicate rules as the Cloud Firestore repository, so the
/// Clients module works without a cloud account or connection.
class LocalClientRepository implements ClientRepository {
  final TradeState state;

  LocalClientRepository(this.state);

  static bool _verified(ClientModel c) {
    final license = c.tradeLicense.toUpperCase();
    if (license.contains('PENDING')) return false;
    return license.contains('VERIFIED') || c.status == 'Active';
  }

  static FirestoreClient toRecord(ClientModel c) => FirestoreClient(
        id: c.clientId,
        companyName: c.companyName,
        contactPerson: c.contactPerson,
        email: c.email,
        phone: c.phone,
        country: c.country,
        role: ClientRole.fromLabel(c.role),
        status: ClientStatus.fromLabel(c.status),
        tradeVolumeUsd: c.tradeVolumeUsd,
        totalDeals: c.totalDeals,
        rating: c.rating,
        isVerified: _verified(c),
        paymentTerms: c.paymentTerms,
      );

  /// Builds the stored model, keeping the licence and notes of [previous].
  static ClientModel toModel(FirestoreClient r, {ClientModel? previous}) {
    final base = r.toClientModel();
    final keepLicense = previous != null && _verified(previous) == r.isVerified;
    return ClientModel(
      clientId: r.id,
      companyName: r.companyName.trim(),
      country: r.country.trim(),
      countryCode: base.countryCode,
      role: r.role.label,
      status: r.status.label,
      contactPerson: r.contactPerson.trim(),
      email: r.email.trim(),
      phone: r.phone.trim(),
      tradeLicense: keepLicense ? previous.tradeLicense : base.tradeLicense,
      paymentTerms: r.paymentTerms.trim(),
      totalDeals: r.totalDeals,
      tradeVolumeUsd: r.tradeVolumeUsd,
      rating: r.rating,
      notes: previous?.notes ?? ['Payment Terms: ${r.paymentTerms.trim()}'],
    );
  }

  List<FirestoreClient> _records() => state.clients.map(toRecord).toList(growable: false);

  @override
  Stream<List<FirestoreClient>> watchClients(String uid) {
    return Stream<List<FirestoreClient>>.multi((listener) {
      void emit() => listener.add(_records());
      emit();
      state.addListener(emit);
      listener.onCancel = () => state.removeListener(emit);
    });
  }

  void _ensureNoDuplicate(FirestoreClient client, {String? excludeId}) {
    for (final other in state.clients) {
      if (other.clientId == excludeId) continue;
      if (ClientValidators.normalizeCompanyName(other.companyName) == client.companyNameLower) {
        throw const ClientRepositoryException(
          'A client with this company name already exists. Duplicate company names are not allowed.',
          code: 'duplicate-company',
        );
      }
      if (ClientValidators.normalizePhone(other.phone) == client.phoneNormalized) {
        throw const ClientRepositoryException(
          'A client with this phone number already exists. Duplicate phone numbers are not allowed.',
          code: 'duplicate-phone',
        );
      }
    }
  }

  @override
  Future<FirestoreClient> createClient(String uid, FirestoreClient client) async {
    _ensureNoDuplicate(client);
    final now = DateTime.now();
    final saved = client.copyWith(id: 'cli-${now.microsecondsSinceEpoch}', createdAt: now, updatedAt: now);
    await state.addClient(toModel(saved));
    return saved;
  }

  @override
  Future<void> updateClient(String uid, FirestoreClient client) async {
    final previous = state.clients.where((c) => c.clientId == client.id).firstOrNull;
    if (previous == null) {
      throw const ClientRepositoryException(
        'This client record no longer exists. It may have been deleted.',
        code: 'not-found',
      );
    }
    _ensureNoDuplicate(client, excludeId: client.id);
    await state.updateClient(toModel(client, previous: previous));
  }

  @override
  Future<void> deleteClient(String uid, String clientId) => state.removeClient(clientId);
}

/// Cloud first, device second (see [FallbackUserCollection]): uses Cloud
/// Firestore, and switches to [LocalClientRepository] as soon as the cloud
/// refuses or cannot be reached.
class FallbackClientRepository implements ClientRepository {
  final ClientRepository primary;
  final ClientRepository fallback;
  final ValueNotifier<String?> offlineReason = ValueNotifier<String?>(null);

  FallbackClientRepository({required this.primary, required this.fallback});

  bool get isOffline => offlineReason.value != null;

  /// The account the device switch applies to: signing in to another
  /// account (or out of the device mode) tries the cloud again.
  String? _offlineFor;

  void _goOffline(String uid, String reason) {
    if (_offlineFor != uid) {
      _offlineFor = uid;
      offlineReason.value = reason;
    } else {
      offlineReason.value ??= reason;
    }
  }

  void retryCloud() {
    _offlineFor = null;
    offlineReason.value = null;
  }

  bool _useDevice(String uid) {
    if (uid == localUserId) {
      _goOffline(uid, 'You are not signed in to a cloud account.');
      return true;
    }
    if (_offlineFor != null && _offlineFor != uid) retryCloud();
    return isOffline;
  }

  @override
  Stream<List<FirestoreClient>> watchClients(String uid) {
    if (_useDevice(uid)) return fallback.watchClients(uid);
    return Stream<List<FirestoreClient>>.multi((listener) {
      StreamSubscription<List<FirestoreClient>>? sub;
      var cancelled = false;
      sub = primary.watchClients(uid).listen(
        (data) {
          if (!cancelled) listener.add(data);
        },
        onError: (Object e) {
          if (cancelled) return;
          sub?.cancel();
          _goOffline(uid, ClientFirestoreRepository.mapFirestoreError(e));
          sub = fallback.watchClients(uid).listen(
            (data) {
              if (!cancelled) listener.add(data);
            },
            onError: (Object err) {
              if (!cancelled) listener.addError(err);
            },
          );
        },
      );
      listener.onCancel = () {
        cancelled = true;
        sub?.cancel();
      };
    });
  }

  Future<R> _write<R>(String uid, Future<R> Function(ClientRepository repo) op) async {
    if (_useDevice(uid)) return op(fallback);
    try {
      return await op(primary);
    } on ClientRepositoryException catch (e) {
      if (!cloudUnavailableCodes.contains(e.code)) rethrow;
      _goOffline(uid, e.message);
      return op(fallback);
    }
  }

  @override
  Future<FirestoreClient> createClient(String uid, FirestoreClient client) =>
      _write(uid, (r) => r.createClient(uid, client));

  @override
  Future<void> updateClient(String uid, FirestoreClient client) => _write(uid, (r) => r.updateClient(uid, client));

  @override
  Future<void> deleteClient(String uid, String clientId) => _write(uid, (r) => r.deleteClient(uid, clientId));
}
