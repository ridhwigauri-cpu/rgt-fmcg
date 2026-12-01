import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Admin: payment approval. Executive: apni bheji hui collections.
class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});
  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final _session = AppSession.instance;
  String _status = 'pending';
  List<LedgerEntry> _entries = [];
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
      final raw = await _session.api.payments(status: _status);
      setState(() {
        _entries = raw.map((e) => LedgerEntry(asMap(e))).toList();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _approve(LedgerEntry e) async {
    try {
      await _session.api.approvePayment(e.id);
      await _load();
      if (mounted) showSnack(context, 'Payment approve ho gaya — account me credit ho gaya');
    } catch (err) {
      if (mounted) showSnack(context, '$err', error: true);
    }
  }

  Future<void> _reject(LedgerEntry e) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject karne ki wajah'),
        content: TextField(
            controller: reason, decoration: const InputDecoration(labelText: 'Reason')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reject')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _session.api.rejectPayment(e.id, reason: reason.text.trim());
      await _load();
      if (mounted) showSnack(context, 'Entry reject kar di');
    } catch (err) {
      if (mounted) showSnack(context, '$err', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_session.isAdmin ? 'Payment Approval' : 'Collections'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final f in const [
                    ['pending', 'Pending'],
                    ['approved', 'Approved'],
                    ['rejected', 'Rejected'],
                    ['all', 'Sab'],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f[1]),
                        selected: _status == f[0],
                        showCheckmark: false,
                        onSelected: (_) {
                          setState(() => _status = f[0]);
                          _load();
                        },
                        labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _status == f[0] ? Colors.white : const Color(0xFF48574E)),
                        selectedColor: Rgt.primary,
                        backgroundColor: Colors.white,
                        side: BorderSide(color: _status == f[0] ? Rgt.primary : Rgt.line),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? ErrorView(_error!, onRetry: _load)
                    : _entries.isEmpty
                        ? const EmptyView('Koi entry nahi', icon: Icons.payments_outlined)
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(12),
                              itemCount: _entries.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (context, i) => _card(_entries[i]),
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _card(LedgerEntry e) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.shopName.isEmpty ? e.customerName : e.shopName,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    Text(
                        '${e.customerName} · ${e.mode}${e.orderNo.isEmpty ? '' : ' · ${e.orderNo}'}',
                        style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                    Text(prettyDateTime(e.createdAt),
                        style: const TextStyle(fontSize: 10.5, color: Rgt.muted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${e.isDebit ? '' : '-'}${money(e.amount)}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 4),
                  StatusChip(e.status),
                ],
              ),
            ],
          ),
          if (_session.isAdmin && e.status == 'pending') ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 36)),
                    onPressed: () => _approve(e),
                    child: const Text('Approve'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _reject(e),
                    child: const Text('Reject', style: TextStyle(color: Rgt.red)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
