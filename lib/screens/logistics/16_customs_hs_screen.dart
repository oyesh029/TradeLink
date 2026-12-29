import 'package:flutter/material.dart';

import '../../core/performance/debouncer.dart';
import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../viewmodels/customs_hs_view_model.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/skeleton_loader.dart';

/// Module 16: HS classification, a duty estimate and the clearance checklist.
class CustomsHsScreen extends StatefulWidget {
  const CustomsHsScreen({super.key});

  @override
  State<CustomsHsScreen> createState() => _CustomsHsScreenState();
}

class _CustomsHsScreenState extends State<CustomsHsScreen> {
  double _cifValue = 50000;

  void _pickHsCode() {
    final state = TradeStateInherited.of(context);
    showGlassSheet<void>(
      context,
      title: 'HS code lookup',
      builder: (sheetContext) => _HsSearch(
        onSelected: (code) {
          state.selectHsCode(code);
          Navigator.pop(sheetContext);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final hs = state.verifiedHsCode;
    final checklist = state.customsChecklist;
    final duty = _cifValue * hs.totalDutyPct / 100;
    final done = checklist.where((c) => c.isChecked).length;

    return GlassScaffold(
      title: 'Customs',
      subtitle: 'HS ${hs.hsCode}',
      actions: [
        GlassIconButton(icon: Icons.search_rounded, tooltip: 'Find HS code', onPressed: _pickHsCode),
      ],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          GlassCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Estimated duties', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                const SizedBox(height: 6),
                Text(
                  money(duty),
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -1, color: Glass.text(context)),
                ),
                const SizedBox(height: 2),
                Text(
                  '${hs.totalDutyPct.toStringAsFixed(1)}% of ${money(_cifValue)} CIF',
                  style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                ),
                Slider(
                  value: _cifValue,
                  min: 5000,
                  max: 500000,
                  divisions: 99,
                  onChanged: (v) => setState(() => _cifValue = v),
                ),
                Text(hs.description, style: TextStyle(fontSize: 13, height: 1.4, color: Glass.muted(context))),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SectionHeader('Clearance checklist · $done/${checklist.length}'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < checklist.length; i++)
                  CheckboxListTile(
                    value: checklist[i].isChecked,
                    onChanged: (_) => state.toggleComplianceItem(i),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(checklist[i].title, style: const TextStyle(fontSize: 14)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Searches the tariff catalogue: Supabase `hs_codes` when online, otherwise
/// the bundled catalogue.
class _HsSearch extends StatefulWidget {
  final ValueChanged<HsCodeModel> onSelected;
  const _HsSearch({required this.onSelected});

  @override
  State<_HsSearch> createState() => _HsSearchState();
}

class _HsSearchState extends State<_HsSearch> {
  final _debouncer = Debouncer(delay: const Duration(milliseconds: 280));
  final CustomsHsViewModel _vm = CustomsHsViewModel();
  List<HsCodeModel> _results = const [];
  bool _loading = false;
  int _query = 0;

  @override
  void dispose() {
    _vm.dispose();
    _debouncer.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_results.isEmpty && !_loading) _search('');
  }

  Future<void> _search(String text) async {
    final ticket = ++_query;
    final state = TradeStateInherited.of(context);
    setState(() => _loading = true);
    final results = await _vm.search(
      text,
      localFallback: state.searchLocalHsCodes,
    );
    if (!mounted || ticket != _query) return;
    setState(() {
      _results = results;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Code or product, e.g. 8517 or rice',
            prefixIcon: Icon(Icons.search_rounded),
          ),
          onChanged: (v) => _debouncer.run(() {
            if (mounted) _search(v);
          }),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: _loading
              ? const SkeletonList(itemCount: 4, padding: EdgeInsets.zero, tileHeight: 62)
              : _results.isEmpty
                  ? const EmptyState(icon: Icons.search_off_rounded, message: 'No matching HS codes')
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final h in _results)
                          GlassTile(
                            icon: Icons.qr_code_2_rounded,
                            title: h.hsCode,
                            subtitle: '${h.description} · ${h.totalDutyPct.toStringAsFixed(1)}% total',
                            onTap: () => widget.onSelected(h),
                          ),
                      ],
                    ),
        ),
      ],
    );
  }
}
