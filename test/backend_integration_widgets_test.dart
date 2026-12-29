import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/models/firestore_client_model.dart';
import 'package:tradelink/screens/core/05_client_management_screen.dart';
import 'package:tradelink/services/client_firestore_repository.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/viewmodels/client_list_view_model.dart';
import 'package:tradelink/widgets/glass/glass.dart';
import 'package:tradelink/widgets/glass/skeleton_loader.dart';
import 'package:tradelink/widgets/layout/responsive_layout.dart';

class _DelayedClientRepo implements ClientRepository {
  final controller = StreamController<List<FirestoreClient>>.broadcast();
  bool shouldFailDelete = false;

  @override
  Stream<List<FirestoreClient>> watchClients(String uid) => controller.stream;

  @override
  Future<FirestoreClient> createClient(String uid, FirestoreClient client) async => client;

  @override
  Future<void> updateClient(String uid, FirestoreClient client) async {}

  @override
  Future<void> deleteClient(String uid, String clientId) async {
    if (shouldFailDelete) {
      throw const ClientRepositoryException('Server rejected delete', code: 'internal');
    }
  }
}

void main() {
  testWidgets('ClientManagementScreen shows SkeletonList while loading and EmptyState CTA when empty',
      (tester) async {
    final repo = _DelayedClientRepo();
    final state = TradeState();

    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: MaterialApp(
          home: ClientManagementScreen(repository: repo, userIdOverride: 'u1'),
        ),
      ),
    );

    expect(find.byType(SkeletonList), findsOneWidget);

    repo.controller.add(const []);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('Add Client'), findsWidgets);

    await repo.controller.close();
    state.dispose();
  });

  test('ClientListViewModel optimistically deletes then rolls back on failure', () async {
    final repo = _DelayedClientRepo()..shouldFailDelete = true;
    final vm = ClientListViewModel(repository: repo, userId: 'u1');
    final sample = FirestoreClient(
      id: 'c1',
      companyName: 'Al Noor',
      contactPerson: 'Ahmed',
      email: 'a@b.com',
      phone: '+971501234567',
      country: 'UAE',
      role: ClientRole.importer,
      status: ClientStatus.active,
      tradeVolumeUsd: 10000,
      totalDeals: 2,
      rating: 4.5,
      isVerified: true,
      paymentTerms: 'LC',
    );

    final err = await vm.deleteClient('c1');
    expect(err, isNotNull);
    expect(vm.pendingDeletedIds, isEmpty, reason: 'Failed delete must roll back');
    expect(vm.applyFilters([sample]).length, 1);

    vm.dispose();
    await repo.controller.close();
  });

  testWidgets('ResponsiveLayout switches cleanly between compact, medium, and expanded',
      (tester) async {
    Future<void> setWidth(double width) async {
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: ResponsiveLayout(
            compact: (_) => const Text('COMPACT'),
            medium: (_) => const Text('MEDIUM'),
            expanded: (_) => const Text('EXPANDED'),
          ),
        ),
      );
    }

    await setWidth(390);
    expect(find.text('COMPACT'), findsOneWidget);

    await setWidth(800);
    expect(find.text('MEDIUM'), findsOneWidget);

    await setWidth(1280);
    expect(find.text('EXPANDED'), findsOneWidget);
  });
}
