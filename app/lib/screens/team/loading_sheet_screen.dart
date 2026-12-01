import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class LoadingSheetScreen extends StatefulWidget {
  const LoadingSheetScreen({super.key});
  @override
  State<LoadingSheetScreen> createState() => _LoadingSheetScreenState();
}

class _LoadingSheetScreenState extends State<LoadingSheetScreen> {
  final _session = AppSession.instance;
  Map<String, dynamic>? _data;
  List<String> _routes = [];
  String _route = '';
  String _date = '';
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
      final data = await _session.api.loadingSheet(date: _date, route: _route);
      setState(() {
        _data = data;
        _routes = (data['routes'] as List?)?.map((e) => '$e').toList() ?? [];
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
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (picked == null) return;
    setState(() {
      _date =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    });
    _load();
  }

  Future<void> _copySheet() async {
    final groups = asList(_data?['groups']);
    final buffer = StringBuffer('RGT The Smart Choice — Loading Sheet\n\n');
    for (final g in groups) {
      buffer.writeln('Route ${g['route']} (${g['order_count']} order, ${money(g['total_amount'])})');
      for (final o in asList(g['orders'])) {
        buffer.writeln('  ${o['shop_name']} · ${o['order_no']} · ${money(o['total'])}');
      }
      buffer.writeln('  Maal:');
      for (final t in asList(g['item_totals'])) {
        buffer.writeln('    ${t['name']} — ${t['qty']} ${t['unit']}');
      }
      buffer.writeln();
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (mounted) showSnack(context, 'Loading sheet copy ho gayi');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Loading Sheet'),
        actions: [
          IconButton(onPressed: _copySheet, icon: const Icon(Icons.copy_all_outlined)),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _route.isEmpty ? null : _route,
                    decoration: const InputDecoration(labelText: 'Route', isDense: true),
                    hint: const Text('Sab routes'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Sab routes')),
                      for (final r in _routes)
                        DropdownMenuItem(value: r, child: Text(r)),
                    ],
                    onChanged: (v) {
                      setState(() => _route = v ?? '');
                      _load();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: _pickDate,
                  child: Text(_date.isEmpty ? 'Date' : prettyDate(_date)),
                ),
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
      ),
    );
  }

  Widget _body() {
    final groups = asList(_data?['groups']);
    if (groups.isEmpty) {
      return const EmptyView(
        'Ready ya Loaded status me koi order nahi hai.\nOrder Box se order "Ready" karein.',
        icon: Icons.local_shipping_outlined,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (final g in groups) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Route ${g['route']}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15)),
                      ),
                      Text('${g['order_count']} order · ${money(g['total_amount'])}',
                          style: const TextStyle(fontSize: 11.5, color: Rgt.muted)),
                    ],
                  ),
                  const Divider(height: 18),
                  for (final o in asList(g['orders']))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${o['shop_name']}',
                                    style: const TextStyle(
                                        fontSize: 13, fontWeight: FontWeight.w600)),
                                Text('${o['phone']} · ${o['order_no']}',
                                    style:
                                        const TextStyle(fontSize: 11, color: Rgt.muted)),
                              ],
                            ),
                          ),
                          Text(money(o['total']),
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  const Text('VEHICLE ME LOAD KARNE KA MAAL',
                      style: TextStyle(
                          fontSize: 10, letterSpacing: .8, color: Rgt.muted)),
                  const SizedBox(height: 6),
                  for (final t in asList(g['item_totals']))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(
                              child: Text('${t['name']}',
                                  style: const TextStyle(fontSize: 12.5))),
                          Text('${t['qty']} ${t['unit']}',
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
