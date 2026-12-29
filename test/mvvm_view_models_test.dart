import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/data/repositories/repositories.dart';
import 'package:tradelink/domain/models/models.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/viewmodels/viewmodels.dart';

FirestoreClient _sampleClient({
  String id = '',
  String name = 'Indus Agro Ltd',
  String phone = '+92 300 5550001',
  ClientRole role = ClientRole.exporter,
  ClientStatus status = ClientStatus.active,
  bool isVerified = true,
}) =>
    FirestoreClient(
      id: id,
      companyName: name,
      contactPerson: 'Bilal Ahmad',
      email: 'bilal@indusagro.pk',
      phone: phone,
      country: 'Lahore, Pakistan',
      role: role,
      status: status,
      tradeVolumeUsd: 120000,
      totalDeals: 5,
      rating: 4.7,
      isVerified: isVerified,
    );

void main() {
  group('MVVM ViewModels', () {
    test('ClientListViewModel filters, searches, and deletes cleanly', () async {
      final state = TradeState();
      final repo = LocalClientRepository(state);
      final vm = ClientListViewModel(repository: repo, userId: 'u1');

      final initial = await vm.watchClients().first;
      expect(initial, isNotEmpty);

      vm.setRoleFilter('Importers');
      expect(
        vm.applyFilters(initial).every((c) => c.role == ClientRole.importer),
        isTrue,
      );

      vm.setSearchQuery('al noor');
      expect(vm.applyFilters(initial).length, 1);

      vm.clearFilters();
      expect(vm.roleFilter, 'All');
      expect(vm.statusFilter, 'All');
      expect(vm.searchQuery, '');

      final targetId = initial.first.id;
      final err = await vm.deleteClient(targetId);
      expect(err, isNull);
      expect(vm.errorMessage, isNull);
      expect(state.clients.any((c) => c.clientId == targetId), isFalse);

      vm.dispose();
    });

    test('ClientFormViewModel creates, blocks duplicates, and updates records', () async {
      final state = TradeState();
      final repo = LocalClientRepository(state);

      final createVm = ClientFormViewModel(repository: repo, userId: 'u1');
      expect(createVm.isEditing, isFalse);

      final created = await createVm.saveClient(_sampleClient());
      expect(created, isTrue);
      expect(createVm.isBusy, isFalse);
      expect(createVm.errorMessage, isNull);

      // Duplicate name must fail with a friendly error message on the ViewModel.
      final dup = await createVm.saveClient(_sampleClient(phone: '+92 300 9998888'));
      expect(dup, isFalse);
      expect(createVm.errorMessage, contains('Duplicate company names'));

      final savedModel = state.clients.firstWhere((c) => c.companyName == 'Indus Agro Ltd');
      final editVm = ClientFormViewModel(
        repository: repo,
        userId: 'u1',
        existingClient: LocalClientRepository.toRecord(savedModel),
      );
      expect(editVm.isEditing, isTrue);

      final updated = await editVm.saveClient(
        LocalClientRepository.toRecord(savedModel).copyWith(companyName: 'Indus Agro Exports'),
      );
      expect(updated, isTrue);
      expect(state.clients.any((c) => c.companyName == 'Indus Agro Exports'), isTrue);

      createVm.dispose();
      editVm.dispose();
    });

    test('AuthViewModel handles local sign-in, invalid credentials, and reset validation', () async {
      final vm = AuthViewModel();

      final badReset = await vm.sendPasswordReset('not-an-email');
      expect(badReset, isNotNull);

      final okReset = await vm.sendPasswordReset('trader@tradelink.pk');
      expect(okReset, isNull);

      final failed = await vm.signIn(
        identifier: '03999999999',
        password: 'wrong',
        role: UserRole.agent,
      );
      expect(failed.success, isFalse);
      expect(vm.errorMessage, isNotNull);
      expect(vm.isBusy, isFalse);

      final ok = await vm.signIn(
        identifier: '03000000000',
        password: 'Demo@Pass#2026',
        role: UserRole.agent,
      );
      expect(ok.success, isTrue);
      expect(ok.profile, isNotNull);
      expect(vm.isBusy, isFalse);

      vm.dispose();
    });

    test('AuthViewModel validates E.164 phone numbers, OTP codes, and offline Google/OTP guards', () async {
      expect(AuthViewModel.validateE164Phone(''), isNotNull);
      expect(AuthViewModel.validateE164Phone('03001234567'), isNotNull);
      expect(AuthViewModel.validateE164Phone('+92 300 1234567'), isNull);

      expect(AuthViewModel.validateOtpCode('12345'), isNotNull);
      expect(AuthViewModel.validateOtpCode('12ab56'), isNotNull);
      expect(AuthViewModel.validateOtpCode('482910'), isNull);

      final vm = AuthViewModel();
      final googleRes = await vm.signInWithGoogle(role: UserRole.agent);
      expect(googleRes.success, isFalse);
      expect(googleRes.message, contains('Firebase'));

      final badPhone = await vm.sendPhoneOtp(phoneNumber: '03001234567');
      expect(badPhone.session, isNull);
      expect(badPhone.error, isNotNull);

      final offlineOtp = await vm.sendPhoneOtp(phoneNumber: '+923001234567');
      expect(offlineOtp.session, isNull);
      expect(offlineOtp.error, contains('Firebase'));

      vm.dispose();
    });
  });
}
