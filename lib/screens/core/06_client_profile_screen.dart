import 'package:flutter/material.dart';
import '../../models/firestore_client_model.dart';
import '../../models/trade_models.dart';
import '../../services/client_firestore_repository.dart';
import '../deal_cycle/10_quotation_builder_screen.dart';
import '../deal_cycle/11_negotiation_chat_screen.dart';
import '../../widgets/glass/glass.dart';
import 'client_form_screen.dart';

class ClientProfileScreen extends StatefulWidget {
  final ClientModel client;
  final FirestoreClient? firestoreClient;
  final String? userId;
  final ClientRepository? repository;

  const ClientProfileScreen({
    super.key,
    required this.client,
    this.firestoreClient,
    this.userId,
    this.repository,
  });

  @override
  State<ClientProfileScreen> createState() => _ClientProfileScreenState();
}

class _ClientProfileScreenState extends State<ClientProfileScreen> {
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _addNote() {
    if (_noteController.text.trim().isEmpty) return;
    setState(() {
      widget.client.notes.insert(0, _noteController.text.trim());
      _noteController.clear();
    });
    showGlassToast(context, 'Note added');
  }

  Future<void> _edit() async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ClientFormScreen(
          userId: widget.userId!,
          existingClient: widget.firestoreClient,
          repository: widget.repository,
        ),
      ),
    );
    if (updated == true && mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final client = widget.client;
    final canEdit = widget.firestoreClient != null && (widget.userId ?? '').isNotEmpty;
    final initials = client.companyName
        .split(' ')
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    return GlassScaffold(
      title: client.companyName,
      actions: [
        if (canEdit) GlassIconButton(icon: Icons.edit_outlined, tooltip: 'Edit Client Record', onPressed: _edit),
      ],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: Glass.accent(context).withValues(alpha: 0.12),
                      child: Text(
                        initials,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Glass.accent(context)),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            client.contactPerson,
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Glass.text(context)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${client.role} · ${client.country}',
                            style: TextStyle(fontSize: 13, color: Glass.muted(context)),
                          ),
                        ],
                      ),
                    ),
                    StatusPill(client.status, color: statusColor(client.status)),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _Figure(label: 'Deals', value: '${client.totalDeals}'),
                    _Figure(label: 'Volume', value: compactMoney(client.tradeVolumeUsd)),
                    _Figure(label: 'Rating', value: client.rating.toStringAsFixed(1)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GlassButton(
                  label: 'Quote',
                  icon: Icons.request_quote_outlined,
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const QuotationBuilderScreen())),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GlassButton(
                  label: 'Message',
                  icon: Icons.forum_outlined,
                  secondary: true,
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NegotiationChatScreen())),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const SectionHeader('Contact'),
          GlassCard(
            child: Column(
              children: [
                InfoRow('Email', client.email),
                InfoRow('Phone', client.phone),
                InfoRow('Payment terms', client.paymentTerms),
                if (client.tradeLicense.isNotEmpty) InfoRow('Trade license', client.tradeLicense),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const SectionHeader('Notes'),
          TextField(
            controller: _noteController,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _addNote(),
            decoration: InputDecoration(
              hintText: 'Add a note',
              suffixIcon: IconButton(icon: const Icon(Icons.add_rounded), onPressed: _addNote),
            ),
          ),
          const SizedBox(height: 12),
          for (final note in client.notes)
            GlassTile(icon: Icons.sticky_note_2_outlined, title: note),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  final String label;
  final String value;

  const _Figure({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Glass.text(context))),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 12, color: Glass.muted(context))),
        ],
      ),
    );
  }
}
