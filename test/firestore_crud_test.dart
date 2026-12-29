import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/models/firestore_client_model.dart';
import 'package:tradelink/screens/core/05_client_management_screen.dart';
import 'package:tradelink/screens/core/client_form_screen.dart';
import 'package:tradelink/services/client_firestore_repository.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/utils/client_validators.dart';

/// In-memory fake implementation of [ClientRepository] for verifying real-time
/// CRUD, duplicate detection, per-user isolation, and error handling without
/// requiring live network access during `flutter test`.
class FakeClientRepository implements ClientRepository {
  final Map<String, List<FirestoreClient>> _store = {};
  final Map<String, StreamController<List<FirestoreClient>>> _controllers = {};
  bool simulatePermissionError = false;
  bool simulateOfflineError = false;
  int _idCounter = 1;

  StreamController<List<FirestoreClient>> _controllerFor(String uid) {
    return _controllers.putIfAbsent(
      uid,
      () => StreamController<List<FirestoreClient>>.broadcast(),
    );
  }

  void _emit(String uid) {
    final items = List<FirestoreClient>.from(_store[uid] ?? []);
    items.sort((a, b) {
      final aTime = a.createdAt ?? DateTime.now();
      final bTime = b.createdAt ?? DateTime.now();
      return bTime.compareTo(aTime);
    });
    _controllerFor(uid).add(items);
  }

  @override
  Stream<List<FirestoreClient>> watchClients(String uid) async* {
    if (simulatePermissionError) {
      throw const ClientRepositoryException(
        'Permission denied. You can only access your own records.',
        code: 'permission-denied',
      );
    }
    if (simulateOfflineError) {
      throw const ClientRepositoryException(
        'No internet connection or Firestore is temporarily unreachable.',
        code: 'unavailable',
      );
    }

    final initial = List<FirestoreClient>.from(_store[uid] ?? []);
    initial.sort((a, b) => (b.createdAt ?? DateTime.now())
        .compareTo(a.createdAt ?? DateTime.now()));
    yield initial;
    yield* _controllerFor(uid).stream;
  }

  @override
  Future<FirestoreClient> createClient(
    String uid,
    FirestoreClient client,
  ) async {
    final list = _store.putIfAbsent(uid, () => []);
    if (list.any((c) => c.companyNameLower == client.companyNameLower)) {
      throw const ClientRepositoryException(
        'A client with this company name already exists. Duplicate company names are not allowed.',
        code: 'duplicate-company',
      );
    }
    if (list.any((c) => c.phoneNormalized == client.phoneNormalized)) {
      throw const ClientRepositoryException(
        'A client with this phone number already exists. Duplicate phone numbers are not allowed.',
        code: 'duplicate-phone',
      );
    }
    final now = DateTime.now();
    final created = client.copyWith(
      id: 'doc-${_idCounter++}',
      createdAt: now,
      updatedAt: now,
    );
    list.add(created);
    _emit(uid);
    return created;
  }

  @override
  Future<void> updateClient(String uid, FirestoreClient client) async {
    final list = _store[uid] ?? [];
    if (list.any(
      (c) => c.id != client.id && c.companyNameLower == client.companyNameLower,
    )) {
      throw const ClientRepositoryException(
        'A client with this company name already exists.',
        code: 'duplicate-company',
      );
    }
    final idx = list.indexWhere((c) => c.id == client.id);
    if (idx == -1) {
      throw const ClientRepositoryException('Record not found.', code: 'not-found');
    }
    list[idx] = client.copyWith(
      createdAt: list[idx].createdAt,
      updatedAt: DateTime.now(),
    );
    _emit(uid);
  }

  @override
  Future<void> deleteClient(String uid, String clientId) async {
    final list = _store[uid] ?? [];
    list.removeWhere((c) => c.id == clientId);
    _emit(uid);
  }

  void dispose() {
    for (final c in _controllers.values) {
      c.close();
    }
  }
}

void main() {
  group('Lab 4 Task 1 & 7: FirestoreClient Model (toMap / fromMap)', () {
    test('serializes and deserializes all typed fields accurately', () {
      final now = DateTime(2026, 12, 9, 10, 30);
      final client = FirestoreClient(
        id: 'client-101',
        companyName: 'Al-Noor Rice Exporters',
        contactPerson: 'Muhammad Usman',
        email: 'usman@alnoor.pk',
        phone: '+92 300 1234567',
        country: 'Karachi, Pakistan',
        role: ClientRole.exporter,
        status: ClientStatus.active,
        tradeVolumeUsd: 250000.5,
        totalDeals: 18,
        rating: 4.8,
        isVerified: true,
        paymentTerms: 'LC at sight',
        createdAt: now,
        updatedAt: now,
      );

      final map = client.toMap(isCreate: true, useServerTimestamps: false);
      expect(map['companyName'], 'Al-Noor Rice Exporters');
      expect(map['companyNameLower'], 'al-noor rice exporters');
      expect(map['phoneNormalized'], '923001234567');
      expect(map['role'], 'Exporter');
      expect(map['status'], 'Active');
      expect(map['tradeVolumeUsd'], 250000.5);
      expect(map['totalDeals'], 18);
      expect(map['rating'], 4.8);
      expect(map['isVerified'], isTrue);
      expect(map['createdAt'], isA<Timestamp>());
      expect(map['updatedAt'], isA<Timestamp>());

      final roundTrip = FirestoreClient.fromMap(map, id: 'client-101');
      expect(roundTrip.id, 'client-101');
      expect(roundTrip.companyName, client.companyName);
      expect(roundTrip.role, ClientRole.exporter);
      expect(roundTrip.status, ClientStatus.active);
      expect(roundTrip.tradeVolumeUsd, 250000.5);
      expect(roundTrip.totalDeals, 18);
      expect(roundTrip.isVerified, isTrue);

      // Update map preserves createdAt (omits it) and refreshes updatedAt
      final updateMap = client.toUpdateMap();
      expect(updateMap.containsKey('createdAt'), isFalse);
      expect(updateMap.containsKey('updatedAt'), isTrue);
    });
  });

  group('Lab 4 Task 2: Input Validators', () {
    test('enforces required, length, numeric ranges, email, and phone rules', () {
      // Required & length checks
      expect(ClientValidators.validateCompanyName(''), isNotNull);
      expect(ClientValidators.validateCompanyName('A'), isNotNull);
      expect(ClientValidators.validateCompanyName('A' * 51), isNotNull);
      expect(ClientValidators.validateCompanyName('Crescent Agro'), isNull);

      // Email format
      expect(ClientValidators.validateEmail(''), isNotNull);
      expect(ClientValidators.validateEmail('invalid-email'), isNotNull);
      expect(ClientValidators.validateEmail('trader@tradelink.pk'), isNull);

      // Phone format
      expect(ClientValidators.validatePhone(''), isNotNull);
      expect(ClientValidators.validatePhone('12345'), isNotNull);
      expect(ClientValidators.validatePhone('abc1234567'), isNotNull);
      expect(ClientValidators.validatePhone('+92 322 6808199'), isNull);

      // Numeric bounds
      expect(ClientValidators.validateTradeVolume('0'), isNotNull);
      expect(ClientValidators.validateTradeVolume('-50'), isNotNull);
      expect(ClientValidators.validateTradeVolume('abc'), isNotNull);
      expect(ClientValidators.validateTradeVolume('50000'), isNull);

      expect(ClientValidators.validateTotalDeals('0'), isNotNull);
      expect(ClientValidators.validateTotalDeals('10001'), isNotNull);
      expect(ClientValidators.validateTotalDeals('12'), isNull);

      expect(ClientValidators.validateRating('0.5'), isNotNull);
      expect(ClientValidators.validateRating('5.5'), isNotNull);
      expect(ClientValidators.validateRating('4.7'), isNull);
    });
  });

  group('Lab 4 Tasks 2–6: Real-time CRUD, Validation, Isolation & Error UI', () {
    testWidgets('Full Create, Read, Search, Filter, Update, Delete flow', (tester) async {
      final repo = FakeClientRepository();
      final state = TradeState();
      addTearDown(repo.dispose);

      // Pump real-time Clients screen for user 'uid-1'
      await tester.pumpWidget(
        TradeStateInherited(
          notifier: state,
          child: MaterialApp(
            home: ClientManagementScreen(
              repository: repo,
              userIdOverride: 'uid-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Empty state displayed initially
      expect(find.text('No Clients Added Yet'), findsOneWidget);

      // Open Create Form (FAB or EmptyState CTA)
      await tester.tap(find.text('Add Client').first);
      await tester.pumpAndSettle();
      expect(find.byType(ClientFormScreen), findsOneWidget);

      // Submit empty form -> validation messages appear
      final saveButton = find.text('Save Client');
      await tester.pumpAndSettle(); // let caret auto-scroll finish
      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      expect(find.text('Company name is required.'), findsOneWidget);
      expect(find.text('Business Email *'), findsOneWidget);

      // Fill valid values
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Indus Grain Imports');
      await tester.enterText(fields.at(1), 'Bilal Tariq');
      await tester.enterText(fields.at(2), 'bilal@indusgrain.ae');
      await tester.enterText(fields.at(3), '+971 50 1234567');
      await tester.enterText(fields.at(4), 'Dubai, UAE');
      await tester.enterText(fields.at(5), '180000');
      await tester.enterText(fields.at(6), '12');
      await tester.enterText(fields.at(7), '4.9');

      await tester.pumpAndSettle(); // let caret auto-scroll finish
      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      // Returned to list and real-time StreamBuilder shows the new record
      expect(find.text('Indus Grain Imports'), findsOneWidget);

      // Duplicate check: try creating the exact same company again
      await tester.tap(find.text('Add Client'));
      await tester.pumpAndSettle();
      final fieldsDup = find.byType(TextFormField);
      await tester.enterText(fieldsDup.at(0), 'indus grain imports');
      await tester.enterText(fieldsDup.at(1), 'Other Person');
      await tester.enterText(fieldsDup.at(2), 'other@indus.ae');
      await tester.enterText(fieldsDup.at(3), '+971 50 9998888');
      await tester.enterText(fieldsDup.at(4), 'Sharjah, UAE');
      await tester.enterText(fieldsDup.at(5), '50000');
      await tester.enterText(fieldsDup.at(6), '4');
      await tester.enterText(fieldsDup.at(7), '4.5');

      final saveDup = find.text('Save Client');
      await tester.pumpAndSettle(); // let caret auto-scroll finish
      await tester.ensureVisible(saveDup);
      await tester.pumpAndSettle();
      await tester.tap(saveDup);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Duplicate company names are not allowed'),
        findsWidgets,
      );

      // Navigate back to list
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      // Update record via Edit button
      await tester.tap(find.byTooltip('Edit Client'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Client Record'), findsOneWidget);
      expect(find.text('Indus Grain Imports'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'Indus Grain Global');
      final updateBtn = find.text('Update Client Record');
      await tester.pumpAndSettle(); // let caret auto-scroll finish
      await tester.ensureVisible(updateBtn);
      await tester.pumpAndSettle();
      await tester.tap(updateBtn);
      await tester.pumpAndSettle();

      // Real-time list reflects updated name immediately
      expect(find.text('Indus Grain Global'), findsOneWidget);

      // Delete record with confirmation dialog
      await tester.tap(find.byTooltip('Delete Client'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Client?'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('No Clients Added Yet'), findsOneWidget);
    });

    testWidgets('Handles permission-denied errors gracefully without crashing', (tester) async {
      final repo = FakeClientRepository()..simulatePermissionError = true;
      final state = TradeState();
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        TradeStateInherited(
          notifier: state,
          child: MaterialApp(
            home: ClientManagementScreen(
              repository: repo,
              userIdOverride: 'uid-2',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unable to Load Clients'), findsOneWidget);
      expect(find.textContaining('Permission denied'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });
}
