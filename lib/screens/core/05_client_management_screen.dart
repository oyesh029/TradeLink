import 'package:flutter/material.dart';

import '../../models/firestore_client_model.dart';
import '../../models/trade_models.dart';
import '../../services/client_firestore_repository.dart';
import '../../services/firebase_auth_service.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../access/02_login_screen.dart';
import '06_client_profile_screen.dart';
import '07_supplier_directory_screen.dart';
import '08_product_catalog_screen.dart';
import 'client_form_screen.dart';

/// Module 05: Clients & Partners Management Screen
///
/// Backed by real-time Cloud Firestore (`users/{uid}/clients`) via
/// [ClientRepository]. Screens never import or call Firestore directly.
class ClientManagementScreen extends StatefulWidget {
  final ClientRepository? repository;
  final String? userIdOverride;

  const ClientManagementScreen({
    super.key,
    this.repository,
    this.userIdOverride,
  });

  @override
  State<ClientManagementScreen> createState() => _ClientManagementScreenState();
}

class _ClientManagementScreenState extends State<ClientManagementScreen> {
  String _selectedRoleFilter = 'All';
  String _selectedStatusFilter = 'All';
  String _searchQuery = '';
  int _streamRetryKey = 0;
  final _searchController = TextEditingController();

  ClientRepository get _repo =>
      widget.repository ?? ClientFirestoreRepository.instance;

  bool get _useCloudFirestore =>
      widget.repository != null || FirebaseAuthService.instance.isFirebaseReady;

  String? get _activeUid {
    if (widget.userIdOverride != null) return widget.userIdOverride;
    return FirebaseAuthService.instance.currentUid;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateForm(String uid) async {
    // Clear stale toasts so they never cover the form's save button.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ClientFormScreen(userId: uid, repository: _repo),
      ),
    );
  }

  Future<void> _openEditForm(String uid, FirestoreClient client) async {
    // Clear stale toasts so they never cover the form's save button.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ClientFormScreen(
          userId: uid,
          existingClient: client,
          repository: _repo,
        ),
      ),
    );
  }

  Future<bool> _confirmAndDeleteFirestoreClient(
    BuildContext context,
    String uid,
    FirestoreClient client,
  ) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.sheetDark : AppColors.sheetLight,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.redTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.delete_forever_rounded,
                color: AppColors.alertRed,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Delete Client?',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : AppColors.deepNavy,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to permanently delete "${client.companyName}" (${client.role.label}) from Cloud Firestore? This action cannot be undone.',
          style: TextStyle(
            fontSize: 13,
            color: isDark
                ? AppColors.textSecondaryDark
                : AppColors.textSecondaryLight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.alertRed,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return false;

    try {
      await _repo.deleteClient(uid, client.id);
      if (!mounted) return true;
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${client.companyName} deleted from Cloud Firestore.',
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.successGreen,
        ),
      );
      return true;
    } on ClientRepositoryException catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.alertRed),
      );
      return false;
    } catch (_) {
      if (!mounted) return false;
      ScaffoldMessenger.of(this.context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to delete record. Please check your connection.',
          ),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return false;
    }
  }

  void _confirmDeleteLocalClient(
    BuildContext context,
    ClientModel client,
    TradeState state,
  ) {
    final isDark = state.isDarkMode;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.sheetDark : AppColors.sheetLight,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Remove Trader?'),
        content: Text(
          'Are you sure you want to remove "${client.companyName}" from the local database?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await state.removeClient(client.clientId);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${client.companyName} removed.'),
                    backgroundColor: AppColors.alertRed,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.alertRed,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  List<FirestoreClient> _applyFilters(List<FirestoreClient> allClients) {
    final q = _searchQuery.trim().toLowerCase();
    return allClients.where((client) {
      final matchesSearch =
          q.isEmpty ||
          client.companyName.toLowerCase().contains(q) ||
          client.contactPerson.toLowerCase().contains(q) ||
          client.country.toLowerCase().contains(q) ||
          client.email.toLowerCase().contains(q) ||
          client.phone.toLowerCase().contains(q);

      if (!matchesSearch) return false;

      if (_selectedRoleFilter == 'Importers' &&
          client.role != ClientRole.importer) {
        return false;
      }
      if (_selectedRoleFilter == 'Exporters' &&
          client.role != ClientRole.exporter) {
        return false;
      }
      if (_selectedRoleFilter == 'Verified' && !client.isVerified) {
        return false;
      }

      if (_selectedStatusFilter != 'All' &&
          client.status.label != _selectedStatusFilter) {
        return false;
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final uid = _activeUid;
    final inShell = !Navigator.of(context).canPop();
    final canAdd = _useCloudFirestore && uid != null && uid.isNotEmpty;

    return GlassScaffold(
      title: 'Clients & Partners',
      actions: [
        GlassIconButton(
          icon: Icons.factory_outlined,
          tooltip: 'Supplier Directory',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SupplierDirectoryScreen()),
          ),
        ),
        GlassIconButton(
          icon: Icons.inventory_2_outlined,
          tooltip: 'Product Catalog',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ProductCatalogScreen()),
          ),
        ),
      ],
      floatingActionButton: canAdd
          ? Padding(
              padding: EdgeInsets.only(bottom: inShell ? 84 : 0),
              child: FloatingActionButton.extended(
                onPressed: () => _openCreateForm(uid),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Client'),
              ),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Search clients',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () => setState(() {
                              _searchController.clear();
                              _searchQuery = '';
                            }),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                PillTabs(
                  options: const ['All', 'Importers', 'Exporters', 'Verified'],
                  selected: _selectedRoleFilter,
                  onChanged: (v) => setState(() => _selectedRoleFilter = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: _useCloudFirestore ? _buildFirestoreBody(uid, inShell) : _buildLocalBody(inShell),
          ),
        ],
      ),
    );
  }

  EdgeInsets _listPadding(bool inShell) => EdgeInsets.fromLTRB(20, 4, 20, inShell ? 180 : 100);

  Widget _centerMessage({
    required IconData icon,
    required String title,
    String? message,
    Widget? action,
    Color? color,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: color ?? Glass.muted(context).withValues(alpha: 0.7)),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Glass.text(context)),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: Glass.muted(context)),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 18), action],
          ],
        ),
      ),
    );
  }

  Widget _buildFirestoreBody(String? uid, bool inShell) {
    if (uid == null || uid.trim().isEmpty) {
      return _centerMessage(
        icon: Icons.lock_outline_rounded,
        title: 'Sign In Required',
        message: 'Your clients are stored privately in your own account.',
        action: SizedBox(
          width: 200,
          child: GlassButton(
            label: 'Go to Sign In',
            onPressed: () => Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
              (route) => false,
            ),
          ),
        ),
      );
    }

    return StreamBuilder<List<FirestoreClient>>(
      key: ValueKey('clients-stream-$uid-$_streamRetryKey'),
      stream: _repo.watchClients(uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _centerMessage(
            icon: Icons.cloud_off_rounded,
            color: AppColors.alertRed,
            title: 'Unable to Load Clients',
            message: ClientFirestoreRepository.mapFirestoreError(snapshot.error!),
            action: TextButton.icon(
              onPressed: () => setState(() => _streamRetryKey++),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2.4));
        }

        final allClients = snapshot.data ?? [];
        if (allClients.isEmpty) {
          return _centerMessage(
            icon: Icons.people_outline_rounded,
            title: 'No Clients Added Yet',
            message: 'Add your first importer or exporter partner.',
          );
        }

        final filtered = _applyFilters(allClients);
        if (filtered.isEmpty) {
          return _centerMessage(
            icon: Icons.search_off_rounded,
            title: 'No matches',
            action: TextButton(
              onPressed: () => setState(() {
                _searchController.clear();
                _searchQuery = '';
                _selectedRoleFilter = 'All';
                _selectedStatusFilter = 'All';
              }),
              child: const Text('Clear Filters'),
            ),
          );
        }

        return ListView.builder(
          padding: _listPadding(inShell),
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final client = filtered[index];
            return _ClientRow(
              key: ValueKey(client.id),
              initials: client.initials,
              title: client.companyName,
              subtitle: '${client.contactPerson} · ${client.country}',
              isImporter: client.role == ClientRole.importer,
              verified: client.isVerified,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ClientProfileScreen(
                    client: client.toClientModel(),
                    firestoreClient: client,
                    userId: uid,
                    repository: _repo,
                  ),
                ),
              ),
              onEdit: () => _openEditForm(uid, client),
              onDelete: () => _confirmAndDeleteFirestoreClient(context, uid, client),
            );
          },
        );
      },
    );
  }

  Widget _buildLocalBody(bool inShell) {
    final state = TradeStateInherited.of(context);
    final q = _searchQuery.toLowerCase();
    final filtered = state.clients.where((client) {
      final matchesSearch = client.companyName.toLowerCase().contains(q) ||
          client.country.toLowerCase().contains(q) ||
          client.contactPerson.toLowerCase().contains(q);
      if (!matchesSearch) return false;
      if (_selectedRoleFilter == 'Importers') return client.role == 'Importer';
      if (_selectedRoleFilter == 'Exporters') return client.role == 'Exporter';
      if (_selectedRoleFilter == 'Verified') return client.status == 'Active';
      return true;
    }).toList();

    if (filtered.isEmpty) {
      return _centerMessage(icon: Icons.search_off_rounded, title: 'No clients match your filter.');
    }

    return ListView.builder(
      padding: _listPadding(inShell),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final client = filtered[index];
        final initials = client.companyName
            .split(' ')
            .where((w) => w.isNotEmpty)
            .take(2)
            .map((w) => w[0].toUpperCase())
            .join();
        return _ClientRow(
          key: ValueKey(client.clientId),
          initials: initials,
          title: client.companyName,
          subtitle: '${client.contactPerson} · ${client.country}',
          isImporter: client.role == 'Importer',
          verified: client.status == 'Active',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ClientProfileScreen(client: client)),
          ),
          onDelete: () => _confirmDeleteLocalClient(context, client, state),
        );
      },
    );
  }
}

/// One client row: initials · name/subtitle · quiet edit & delete icons.
class _ClientRow extends StatelessWidget {
  final String initials;
  final String title;
  final String subtitle;
  final bool isImporter;
  final bool verified;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;

  const _ClientRow({
    super.key,
    required this.initials,
    required this.title,
    required this.subtitle,
    required this.isImporter,
    required this.verified,
    required this.onTap,
    required this.onDelete,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isImporter ? AppColors.oceanBlue : AppColors.tradeTeal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        blur: false,
        radius: 18,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: Glass.dark(context) ? 0.18 : 0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                initials,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: accent),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Glass.text(context),
                          ),
                        ),
                      ),
                      if (verified) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.verified_rounded, size: 15, color: AppColors.tradeTeal),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                  ),
                ],
              ),
            ),
            if (onEdit != null)
              IconButton(
                tooltip: 'Edit Client',
                icon: Icon(Icons.edit_outlined, size: 19, color: Glass.muted(context)),
                onPressed: onEdit,
              ),
            IconButton(
              tooltip: 'Delete Client',
              icon: Icon(Icons.delete_outline_rounded, size: 19, color: Glass.muted(context)),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
