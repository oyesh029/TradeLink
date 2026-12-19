import '../services/user_collection_repository.dart';
import 'trade_models.dart';

/// Supplier stored at `users/{uid}/suppliers/{id}`.
class SupplierRecord implements UserRecord {
  static const badges = ['STANDARD', 'VERIFIED', 'GOLD'];
  static const categories = ['Electronics', 'Textiles', 'Food', 'Steel', 'Other'];

  @override
  final String id;
  @override
  final DateTime? createdAt;
  final String companyName;
  final String country;
  final String city;
  final String category;
  final String badge;
  final double rating;
  final String mainProducts;
  final double minOrderValue;
  final int leadTimeDays;

  const SupplierRecord({
    this.id = '',
    this.createdAt,
    required this.companyName,
    required this.country,
    required this.city,
    required this.category,
    this.badge = 'STANDARD',
    this.rating = 4.0,
    this.mainProducts = '',
    this.minOrderValue = 0,
    this.leadTimeDays = 14,
  });

  factory SupplierRecord.fromFirestore(String id, Map<String, dynamic> data) => SupplierRecord(
        id: id,
        createdAt: readTimestamp(data['createdAt']),
        companyName: (data['companyName'] ?? '') as String,
        country: (data['country'] ?? '') as String,
        city: (data['city'] ?? '') as String,
        category: (data['category'] ?? 'Other') as String,
        badge: (data['badge'] ?? 'STANDARD') as String,
        rating: (data['rating'] as num?)?.toDouble() ?? 4.0,
        mainProducts: (data['mainProducts'] ?? '') as String,
        minOrderValue: (data['minOrderValue'] as num?)?.toDouble() ?? 0,
        leadTimeDays: (data['leadTimeDays'] as num?)?.toInt() ?? 14,
      );

  factory SupplierRecord.fromModel(SupplierModel m) => SupplierRecord(
        companyName: m.companyName,
        country: m.country,
        city: m.city,
        category: categories.contains(m.category) ? m.category : 'Other',
        badge: badges.contains(m.badge) ? m.badge : 'STANDARD',
        rating: m.rating.clamp(1, 5).toDouble(),
        mainProducts: m.mainProducts,
        minOrderValue: m.minOrderValue,
        leadTimeDays: m.leadTimeDays,
      );

  @override
  Map<String, dynamic> toFirestore() => {
        'companyName': companyName,
        'companyNameLower': companyName.toLowerCase(),
        'country': country,
        'city': city,
        'category': category,
        'badge': badge,
        'rating': rating,
        'mainProducts': mainProducts,
        'minOrderValue': minOrderValue,
        'leadTimeDays': leadTimeDays,
      };

  SupplierRecord copyWith({String? badge, double? rating}) => SupplierRecord(
        id: id,
        createdAt: createdAt,
        companyName: companyName,
        country: country,
        city: city,
        category: category,
        badge: badge ?? this.badge,
        rating: rating ?? this.rating,
        mainProducts: mainProducts,
        minOrderValue: minOrderValue,
        leadTimeDays: leadTimeDays,
      );

  /// Field rules shared by the form and mirrored in firestore.rules.
  static String? validateName(String? v) {
    final t = v?.trim() ?? '';
    if (t.length < 2) return 'Enter at least 2 characters.';
    if (t.length > 60) return 'Keep it under 60 characters.';
    return null;
  }

  static String? validateLeadTime(String? v) {
    final n = int.tryParse(v?.trim() ?? '');
    if (n == null || n < 1 || n > 365) return 'Enter 1–365 days.';
    return null;
  }

  static String? validateMinOrder(String? v) {
    final n = double.tryParse(v?.trim() ?? '');
    if (n == null || n < 0 || n > 100000000) return 'Enter a valid amount.';
    return null;
  }
}

/// To-do stored at `users/{uid}/tasks/{id}`.
class TaskRecord implements UserRecord {
  static const priorities = ['Normal', 'High', 'Urgent'];

  @override
  final String id;
  @override
  final DateTime? createdAt;
  final String title;
  final String dueText;
  final String priority;
  final bool isDone;

  const TaskRecord({
    this.id = '',
    this.createdAt,
    required this.title,
    this.dueText = '',
    this.priority = 'Normal',
    this.isDone = false,
  });

  factory TaskRecord.fromFirestore(String id, Map<String, dynamic> data) => TaskRecord(
        id: id,
        createdAt: readTimestamp(data['createdAt']),
        title: (data['title'] ?? '') as String,
        dueText: (data['dueText'] ?? '') as String,
        priority: (data['priority'] ?? 'Normal') as String,
        isDone: (data['isDone'] ?? false) as bool,
      );

  factory TaskRecord.fromModel(TaskItemModel m) => TaskRecord(
        title: m.title,
        dueText: m.scheduledTime,
        priority: priorities.contains(m.priority) ? m.priority : 'Normal',
        isDone: m.isDone,
      );

  @override
  Map<String, dynamic> toFirestore() => {
        'title': title,
        'dueText': dueText,
        'priority': priority,
        'isDone': isDone,
      };

  TaskRecord toggled() => TaskRecord(
        id: id,
        createdAt: createdAt,
        title: title,
        dueText: dueText,
        priority: priority,
        isDone: !isDone,
      );

  static String? validateTitle(String? v) {
    final t = v?.trim() ?? '';
    if (t.length < 2) return 'Enter at least 2 characters.';
    if (t.length > 120) return 'Keep it under 120 characters.';
    return null;
  }
}
