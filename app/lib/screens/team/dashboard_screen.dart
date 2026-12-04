import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/field_service.dart';
import '../shared/order_detail_screen.dart';
import 'beats_screen.dart';
import 'tracking_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _session = AppSession.instance;
  Map<String, dynamic>? _data;
  Map<String, dynamic>? _field;
  List<Beat> _beats = [];
  BeatVisit? _beat;
  bool _fieldBusy = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _loadField();
  }

  Future<void> _loadField() async {
    if (!_session.isExecutive) return;
    try {
      final duty = await _session.api.dutyStatus();
      final beatRes = await _session.api.currentBeat();
      final beats = await _session.api.beats(activeOnly: true);
      if (!mounted) return;
      setState(() {
        _field = duty;
        final raw = beatRes['beat'];
        _beat = raw is Map ? BeatVisit(Map<String, dynamic>.from(raw)) : null;
        _beats = beats.map((e) => Beat(asMap(e))).toList();
      });
      if (duty['on_duty'] == true) {
        FieldService.instance.startTracking();
      } else {
        FieldService.instance.stopTracking();
      }
    } catch (_) {}
  }

  Future<void> _toggleDuty() async {
    final on = _field?['on_duty'] == true;
    setState(() => _fieldBusy = true);
    try {
      await _session.api.setDuty(on ? 'stop' : 'start');
      if (on) {
        FieldService.instance.stopTracking();
      } else {
        FieldService.instance.startTracking();
      }
      await _loadField();
      if (mounted) showSnack(context, on ? 'Duty band ho gayi' : 'Duty chalu — location bhejna shuru');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _fieldBusy = false);
    }
  }

  Future<void> _pickBeat() async {
    if (_beats.isEmpty) {
      if (mounted) showSnack(context, 'Admin ne koi beat nahi banaya', error: true);
      return;
    }
    final chosen = await showModalBottomSheet<Beat>(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Beat select karein',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          for (final b in _beats)
            ListTile(
              leading: const Icon(Icons.route_outlined, color: Rgt.primary),
              title: Text(b.name),
              subtitle: Text(b.subtitle, style: const TextStyle(fontSize: 11.5)),
              onTap: () => Navigator.pop(ctx, b),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    try {
      await _session.api.selectBeat(chosen.id);
      await _loadField();
      if (mounted) showSnack(context, 'Beat: ${chosen.name}');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Widget _fieldCard() {
    final on = _field?['on_duty'] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(on ? 'Duty ON' : 'Duty OFF',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: on ? Rgt.primary : Rgt.muted)),
                      Text(
                          on
                              ? 'Location har 90 second par admin ko ja rahi hai'
                              : 'Duty chalu karein taaki admin ko movement dikhe',
                          style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                    ],
                  ),
                ),
                Switch(
                  value: on,
                  onChanged: _fieldBusy ? null : (_) => _toggleDuty(),
                ),
              ],
            ),
            const Divider(height: 18),
            Row(
              children: [
                const Icon(Icons.route_outlined, size: 16, color: Rgt.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _beat == null ? 'Beat select nahi kiya' : 'Beat: ${_beat!.beatName}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(onPressed: _pickBeat, child: const Text('Beat badlein')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _trackingCard() {
    final rows = asList(_data?['exec_tracking']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Executive live tracking',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const TrackingScreen())),
                  child: const Text('Poora dekhein'),
                ),
              ],
            ),
            if (rows.isEmpty)
              const Text('Koi executive nahi', style: TextStyle(fontSize: 12, color: Rgt.muted))
            else
              for (final r in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(Icons.circle,
                          size: 8,
                          color: asMap(r)['on_duty'] == true ? Rgt.accent : Rgt.line),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${r['name']} · ${r['beat_name'] ?? 'no beat'} · ${r['km_today']} km',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                      Text(
                        r['last_seen'] == null ? '-' : prettyDateTime('${r['last_seen']}'),
                        style: const TextStyle(fontSize: 10.5, color: Rgt.muted),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const BeatsScreen())),
              icon: const Icon(Icons.route_outlined, size: 16),
              label: const Text('Beat plan manage karein'),
            ),
          ],
        ),
      ),
    );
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
            Text(
                _session.isAdmin
                    ? 'Admin · RGT The Smart Choice'
                    : 'Sales Executive · RGT The Smart Choice',
                style: const TextStyle(fontSize: 10.5, color: Rgt.muted, letterSpacing: .3)),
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
      _fieldCard(),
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
      _trackingCard(),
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
