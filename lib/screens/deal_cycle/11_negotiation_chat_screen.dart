import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '12_orders_screen.dart';

/// Module 11: Negotiation chat — bubbles, inline counter-offers, one input.
class NegotiationChatScreen extends StatefulWidget {
  const NegotiationChatScreen({super.key});

  @override
  State<NegotiationChatScreen> createState() => _NegotiationChatScreenState();
}

class _NegotiationChatScreenState extends State<NegotiationChatScreen> {
  final _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    TradeStateInherited.of(context).sendChatMessage(text);
    _textController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final messages = state.chatMessages;

    return GlassScaffold(
      title: 'Negotiation',
      subtitle: state.currentQuotation.clientName,
      actions: [
        GlassIconButton(
          icon: Icons.receipt_long_outlined,
          tooltip: 'Orders',
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrdersScreen())),
        ),
      ],
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              itemCount: messages.length,
              itemBuilder: (context, i) => _Bubble(
                message: messages[i],
                onAccept: (id) => state.acceptCounterOffer(id),
              ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: const InputDecoration(hintText: 'Message'),
                  ),
                ),
                const SizedBox(width: 10),
                GlassIconButton(icon: Icons.arrow_upward_rounded, tooltip: 'Send', size: 50, onPressed: _sendMessage),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessageModel message;
  final ValueChanged<String> onAccept;

  const _Bubble({required this.message, required this.onAccept});

  @override
  Widget build(BuildContext context) {
    final mine = message.isFromMe;
    final offer = message.counterOffer;
    final bg = mine ? Glass.accent(context) : Glass.fillStrong(context);
    final fg = mine ? Colors.white : Glass.text(context);

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: bg,
            border: mine ? null : Border.all(color: Glass.stroke(context)),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(mine ? 18 : 4),
              bottomRight: Radius.circular(mine ? 4 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!mine)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    message.senderName,
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Glass.muted(context)),
                  ),
                ),
              Text(message.text, style: TextStyle(fontSize: 14.5, height: 1.35, color: fg)),
              if (offer != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Glass.fill(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Counter-offer · ${offer.productName}',
                        style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${offer.revisedQuantity} × ${money(offer.revisedUnitPrice, decimals: 2)} = ${money(offer.revisedTotal)}',
                        style: TextStyle(fontWeight: FontWeight.w600, color: Glass.text(context)),
                      ),
                      const SizedBox(height: 8),
                      offer.status == 'Pending'
                          ? SizedBox(
                              height: 36,
                              child: FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: AppColors.successGreen),
                                onPressed: () => onAccept(offer.offerId),
                                child: const Text('Accept'),
                              ),
                            )
                          : StatusPill(offer.status, color: statusColor(offer.status)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.bottomRight,
                child: Text(
                  DateFormat('h:mm a').format(message.timestamp),
                  style: TextStyle(fontSize: 10.5, color: fg.withValues(alpha: 0.6)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
