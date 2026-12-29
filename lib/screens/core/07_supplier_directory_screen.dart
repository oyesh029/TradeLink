import 'package:flutter/material.dart';

import '../../core/performance/debouncer.dart';
import '../../models/firestore_records.dart';
import '../../services/trade_repositories.dart';
import '../../services/user_collection_repository.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/cloud/device_mode_notice.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/skeleton_loader.dart';
import '../../widgets/layout/responsive_layout.dart';

/// Module 07: Supplier directory, stored per user in Cloud Firestore
/// (`users/{uid}/suppliers`) with an offline in-memory fallback.
class SupplierDirectoryScreen extends StatefulWidget {
  final UserCollectionRepository<SupplierRecord>? repository;
  final String? userIdOverride;

  const SupplierDirectoryScreen({super.key, this.repository, this.userIdOverride});

  @override
  State<SupplierDirectoryScreen> createState() => _SupplierDirectoryScreenState();
}

class _SupplierDirectoryScreenState extends State<SupplierDirectoryScreen> {
  final _debouncer = Debouncer(delay: const Duration(milliseconds: 220));
  String _category = 'All';
  String _query = '';
  late final UserCollectionRepository<SupplierRecord> _repo =
      widget.repository ?? TradeRepositories.suppliers;
  late final String _uid = widget.userIdOverride ?? activeUserId();
  Stream<List<SupplierRecord>>? _stream;

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stream != null) return;
    final repo = _repo;
    final samples = TradeStateInherited.of(context).suppliers.map(SupplierRecord.fromModel);
    if (repo is LocalUserCollection<SupplierRecord>) {
      repo.seedIfEmpty(_uid, samples);
    } else if (repo is FallbackUserCollection<SupplierRecord>) {
      repo.fallback.seedIfEmpty(_uid, samples);
    }
    _stream = repo.watch(_uid);
  }

  /// Set when the cloud may hand over to this device.
  FallbackUserCollection<SupplierRecord>? get _fallback {
    final repo = _repo;
    return repo is FallbackUserCollection<SupplierRecord> ? repo : null;
  }

  void _retryCloud() {
    _fallback?.retryCloud();
    setState(() => _stream = _repo.watch(_uid));
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      if (mounted) showGlassToast(context, success);
    } on RepositoryException catch (e) {
      if (mounted) showGlassToast(context, e.message, error: true);
    }
  }

  Future<void> _importSamples() => _run(() async {
        final samples = TradeStateInherited.of(context).suppliers.map(SupplierRecord.fromModel).toList();
        for (final s in samples) {
          await _repo.create(_uid, s);
        }
      }, 'Sample suppliers added');

  void _openForm() {
    showGlassSheet<void>(
      context,
      title: 'New supplier',
      builder: (sheetContext) => _SupplierForm(
        onSave: (record) async {
          Navigator.pop(sheetContext);
          await _run(() => _repo.create(_uid, record), '${record.companyName} saved');
        },
      ),
    );
  }

  void _openDetails(SupplierRecord s) {
    showGlassSheet<void>(
      context,
      title: s.companyName,
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow('Location', '${s.city}, ${s.country}'),
          InfoRow('Category', s.category),
          InfoRow('Badge', s.badge),
          InfoRow('Rating', '${s.rating.toStringAsFixed(1)} / 5'),
          InfoRow('Minimum order', money(s.minOrderValue)),
          InfoRow('Lead time', '${s.leadTimeDays} days'),
          if (s.mainProducts.isNotEmpty) InfoRow('Products', s.mainProducts),
          const SizedBox(height: 20),
          GlassButton(
            label: 'Remove supplier',
            icon: Icons.delete_outline_rounded,
            secondary: true,
            onPressed: () async {
              Navigator.pop(sheetContext);
              await _run(() => _repo.delete(_uid, s.id), '${s.companyName} removed');
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      title: 'Suppliers',
      actions: [
        GlassIconButton(icon: Icons.add_rounded, tooltip: 'Add supplier', onPressed: _openForm),
      ],
      body: StreamBuilder<List<SupplierRecord>>(
              stream: _stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return EmptyState(icon: Icons.cloud_off_rounded, message: '${snapshot.error}');
                }
                if (!snapshot.hasData) {
                  return const SkeletonList(itemCount: 5, tileHeight: 68);
                }
                final all = snapshot.data!;
                final q = _query.toLowerCase();
                final list = all.where((s) {
                  if (_category != 'All' && s.category != _category) return false;
                  return q.isEmpty ||
                      s.companyName.toLowerCase().contains(q) ||
                      s.country.toLowerCase().contains(q) ||
                      s.city.toLowerCase().contains(q) ||
                      s.mainProducts.toLowerCase().contains(q);
                }).toList();

                return AdaptiveContentFrame(
                  maxWidth: 960,
                  child: ListView(
                    padding: Glass.pagePadding,
                    children: [
                      DeviceModeNotice(
                        reason: _fallback?.offlineReason,
                        onRetry: _uid == localUserId ? null : _retryCloud,
                      ),
                      TextField(
                        onChanged: (v) {
                          if (v.isEmpty) {
                            _debouncer.cancel();
                            setState(() => _query = '');
                          } else {
                            _debouncer.run(() {
                              if (mounted) setState(() => _query = v);
                            });
                          }
                        },
                        decoration: const InputDecoration(
                          hintText: 'Search suppliers',
                          prefixIcon: Icon(Icons.search_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 12),
                      PillTabs(
                        options: const ['All', ...SupplierRecord.categories],
                        selected: _category,
                        onChanged: (v) => setState(() => _category = v),
                      ),
                      const SizedBox(height: 16),
                      if (all.isEmpty) ...[
                        EmptyState(
                          icon: Icons.factory_outlined,
                          title: 'No suppliers yet',
                          message: 'Add your first verified manufacturer or export partner.',
                          actionLabel: 'Add supplier',
                          onAction: _openForm,
                        ),
                        GlassButton(label: 'Add sample suppliers', secondary: true, onPressed: _importSamples),
                      ] else if (list.isEmpty)
                        const EmptyState(icon: Icons.search_off_rounded, message: 'No matches')
                      else
                        for (final s in list)
                          GlassTile(
                            key: ValueKey(s.id),
                            icon: Icons.factory_outlined,
                            title: s.companyName,
                            subtitle: '${s.city}, ${s.country} · ${s.category}',
                            color: s.badge == 'GOLD' ? AppColors.gold : null,
                            trailing: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (s.badge == 'GOLD') ...[
                                  const StatusPill('GOLD', color: AppColors.gold),
                                  const SizedBox(height: 3),
                                ],
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.star_rounded, size: 15, color: AppColors.gold),
                                    const SizedBox(width: 2),
                                    Text(
                                      s.rating.toStringAsFixed(1),
                                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Glass.muted(context)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            onTap: () => _openDetails(s),
                          ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _SupplierForm extends StatefulWidget {
  final Future<void> Function(SupplierRecord) onSave;

  const _SupplierForm({required this.onSave});

  @override
  State<_SupplierForm> createState() => _SupplierFormState();
}

class _SupplierFormState extends State<_SupplierForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _country = TextEditingController();
  final _products = TextEditingController();
  final _minOrder = TextEditingController(text: '5000');
  final _leadTime = TextEditingController(text: '14');
  String _category = SupplierRecord.categories.first;

  @override
  void dispose() {
    for (final c in [_name, _city, _country, _products, _minOrder, _leadTime]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(TextEditingController c, String label, String? Function(String?)? validator,
      {TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        keyboardType: type,
        validator: validator,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(_name, 'Company name', SupplierRecord.validateName),
          Row(
            children: [
              Expanded(child: _field(_city, 'City', SupplierRecord.validateName)),
              const SizedBox(width: 12),
              Expanded(child: _field(_country, 'Country', SupplierRecord.validateName)),
            ],
          ),
          _field(_products, 'Main products (optional)', null),
          Row(
            children: [
              Expanded(
                child: _field(_minOrder, 'Min. order (USD)', SupplierRecord.validateMinOrder,
                    type: TextInputType.number),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _field(_leadTime, 'Lead time (days)', SupplierRecord.validateLeadTime,
                    type: TextInputType.number),
              ),
            ],
          ),
          PillTabs(
            options: SupplierRecord.categories,
            selected: _category,
            onChanged: (v) => setState(() => _category = v),
          ),
          const SizedBox(height: 20),
          GlassButton(
            label: 'Save supplier',
            onPressed: () {
              if (!_formKey.currentState!.validate()) return;
              widget.onSave(SupplierRecord(
                companyName: _name.text.trim(),
                city: _city.text.trim(),
                country: _country.text.trim(),
                category: _category,
                mainProducts: _products.text.trim(),
                minOrderValue: double.parse(_minOrder.text.trim()),
                leadTimeDays: int.parse(_leadTime.text.trim()),
              ));
            },
          ),
        ],
      ),
    );
  }
}
