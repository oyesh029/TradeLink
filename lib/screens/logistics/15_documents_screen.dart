import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/trade_models.dart';
import '../../services/supabase/supabase_backend.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';

/// Module 15: Trade documents — filter, add, approve/reject, delete.
class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  static const _categories = ['Invoices', 'B/L', 'Packing', 'Customs'];
  String _filter = 'All';

  void _add() {
    final title = TextEditingController();
    final order = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var category = _categories.first;
    PlatformFile? file;
    var saving = false;
    final state = TradeStateInherited.of(context);
    final canUpload =
        SupabaseBackend.instance.isReady && state.cloudUserId != null;

    showGlassSheet<void>(
      context,
      title: 'Add document',
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (v) =>
                    (v ?? '').trim().length < 2 ? 'Enter a title.' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: order,
                decoration: const InputDecoration(labelText: 'Order number'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Enter the order number.' : null,
              ),
              const SizedBox(height: 14),
              PillTabs(
                options: _categories,
                selected: category,
                onChanged: (v) => setSheet(() => category = v),
              ),
              const SizedBox(height: 14),
              if (canUpload)
                GlassTile(
                  icon: file == null
                      ? Icons.attach_file_rounded
                      : Icons.insert_drive_file_outlined,
                  title: file == null ? 'Attach file' : file!.name,
                  subtitle: file == null
                      ? 'PDF, image, Word or Excel · max 10 MB'
                      : 'Tap to replace',
                  onTap: () async {
                    final picked = await FilePicker.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: const [
                        'pdf',
                        'png',
                        'jpg',
                        'jpeg',
                        'doc',
                        'docx',
                        'xls',
                        'xlsx',
                      ],
                    );
                    if (picked.isNotEmpty) setSheet(() => file = picked.first);
                  },
                )
              else
                Text(
                  'Sign in with a cloud account to attach files (Supabase Storage).',
                  style: TextStyle(
                    fontSize: 12,
                    color: Glass.muted(sheetContext),
                  ),
                ),
              const SizedBox(height: 20),
              GlassButton(
                label: 'Save',
                loading: saving,
                onPressed: saving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        final now = DateTime.now();
                        final name = title.text.trim();
                        String? storagePath;
                        var sizeKb = 0;
                        var fileName =
                            '${name.replaceAll(RegExp(r'\s+'), '_')}.pdf';
                        final picked = file;
                        if (picked != null) {
                          final bytes = await picked.readAsBytes();
                          if (bytes.length > 10 * 1024 * 1024) {
                            if (mounted) {
                              showGlassToast(
                                context,
                                'File is larger than 10 MB',
                                error: true,
                              );
                            }
                            return;
                          }
                          setSheet(() => saving = true);
                          try {
                            storagePath = await SupabaseBackend.instance
                                .uploadDocument(
                                  ownerUid: state.cloudUserId!,
                                  fileName: picked.name,
                                  bytes: bytes,
                                );
                            fileName = picked.name;
                            sizeKb = (bytes.length / 1024).ceil();
                          } catch (e) {
                            setSheet(() => saving = false);
                            if (mounted) {
                              showGlassToast(
                                context,
                                'Upload failed: $e',
                                error: true,
                              );
                            }
                            return;
                          }
                        }
                        state.addDocument(
                          TradeDocumentModel(
                            docId: 'doc-${now.millisecondsSinceEpoch}',
                            title: name,
                            fileName: fileName,
                            category: category,
                            sizeKb: sizeKb,
                            status: 'Pending',
                            uploadDate: '${now.day}/${now.month}/${now.year}',
                            orderNumber: order.text.trim(),
                            storagePath: storagePath,
                          ),
                        );
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                        if (mounted) {
                          showGlassToast(
                            context,
                            storagePath != null
                                ? 'Document uploaded'
                                : 'Document added',
                          );
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _details(TradeDocumentModel d) {
    final state = TradeStateInherited.of(context);
    void setStatus(BuildContext sheetContext, String status) {
      state.updateDocument(
        d.docId,
        title: d.title,
        fileName: d.fileName,
        category: d.category,
        status: status,
      );
      Navigator.pop(sheetContext);
    }

    showGlassSheet<void>(
      context,
      title: d.title,
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow('File', d.fileName),
          InfoRow('Category', d.category),
          InfoRow('Order', d.orderNumber),
          InfoRow('Uploaded', d.uploadDate),
          InfoRow('Status', d.status),
          if (d.sizeKb > 0) InfoRow('Size', '${d.sizeKb} KB'),
          const SizedBox(height: 20),
          if (d.storagePath != null) ...[
            GlassButton(
              label: 'Open file',
              icon: Icons.open_in_new_rounded,
              secondary: true,
              onPressed: () => _openFile(d.storagePath!),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: GlassButton(
                  label: 'Reject',
                  secondary: true,
                  onPressed: () => setStatus(sheetContext, 'Rejected'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GlassButton(
                  label: 'Approve',
                  onPressed: () => setStatus(sheetContext, 'Approved'),
                ),
              ),
            ],
          ),
          TextButton(
            onPressed: () {
              state.deleteDocument(d.docId);
              final path = d.storagePath;
              if (path != null) {
                SupabaseBackend.instance.deleteDocumentFile(path).ignore();
              }
              Navigator.pop(sheetContext);
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.alertRed),
            child: const Text('Delete document'),
          ),
        ],
      ),
    );
  }

  Future<void> _openFile(String path) async {
    try {
      final url = await SupabaseBackend.instance.signedUrl(path);
      final ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && mounted) {
        showGlassToast(
          context,
          'No app available to open this file',
          error: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showGlassToast(context, 'Could not open file: $e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = TradeStateInherited.of(context).documents;
    final list = docs
        .where((d) => _filter == 'All' || d.category == _filter)
        .toList();

    return GlassScaffold(
      title: 'Documents',
      actions: [
        GlassIconButton(
          icon: Icons.add_rounded,
          tooltip: 'Add document',
          onPressed: _add,
        ),
      ],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          PillTabs(
            options: const ['All', ..._categories],
            selected: _filter,
            onChanged: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 16),
          if (list.isEmpty)
            const EmptyState(
              icon: Icons.folder_open_outlined,
              message: 'No documents',
            )
          else
            for (final d in list)
              GlassTile(
                icon: Icons.description_outlined,
                title: d.title,
                subtitle: '${d.orderNumber} · ${d.category}',
                trailing: StatusPill(d.status, color: statusColor(d.status)),
                onTap: () => _details(d),
              ),
        ],
      ),
    );
  }
}
