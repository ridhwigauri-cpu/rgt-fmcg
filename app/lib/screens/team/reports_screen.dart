import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Reports'),
          bottom: const TabBar(
            labelColor: Rgt.primary,
            indicatorColor: Rgt.primary,
            tabs: [
              Tab(text: 'Daily'),
              Tab(text: 'Sale register'),
              Tab(text: 'Stock'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_DailyTab(), _RegisterTab(), _StockTab()],
        ),
      ),
    );
  }
}

class _DailyTab extends StatefulWidget {
  const _DailyTab();
  @override
  State<_DailyTab> createState() => _DailyTabState();
}

class _DailyTabState extends State<_DailyTab> {
  final _session = AppSession.instance;
  String _date = todayIso();
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _session.api.dailyReport(_date);
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() {
      _date =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(child: Text(prettyDate(_date),
                  style: const TextStyle(fontWeight: FontWeight.w700))),
              OutlinedButton(onPressed: _pickDate, child: const Text('Date badlein')),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? ErrorView(_error!, onRetry: _load)
                  : _body(),
        ),
      ],
    );
  }

  Widget _body() {
    final d = _data ?? {};
    final byExec = asList(d['by_executive']);
    final top = asList(d['top_products']);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Row(
            children: [
              Expanded(
                  child: StatCard(
                      label: 'Sale (delivered)', value: money(_n(d['sales_amount'])), dark: true)),
              const SizedBox(width: 10),
              Expanded(
                  child: StatCard(label: 'Collection', value: money(_n(d['collections'])))),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: StatCard(label: 'Orders', value: '${_n(d['orders_placed']).toInt()}')),
              const SizedBox(width: 10),
              Expanded(
                  child: StatCard(
                      label: 'Delivered', value: '${_n(d['orders_delivered']).toInt()}')),
              const SizedBox(width: 10),
              Expanded(
                  child: StatCard(
                      label: 'Target %', value: '${_n(d['target_achieved_pct']).toStringAsFixed(0)}%')),
            ],
          ),
          if (byExec.isNotEmpty) ...[
            const SectionTitle('Executive wise'),
            AppCard(
              child: Column(
                children: [
                  for (final e in byExec)
                    InfoRow('${e['name']} (${e['orders']} order)', money(_n(e['amount']))),
                ],
              ),
            ),
          ],
          if (top.isNotEmpty) ...[
            const SectionTitle('Top products'),
            AppCard(
              child: Column(
                children: [
                  for (final p in top)
                    InfoRow('${p['name']} · ${_n(p['qty']).toStringAsFixed(0)}',
                        money(_n(p['amount']))),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  num _n(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;
}

class _RegisterTab extends StatefulWidget {
  const _RegisterTab();
  @override
  State<_RegisterTab> createState() => _RegisterTabState();
}

class _RegisterTabState extends State<_RegisterTab> {
  final _session = AppSession.instance;
  String _from = todayIso();
  String _to = todayIso();
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _session.api.saleRegister(_from, _to);
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _pick(bool isFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    final iso =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() {
      if (isFrom) {
        _from = iso;
      } else {
        _to = iso;
      }
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = asList(_data?['rows']);
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                    onPressed: () => _pick(true), child: Text('From ${prettyDate(_from)}')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                    onPressed: () => _pick(false), child: Text('To ${prettyDate(_to)}')),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? ErrorView(_error!, onRetry: _load)
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        AppCard(
                          child: InfoRow('Total sale',
                              money(num.tryParse('${_data?['total_sale'] ?? 0}') ?? 0),
                              bold: true),
                        ),
                        const SizedBox(height: 10),
                        for (final o in rows)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AppCard(
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${o['order_no']}',
                                            style: const TextStyle(
                                                fontSize: 12.5, fontWeight: FontWeight.w700)),
                                        Text(
                                            '${o['shop_name'] ?? o['customer_name']} · ${prettyDate('${o['created_at']}')}',
                                            style: const TextStyle(
                                                fontSize: 11, color: Rgt.muted)),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(money(num.tryParse('${o['total']}') ?? 0),
                                          style: const TextStyle(
                                              fontSize: 12.5, fontWeight: FontWeight.w700)),
                                      const SizedBox(height: 3),
                                      StatusChip('${o['status']}'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 24),
                      ],
                    ),
        ),
      ],
    );
  }
}

class _StockTab extends StatefulWidget {
  const _StockTab();
  @override
  State<_StockTab> createState() => _StockTabState();
}

class _StockTabState extends State<_StockTab> {
  final _session = AppSession.instance;
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _session.api.stockReport();
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _verify(Product p) async {
    final counted = TextEditingController(text: p.stockQty.toStringAsFixed(0));
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Stock verify — ${p.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('System stock: ${p.stockQty.toStringAsFixed(0)}',
                style: const TextStyle(fontSize: 12.5, color: Rgt.muted)),
            const SizedBox(height: 10),
            TextField(
                controller: counted,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Physical count')),
            const SizedBox(height: 10),
            TextField(
                controller: note, decoration: const InputDecoration(labelText: 'Note')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Verify')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final res = await _session.api.stockVerify(p.id, double.tryParse(counted.text) ?? 0,
          note: note.text.trim());
      await _load();
      if (mounted) showSnack(context, 'Verify ho gaya. Difference: ${res['diff']}');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorView(_error!, onRetry: _load);
    final products = asList(_data?['products']).map((e) => Product(e)).toList();
    final totalValue = num.tryParse('${_data?['total_stock_value'] ?? 0}') ?? 0;
    final low = asList(_data?['low_stock']);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Row(
            children: [
              Expanded(child: StatCard(label: 'Stock value', value: money(totalValue), dark: true)),
              const SizedBox(width: 10),
              Expanded(child: StatCard(label: 'Low stock items', value: '${low.length}')),
            ],
          ),
          const SectionTitle('Verify karein'),
          for (final p in products)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name,
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w600)),
                          Text('Stock ${p.stockQty.toStringAsFixed(0)} · Reserved ${p.reserved.toStringAsFixed(0)}',
                              style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 32)),
                      onPressed: () => _verify(p),
                      child: const Text('Verify', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
