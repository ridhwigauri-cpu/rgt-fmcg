import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../shared/order_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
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
      final data = await _session.api.dashboard();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(8),
          child: BrandLogo(markOnly: true, height: 30),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Namaste, ${_session.displayName}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            Text(_session.isAdmin ? 'Admin' : 'Sales Executive',
                style: const TextStyle(fontSize: 10.5, color: Rgt.muted, letterSpacing: .5)),
          ],
        ),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(_error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: _session.isAdmin ? _adminBody() : _execBody(),
                  ),
                ),
    );
  }

  List<Widget> _execBody() {
    final d = _data ?? {};
    final counts = asMap(d['status_counts']);
    final low = asList(d['low_stock']);
    final pending = asMap(d['pending_payments']);
    return [
      Row(
        children: [
          Expanded(
              child: StatCard(
                  label: 'Aaj ki sale',
                  value: money(_num(d['my_sales_today'])),
                  dark: true)),
          const SizedBox(width: 10),
          Expanded(
              child: StatCard(
                  label: 'Aaj ka target',
                  value: money(_num(d['target_today'])))),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(child: StatCard(label: 'Naye order', value: '${counts['placed'] ?? 0}')),
          const SizedBox(width: 10),
          Expanded(
              child: StatCard(
                  label: 'Delivery pending',
                  value: '${_num(counts['ready']) + _num(counts['loaded'])}')),
          const SizedBox(width: 10),
          Expanded(
              child: StatCard(
                  label: 'Payment pending',
                  value: '${_num(pending['count'])}')),
        ],
      ),
      const SectionTitle('Aaj ka kaam'),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            _Step(1, 'Order Box kholo, naye order dekho'),
            _Step(2, 'Customer ko call karke confirm karo'),
            _Step(3, 'Order ready karke vehicle me load karo'),
            _Step(4, 'Delivery ke baad cash collect karo'),
            _Step(5, 'Payment submit karo — admin approve karega'),
          ],
        ),
      ),
      if (low.isNotEmpty) ...[
        const SectionTitle('Low stock'),
        AppCard(
          child: Column(
            children: [
              for (final p in low)
                InfoRow('${p['name']}',
                    '${(p['stock_qty'] as num?)?.toStringAsFixed(0) ?? 0} bacha',
                    valueColor: Rgt.red),
            ],
          ),
        ),
      ],
      const SizedBox(height: 24),
    ];
  }

  List<Widget> _adminBody() {
    final d = _data ?? {};
    final counts = asMap(d['status_counts']);
    final pending = asMap(d['pending_payments']);
    final low = asList(d['low_stock']);
    final recent = asList(d['recent_orders']);
    return [
      Row(
        children: [
          Expanded(
              child: StatCard(
                  label: 'Aaj ki sale', value: money(_num(d['sales_today'])), dark: true)),
          const SizedBox(width: 10),
          Expanded(
              child: StatCard(
                  label: 'Aaj ka target',
                  value: money(_num(d['target_today'])),
                  sub: '${_num(d['target_pct'])}% achieved')),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
              child: StatCard(label: 'Aaj collection', value: money(_num(d['collections_today'])))),
          const SizedBox(width: 10),
          Expanded(
              child: StatCard(
                  label: 'Total outstanding', value: money(_num(d['outstanding_total'])))),
        ],
      ),
      const SizedBox(height: 10),
      StatCard(
        label: 'Approval pending',
        value: '${_num(pending['count'])}',
        sub: money(_num(pending['amount'])),
      ),
      const SectionTitle('Order pipeline'),
      AppCard(
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in const [
              ['placed', 'Naye'],
              ['confirmed', 'Confirmed'],
              ['ready', 'Ready'],
              ['loaded', 'Loaded'],
              ['delivered', 'Delivered'],
            ])
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                    color: const Color(0xFFEEF2EE),
                    borderRadius: BorderRadius.circular(20)),
                child: Text('${entry[1]}: ${counts[entry[0]] ?? 0}',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
          ],
        ),
      ),
      if (low.isNotEmpty) ...[
        const SectionTitle('Low stock'),
        AppCard(
          child: Column(
            children: [
              for (final p in low.take(6))
                InfoRow('${p['name']}',
                    '${(p['stock_qty'] as num?)?.toStringAsFixed(0) ?? 0}',
                    valueColor: Rgt.red),
            ],
          ),
        ),
      ],
      const SectionTitle('Recent orders'),
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final o in recent)
              ListTile(
                dense: true,
                title: Text('${o['order_no']} · ${o['customer_name']}',
                    style: const TextStyle(fontSize: 13)),
                subtitle: Text(money(_num(o['total'])),
                    style: const TextStyle(fontSize: 12)),
                trailing: StatusChip('${o['status']}'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => OrderDetailScreen(orderId: _num(o['id']).toInt()))),
              ),
          ],
        ),
      ),
      const SizedBox(height: 24),
    ];
  }

  num _num(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;
}

class _Step extends StatelessWidget {
  const _Step(this.index, this.text);
  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          CircleAvatar(
            radius: 10,
            backgroundColor: Rgt.primarySoft,
            child: Text('$index',
                style: const TextStyle(
                    fontSize: 10, fontWeight: FontWeight.w800, color: Rgt.primary)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
        ],
      ),
    );
  }
}
