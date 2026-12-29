import 'package:flutter/material.dart';

import '../../models/firestore_records.dart';
import '../../services/trade_repositories.dart';
import '../../services/user_collection_repository.dart';
import '../../state/trade_state.dart';
import '../../widgets/cloud/device_mode_notice.dart';
import '../../widgets/glass/drag_drop.dart';
import '../../widgets/glass/glass.dart';

/// Module 24: Tasks, stored per user in Cloud Firestore
/// (`users/{uid}/tasks`) with an offline in-memory fallback.
class CalendarTasksScreen extends StatefulWidget {
  final UserCollectionRepository<TaskRecord>? repository;
  final String? userIdOverride;

  const CalendarTasksScreen({super.key, this.repository, this.userIdOverride});

  @override
  State<CalendarTasksScreen> createState() => _CalendarTasksScreenState();
}

class _CalendarTasksScreenState extends State<CalendarTasksScreen> {
  late final UserCollectionRepository<TaskRecord> _repo = widget.repository ?? TradeRepositories.tasks;
  late final String _uid = widget.userIdOverride ?? activeUserId();
  Stream<List<TaskRecord>>? _stream;
  bool _dragging = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stream != null) return;
    final repo = _repo;
    final samples = TradeStateInherited.of(context).tasks.map(TaskRecord.fromModel);
    if (repo is LocalUserCollection<TaskRecord>) {
      repo.seedIfEmpty(_uid, samples);
    } else if (repo is FallbackUserCollection<TaskRecord>) {
      repo.fallback.seedIfEmpty(_uid, samples);
    }
    _stream = repo.watch(_uid);
  }

  /// Set when the cloud may hand over to this device.
  FallbackUserCollection<TaskRecord>? get _fallback {
    final repo = _repo;
    return repo is FallbackUserCollection<TaskRecord> ? repo : null;
  }

  void _retryCloud() {
    _fallback?.retryCloud();
    setState(() => _stream = _repo.watch(_uid));
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on RepositoryException catch (e) {
      if (mounted) showGlassToast(context, e.message, error: true);
    }
  }

  void _add() {
    final title = TextEditingController();
    final due = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var priority = TaskRecord.priorities.first;

    showGlassSheet<void>(
      context,
      title: 'New task',
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'What needs doing?'),
                validator: TaskRecord.validateTitle,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: due,
                decoration: const InputDecoration(labelText: 'When (optional)', hintText: 'e.g. 3:00 PM'),
                validator: (v) => (v ?? '').length > 40 ? 'Keep it short.' : null,
              ),
              const SizedBox(height: 14),
              PillTabs(options: TaskRecord.priorities, selected: priority, onChanged: (v) => setSheet(() => priority = v)),
              const SizedBox(height: 20),
              GlassButton(
                label: 'Add task',
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
                  Navigator.pop(sheetContext);
                  _guard(() => _repo.create(
                        _uid,
                        TaskRecord(title: title.text.trim(), dueText: due.text.trim(), priority: priority),
                      ));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

    return GlassScaffold(
      title: 'Tasks',
      subtitle: '${weekdays[today.weekday - 1]}, ${today.day} ${months[today.month - 1]}',
      actions: [GlassIconButton(icon: Icons.add_rounded, tooltip: 'Add task', onPressed: _add)],
      body: StreamBuilder<List<TaskRecord>>(
              stream: _stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return EmptyState(icon: Icons.cloud_off_rounded, message: '${snapshot.error}');
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator(strokeWidth: 2.4));
                }
                final tasks = snapshot.data!;
                final open = tasks.where((t) => !t.isDone).toList();
                final done = tasks.where((t) => t.isDone).toList();

                return ListView(
                  padding: Glass.pagePadding,
                  children: [
                    DeviceModeNotice(
                      reason: _fallback?.offlineReason,
                      onRetry: _uid == localUserId ? null : _retryCloud,
                    ),
                    GlassCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${done.length} of ${tasks.length} done',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Glass.text(context)),
                                ),
                                const SizedBox(height: 10),
                                GlassProgress(value: tasks.isEmpty ? 0 : done.length / tasks.length),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (tasks.isEmpty) const EmptyState(icon: Icons.task_alt_rounded, message: 'Nothing planned'),
                    if (open.isNotEmpty || _dragging) ...[
                      const SectionHeader('To do'),
                      if (_dragging)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: DropZoneBanner<TaskRecord>(
                            label: 'Drop here to mark To do',
                            icon: Icons.radio_button_unchecked_rounded,
                            canAccept: (t) => t != null && t.isDone,
                            onAccept: (t) => _guard(() => _repo.update(_uid, t.toggled())),
                          ),
                        ),
                      DragTarget<TaskRecord>(
                        onWillAcceptWithDetails: (d) => d.data.isDone,
                        onAcceptWithDetails: (d) => _guard(() => _repo.update(_uid, d.data.toggled())),
                        builder: (context, _, _) => Column(
                          children: [for (final t in open) _taskTile(t)],
                        ),
                      ),
                    ],
                    if (done.isNotEmpty || _dragging) ...[
                      const SectionHeader('Done'),
                      if (_dragging)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: DropZoneBanner<TaskRecord>(
                            label: 'Drop here to mark Done',
                            icon: Icons.check_circle_outline_rounded,
                            canAccept: (t) => t != null && !t.isDone,
                            onAccept: (t) => _guard(() => _repo.update(_uid, t.toggled())),
                          ),
                        ),
                      DragTarget<TaskRecord>(
                        onWillAcceptWithDetails: (d) => !d.data.isDone,
                        onAcceptWithDetails: (d) => _guard(() => _repo.update(_uid, d.data.toggled())),
                        builder: (context, _, _) => Column(
                          children: [for (final t in done) _taskTile(t)],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
    );
  }

  Widget _taskTile(TaskRecord t) {
    return Dismissible(
      key: ValueKey(t.id),
      direction: _dragging ? DismissDirection.none : DismissDirection.endToStart,
      onDismissed: (_) => _guard(() => _repo.delete(_uid, t.id)),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Icon(Icons.delete_outline_rounded, color: Glass.muted(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GlassCard(
          blur: false,
          radius: 18,
          onTap: () => _guard(() => _repo.update(_uid, t.toggled())),
          padding: const EdgeInsets.fromLTRB(6, 12, 14, 12),
          child: Row(
            children: [
              GlassDragHandle<TaskRecord>(
                data: t,
                feedbackTitle: t.title,
                feedbackIcon: t.isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                tooltip: 'Drag between To do and Done',
                onDragStarted: () => setState(() => _dragging = true),
                onDragEnd: (_) {
                  if (mounted) setState(() => _dragging = false);
                },
              ),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: (t.isDone ? Glass.muted(context) : statusColor(t.priority == 'Normal' ? 'open' : t.priority))
                      .withValues(alpha: Glass.dark(context) ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  t.isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: t.isDone ? Glass.muted(context) : statusColor(t.priority == 'Normal' ? 'open' : t.priority),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.title,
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
                      [if (t.dueText.isNotEmpty) t.dueText, t.priority].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
