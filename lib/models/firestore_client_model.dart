import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/client_validators.dart';
import 'trade_models.dart';

/// Supported trader roles for a client organization.
enum ClientRole {
  importer('Importer'),
  exporter('Exporter');

  final String label;
  const ClientRole(this.label);

  static ClientRole fromLabel(String? raw) {
    if ((raw ?? '').toLowerCase() == 'exporter') {
      return ClientRole.exporter;
    }
    return ClientRole.importer;
  }
}

/// Lifecycle status of a client organization.
enum ClientStatus {
  active('Active'),
  pending('Pending'),
  inactive('Inactive');

  final String label;
  const ClientStatus(this.label);

  static ClientStatus fromLabel(String? raw) {
    switch ((raw ?? '').toLowerCase()) {
      case 'pending':
        return ClientStatus.pending;
      case 'inactive':
        return ClientStatus.inactive;
      default:
        return ClientStatus.active;
    }
  }
}

/// Cloud Firestore model for a client/partner stored at:
/// `users/{uid}/clients/{clientId}`
///
/// Includes multiple distinct Firestore types:
/// - Strings (`companyName`, `contactPerson`, `email`, `phone`, `country`, `paymentTerms`)
/// - Numbers (`tradeVolumeUsd` [double], `totalDeals` [int], `rating` [double])
/// - Enums (`role`, `status`)
/// - Boolean (`isVerified`)
/// - Server Timestamps (`createdAt`, `updatedAt`)
class FirestoreClient {
  final String id;
  final String companyName;
  final String contactPerson;
  final String email;
  final String phone;
  final String country;
  final ClientRole role;
  final ClientStatus status;
  final double tradeVolumeUsd;
  final int totalDeals;
  final double rating;
  final bool isVerified;
  final String paymentTerms;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const FirestoreClient({
    this.id = '',
    required this.companyName,
    required this.contactPerson,
    required this.email,
    required this.phone,
    required this.country,
    required this.role,
    required this.status,
    required this.tradeVolumeUsd,
    required this.totalDeals,
    required this.rating,
    required this.isVerified,
    this.paymentTerms = 'LC at sight / 30 days',
    this.createdAt,
    this.updatedAt,
  });

  String get companyNameLower =>
      ClientValidators.normalizeCompanyName(companyName);

  String get phoneNormalized => ClientValidators.normalizePhone(phone);

  String get initials {
    final cleaned = companyName.trim();
    if (cleaned.isEmpty) return 'CL';
    if (cleaned.length == 1) return cleaned.toUpperCase();
    return cleaned.substring(0, 2).toUpperCase();
  }

  /// Serializes this record into a Firestore-compatible Map.
  /// When [useServerTimestamps] is true, writes `FieldValue.serverTimestamp()`
  /// for `createdAt` (on create) and `updatedAt`.
  Map<String, dynamic> toMap({
    bool isCreate = true,
    bool useServerTimestamps = true,
  }) {
    final map = <String, dynamic>{
      'companyName': companyName.trim(),
      'companyNameLower': companyNameLower,
      'contactPerson': contactPerson.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'phoneNormalized': phoneNormalized,
      'country': country.trim(),
      'role': role.label,
      'status': status.label,
      'tradeVolumeUsd': tradeVolumeUsd,
      'totalDeals': totalDeals,
      'rating': rating,
      'isVerified': isVerified,
      'paymentTerms': paymentTerms.trim(),
      'updatedAt': useServerTimestamps
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(updatedAt ?? DateTime.now()),
    };

    if (isCreate) {
      map['createdAt'] = useServerTimestamps
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt ?? DateTime.now());
    }

    return map;
  }

  /// Map used specifically for partial updates: preserves `createdAt`
  /// and refreshes `updatedAt` with a Firestore server timestamp.
  Map<String, dynamic> toUpdateMap() {
    return toMap(isCreate: false, useServerTimestamps: true);
  }

  /// Reconstructs a [FirestoreClient] from a plain Map (Firestore data or tests).
  factory FirestoreClient.fromMap(
    Map<String, dynamic> map, {
    String id = '',
  }) {
    return FirestoreClient(
      id: id,
      companyName: (map['companyName'] as String? ?? '').trim(),
      contactPerson: (map['contactPerson'] as String? ?? '').trim(),
      email: (map['email'] as String? ?? '').trim(),
      phone: (map['phone'] as String? ?? '').trim(),
      country: (map['country'] as String? ?? '').trim(),
      role: ClientRole.fromLabel(map['role'] as String?),
      status: ClientStatus.fromLabel(map['status'] as String?),
      tradeVolumeUsd: _parseDouble(map['tradeVolumeUsd'], fallback: 0.0),
      totalDeals: _parseInt(map['totalDeals'], fallback: 1),
      rating: _parseDouble(map['rating'], fallback: 4.5),
      isVerified: map['isVerified'] as bool? ?? false,
      paymentTerms:
          (map['paymentTerms'] as String? ?? 'LC at sight / 30 days').trim(),
      createdAt: _parseDateTime(map['createdAt']),
      updatedAt: _parseDateTime(map['updatedAt']),
    );
  }

  /// Convenience factory for a Firestore [DocumentSnapshot].
  factory FirestoreClient.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return FirestoreClient.fromMap(data, id: doc.id);
  }

  FirestoreClient copyWith({
    String? id,
    String? companyName,
    String? contactPerson,
    String? email,
    String? phone,
    String? country,
    ClientRole? role,
    ClientStatus? status,
    double? tradeVolumeUsd,
    int? totalDeals,
    double? rating,
    bool? isVerified,
    String? paymentTerms,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return FirestoreClient(
      id: id ?? this.id,
      companyName: companyName ?? this.companyName,
      contactPerson: contactPerson ?? this.contactPerson,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      country: country ?? this.country,
      role: role ?? this.role,
      status: status ?? this.status,
      tradeVolumeUsd: tradeVolumeUsd ?? this.tradeVolumeUsd,
      totalDeals: totalDeals ?? this.totalDeals,
      rating: rating ?? this.rating,
      isVerified: isVerified ?? this.isVerified,
      paymentTerms: paymentTerms ?? this.paymentTerms,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Converts to the legacy [ClientModel] so existing TradeLink screens
  /// (such as [ClientProfileScreen]) interoperate seamlessly.
  ClientModel toClientModel() {
    final countryLetters =
        country.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
    final countryCode = countryLetters.length >= 2
        ? countryLetters.substring(0, 2)
        : 'GL';
    return ClientModel(
      clientId: id,
      companyName: companyName,
      country: country,
      countryCode: countryCode,
      role: role.label,
      status: status.label,
      contactPerson: contactPerson,
      email: email,
      phone: phone,
      tradeLicense: isVerified ? 'KYC-VERIFIED' : 'PENDING-KYC',
      paymentTerms: paymentTerms,
      totalDeals: totalDeals,
      tradeVolumeUsd: tradeVolumeUsd,
      rating: rating,
      notes: [
        if (isVerified) 'Verified partner synced with Cloud Firestore.',
        'Payment Terms: $paymentTerms',
      ],
    );
  }

  static double _parseDouble(dynamic raw, {required double fallback}) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw) ?? fallback;
    return fallback;
  }

  static int _parseInt(dynamic raw, {required int fallback}) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw) ?? fallback;
    return fallback;
  }

  static DateTime? _parseDateTime(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }
}
