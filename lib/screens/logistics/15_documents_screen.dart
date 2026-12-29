import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../viewmodels/documents_view_model.dart';
import '../../widgets/glass/drag_drop.dart';
import '../../widgets/glass/glass.dart';

/// Module 15: Trade documents — filter, add, approve/reject, delete.
class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  static const _categories = ['Invoices', 'B/L', 'Packing', 'Customs'];
  final DocumentsViewModel _vm = DocumentsViewModel();
  String _filter = 'All';
  bool _dragging = false;

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  void _recategorize(TradeDocumentModel doc, String category) {
    if (doc.category == category) return;
    TradeStateInherited.of(context).updateDocument(
      doc.docId,
      title: doc.title,
      fileName: doc.fileName,
      category: category,
      status: doc.status,
    );
    showGlassToast(context, 'Moved "${doc.title}" to $category');
  }

  void _setDocStatus(TradeDocumentModel doc, String status) {
    if (doc.status == status) return;
    TradeStateInherited.of(context).updateDocument(
      doc.docId,
      title: doc.title,
      fileName: doc.fileName,
      category: doc.category,
      status: status,
    );
    showGlassToast(context, '"${doc.title}" marked $status');
  }

  void _add() {
    final title = TextEditingController();
    final order = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var category = _categories.first;
    PlatformFile? file;
    var saving = false;
    final state = TradeStateInherited.of(context);
    final canUpload = _vm.canUpload(state.cloudUserId);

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
                            storagePath = await _vm.uploadDocument(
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
              _vm.deleteStoredFile(d.storagePath);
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
      final url = await _vm.getSafeSignedUrl(path);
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                DropTargetPill<TradeDocumentModel>(
                  label: 'All',
                  selected: _filter == 'All',
                  onTap: () => setState(() => _filter = 'All'),
                  canAccept: (_) => false,
                  onAccept: (_) {},
                ),
                for (final cat in _categories)
                  DropTargetPill<TradeDocumentModel>(
                    label: cat,
                    selected: _filter == cat,
                    onTap: () => setState(() => _filter = cat),
                    canAccept: (d) => d != null && d.category != cat,
                    onAccept: (d) => _recategorize(d, cat),
                  ),
              ],
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 180),
            crossFadeState: _dragging ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox(height: 16),
            secondChild: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: DropZoneBanner<TradeDocumentModel>(
                      label: 'Drop to Approve',
                      icon: Icons.check_circle_outline_rounded,
                      accent: AppColors.successGreen,
                      onAccept: (d) => _setDocStatus(d, 'Approved'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropZoneBanner<TradeDocumentModel>(
                      label: 'Drop to Reject',
                      icon: Icons.cancel_outlined,
                      accent: AppColors.alertRed,
                      onAccept: (d) => _setDocStatus(d, 'Rejected'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (list.isEmpty)
            const EmptyState(
              icon: Icons.folder_open_outlined,
              message: 'No documents',
            )
          else
            for (final d in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  blur: false,
                  radius: 18,
                  onTap: () => _details(d),
                  padding: const EdgeInsets.fromLTRB(6, 12, 14, 12),
                  child: Row(
                    children: [
                      GlassDragHandle<TradeDocumentModel>(
                        data: d,
                        feedbackTitle: d.title,
                        feedbackIcon: Icons.description_outlined,
                        accent: statusColor(d.status),
                        tooltip: 'Drag onto a category pill, Approve, or Reject',
                        onDragStarted: () => setState(() => _dragging = true),
                        onDragEnd: (_) {
                          if (mounted) setState(() => _dragging = false);
                        },
                      ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Glass.accent(context).withValues(alpha: Glass.dark(context) ? 0.18 : 0.10),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(Icons.description_outlined, size: 20, color: Glass.accent(context)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              d.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Glass.text(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${d.orderNumber} · ${d.category}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(d.status, color: statusColor(d.status)),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
