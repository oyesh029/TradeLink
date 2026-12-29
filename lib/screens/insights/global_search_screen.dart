import 'package:flutter/material.dart';

import '../../core/api/pagination.dart';
import '../../core/performance/debouncer.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/layout/responsive_layout.dart';
import '../core/06_client_profile_screen.dart';
import '../core/07_supplier_directory_screen.dart';
import '../core/08_product_catalog_screen.dart';
import '../deal_cycle/09_inquiries_rfq_screen.dart';
import '../deal_cycle/13_order_details_screen.dart';
import '../finance/19_invoices_screen.dart';
import '../finance/29_letter_of_credit_screen.dart';
import '../logistics/14_shipment_tracking_screen.dart';
import '../logistics/15_documents_screen.dart';
import '../logistics/logistics_story_screen.dart';
import '../logistics/visual_showcase_studio_screen.dart';
import '../shell/modules_directory_sheet.dart';
import 'ai_assistant_screen.dart';

/// One search result: what it is, how to show it, where it leads.
class SearchHit {
  final String kind;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final WidgetBuilder open;

  const SearchHit({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.open,
  });
}

/// Searches every record in the workspace and the module list. Matching is
/// case-insensitive and every word of the query must appear somewhere in the
/// record ("noor 5531" finds order ORD-5531 for Al Noor Traders).
List<SearchHit> searchTrade(TradeState s, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return const [];
  bool matches(List<String> fields) {
    final haystack = fields.join(' ').toLowerCase();
    return words.every(haystack.contains);
  }

  return [
    for (final m in kTradeModules)
      if (matches([m.title, m.group, 'module']))
        SearchHit(
          kind: 'Module',
          title: m.title,
          subtitle: '${m.group} module',
          icon: m.icon,
          color: AppColors.tradeTeal,
          open: m.builder,
        ),
    for (final c in s.clients)
      if (matches([c.companyName, c.contactPerson, c.country, c.email, c.phone, c.role]))
        SearchHit(
          kind: 'Client',
          title: c.companyName,
          subtitle: '${c.role} · ${c.contactPerson} · ${c.country}',
          icon: Icons.people_outline_rounded,
          color: AppColors.oceanBlue,
          open: (_) => ClientProfileScreen(client: c),
        ),
    for (final o in s.orders)
      if (matches([o.orderNumber, o.buyerName, o.sellerName, o.productSummary, o.status]))
        SearchHit(
          kind: 'Order',
          title: '${o.orderNumber} · ${o.productSummary}',
          subtitle: '${o.buyerName} · ${compactMoney(o.orderValue)} · ${o.status}',
          icon: Icons.receipt_long_outlined,
          color: AppColors.tradeTeal,
          open: (_) => OrderDetailsScreen(order: o),
        ),
    for (final i in s.invoices)
      if (matches([i.invoiceNumber, i.clientName, i.status]))
        SearchHit(
          kind: 'Invoice',
          title: i.invoiceNumber,
          subtitle: '${i.clientName} · ${money(i.amount)} · ${i.status}',
          icon: Icons.description_outlined,
          color: AppColors.gold,
          open: (_) => const InvoicesScreen(),
        ),
    if (matches([
      s.activeShipment.containerNumber,
      s.activeShipment.blNumber,
      s.activeShipment.vesselName,
      s.activeShipment.originPort,
      s.activeShipment.destinationPort,
      'shipment container',
    ]))
      SearchHit(
        kind: 'Shipment',
        title: '${s.activeShipment.containerNumber} · ${s.activeShipment.vesselName}',
        subtitle: '${s.activeShipment.originPort} → ${s.activeShipment.destinationPort}',
        icon: Icons.directions_boat_outlined,
        color: AppColors.oceanBlue,
        open: (_) => const ShipmentTrackingScreen(),
      ),
    for (final d in s.documents)
      if (matches([d.title, d.fileName, d.category, d.orderNumber, d.status]))
        SearchHit(
          kind: 'Document',
          title: d.title,
          subtitle: '${d.category} · ${d.orderNumber} · ${d.status}',
          icon: Icons.folder_outlined,
          color: AppColors.tradeTeal,
          open: (_) => const DocumentsScreen(),
        ),
    for (final sp in s.suppliers)
      if (matches([sp.companyName, sp.country, sp.city, sp.category, sp.mainProducts]))
        SearchHit(
          kind: 'Supplier',
          title: sp.companyName,
          subtitle: '${sp.category} · ${sp.city}, ${sp.country}',
          icon: Icons.factory_outlined,
          color: AppColors.oceanBlue,
          open: (_) => const SupplierDirectoryScreen(),
        ),
    for (final p in s.products)
      if (matches([p.productName, p.sku, p.hsCode, p.category, p.supplierName]))
        SearchHit(
          kind: 'Product',
          title: p.productName,
          subtitle: '${p.sku} · HS ${p.hsCode} · ${p.supplierName}',
          icon: Icons.inventory_2_outlined,
          color: AppColors.gold,
          open: (_) => const ProductCatalogScreen(),
        ),
    for (final r in s.rfqs)
      if (matches([r.rfqNumber, r.buyerName, r.productName]))
        SearchHit(
          kind: 'Inquiry',
          title: '${r.rfqNumber} · ${r.productName}',
          subtitle: '${r.buyerName} · ${r.targetQuantity}',
          icon: Icons.mark_email_unread_outlined,
          color: AppColors.tradeTeal,
          open: (_) => const InquiriesRfqScreen(),
        ),
    for (final lc in s.lettersOfCredit)
      if (matches([lc.lcNumber, lc.issuingBank, lc.status]))
        SearchHit(
          kind: 'Letter of credit',
          title: lc.lcNumber,
          subtitle: '${lc.issuingBank} · ${compactMoney(lc.amount)} · ${lc.status}',
          icon: Icons.account_balance_outlined,
          color: AppColors.gold,
          open: (_) => const LetterOfCreditScreen(),
        ),
  ];
}

/// Search every client, order, invoice, shipment, document, supplier,
/// product, inquiry, letter of credit and module from one box.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final _controller = TextEditingController();
  final _debouncer = Debouncer(delay: const Duration(milliseconds: 220));
  static const int _pageSize = 20;
  String _query = '';
  int _visibleCount = _pageSize;

  @override
  void dispose() {
    _debouncer.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    if (value.isEmpty) {
      _debouncer.cancel();
      setState(() {
        _query = '';
        _visibleCount = _pageSize;
      });
      return;
    }
    setState(() {}); // keep clear button responsive
    _debouncer.run(() {
      if (!mounted) return;
      setState(() {
        _query = value;
        _visibleCount = _pageSize;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final allHits = searchTrade(TradeStateInherited.of(context), _query);
    final page = PageResult.fromList(
      allHits,
      PageRequest(pageSize: _visibleCount, offset: 0),
    );
    return GlassScaffold(
      title: 'Search',
      body: AdaptiveContentFrame(
        maxWidth: 880,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _onChanged,
                decoration: InputDecoration(
                  hintText: 'Clients, orders, invoices, containers…',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _controller.text.isEmpty && _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _debouncer.cancel();
                            setState(() {
                              _controller.clear();
                              _query = '';
                              _visibleCount = _pageSize;
                            });
                          },
                        ),
                ),
              ),
            ),
            Expanded(
              child: _query.trim().isEmpty
                  ? ListView(
                      padding: Glass.pagePadding,
                      children: [
                        const SectionHeader('Quick search'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final term in const [
                              'Orders',
                              'Invoices',
                              'Shipment',
                              'Suppliers',
                              'Documents',
                              'HS',
                              'LC',
                            ])
                              ActionChip(
                                label: Text(term, style: const TextStyle(fontSize: 12.5)),
                                onPressed: () {
                                  _debouncer.cancel();
                                  setState(() {
                                    _controller.text = term;
                                    _controller.selection = TextSelection.collapsed(offset: term.length);
                                    _query = term;
                                    _visibleCount = _pageSize;
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        const SectionHeader('Smart tools'),
                        GlassTile(
                          icon: Icons.auto_awesome_rounded,
                          color: AppColors.tradeTeal,
                          title: 'Ask TradeLink AI',
                          subtitle: 'Laws, HS codes, Incoterms, LC rules & live workspace',
                          trailing: Icon(Icons.chevron_right_rounded, color: Glass.muted(context)),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiAssistantScreen())),
                        ),
                        GlassTile(
                          icon: Icons.movie_filter_outlined,
                          color: AppColors.oceanBlue,
                          title: '4-Act Trade Journey',
                          subtitle: 'Sharp animated crane, truck, airplane & ocean vessel',
                          trailing: Icon(Icons.chevron_right_rounded, color: Glass.muted(context)),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LogisticsStoryScreen())),
                        ),
                        GlassTile(
                          icon: Icons.blur_on_rounded,
                          color: AppColors.gold,
                          title: 'Render Studio',
                          subtitle: 'PBR, HDRI lighting, volumetric fog, particles & grading',
                          trailing: Icon(Icons.chevron_right_rounded, color: Glass.muted(context)),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VisualShowcaseStudioScreen())),
                        ),
                      ],
                    )
                  : allHits.isEmpty
                      ? ListView(
                          padding: Glass.pagePadding,
                          children: [
                            EmptyState(
                              icon: Icons.search_off_rounded,
                              title: 'No matching results',
                              message: 'Nothing matches "${_query.trim()}"',
                              actionLabel: 'Clear Search',
                              onAction: () {
                                _debouncer.cancel();
                                setState(() {
                                  _controller.clear();
                                  _query = '';
                                  _visibleCount = _pageSize;
                                });
                              },
                            ),
                            const SizedBox(height: 8),
                            GlassTile(
                              icon: Icons.auto_awesome_rounded,
                              color: AppColors.tradeTeal,
                              title: 'Ask TradeLink AI about "${_query.trim()}"',
                              subtitle: 'Get an instant answer on regulations, HS codes & docs',
                              trailing: Icon(Icons.arrow_forward_rounded, color: Glass.accent(context)),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const AiAssistantScreen()),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: Glass.pagePadding,
                          itemCount: page.items.length + 1 + (page.hasMore ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Text(
                                  '${allHits.length} result${allHits.length == 1 ? '' : 's'}',
                                  style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                                ),
                              );
                            }
                            if (page.hasMore && index == page.items.length + 1) {
                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: OutlinedButton(
                                  onPressed: () => setState(() => _visibleCount += _pageSize),
                                  child: Text('Load more (${allHits.length - page.items.length} remaining)'),
                                ),
                              );
                            }
                            final h = page.items[index - 1];
                            return GlassTile(
                              icon: h.icon,
                              color: h.color,
                              title: h.title,
                              subtitle: '${h.kind} · ${h.subtitle}',
                              trailing: Icon(Icons.chevron_right_rounded, color: Glass.muted(context)),
                              onTap: () => Navigator.push(context, MaterialPageRoute(builder: h.open)),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
