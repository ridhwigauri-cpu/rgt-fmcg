import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'invoice_screen.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});
  final int orderId;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  final _session = AppSession.instance;
  Order? _order;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  static const _actionLabel = {
    'confirmed': 'Call & Confirm',
    'ready': 'Order Ready',
    'loaded': 'Vehicle me Load',
    'delivered': 'Delivered + Sale Update',
    'cancelled': 'Cancel Order',
  };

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
      final data = await _session.api.order(widget.orderId);
      setState(() {
        _order = Order(data);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _changeStatus(String status) async {
    if (status == 'cancelled') {
      final ok = await confirmDialog(context, 'Order cancel', 'Order cancel karna hai?');
      if (!ok) return;
    }
    setState(() => _busy = true);
    try {
      await _session.api.changeStatus(widget.orderId, status);
      await _load();
      if (mounted) showSnack(context, 'Status update ho gaya');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _collectPayment() async {
    final o = _order!;
    final amount = TextEditingController(text: o.due.toStringAsFixed(2));
    String mode = 'cash';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Payment collect'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount ₹'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: mode,
                decoration: const InputDecoration(labelText: 'Mode'),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'upi', child: Text('UPI')),
                  DropdownMenuItem(value: 'bank', child: Text('Bank transfer')),
                  DropdownMenuItem(value: 'cheque', child: Text('Cheque')),
                ],
                onChanged: (v) => setSt(() => mode = v ?? 'cash'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final res = await _session.api
          .collectPayment(widget.orderId, double.tryParse(amount.text) ?? 0, mode: mode);
      await _load();
      if (mounted) showSnack(context, '${res['message'] ?? 'Payment bheja gaya'}');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _sendWhatsApp(String template) async {
    try {
      final res = await _session.api.notifyCustomer(widget.orderId, template);
      final text = '${res['message'] ?? ''}';
      final sent = res['status'] == 'sent';
      if (sent) {
        if (mounted) showSnack(context, 'WhatsApp message bhej diya');
        return;
      }
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('WhatsApp message'),
          content: SingleChildScrollView(child: Text(text)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Band karein')),
            FilledButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) showSnack(context, 'Message copy ho gaya — WhatsApp me paste karein');
              },
              child: const Text('Copy karein'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_order?.orderNo ?? 'Order'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(_error!, onRetry: _load)
              : _body(_order!),
    );
  }

  Widget _body(Order o) {
    final steps = [
      ['Order mila', o.createdAt],
      ['Customer se confirm', o.confirmedAt],
      ['Order ready (packed)', o.readyAt],
      ['Vehicle me load', o.loadedAt],
      ['Delivered + sale update', o.deliveredAt],
    ];
    final doneIndex = ['placed', 'confirmed', 'ready', 'loaded', 'delivered'].indexOf(o.status);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(o.shopName.isEmpty ? o.customerName : o.shopName,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        Text('${o.customerName} · ${o.phone}',
                            style: const TextStyle(fontSize: 12, color: Rgt.muted)),
                        if (o.executiveName.isNotEmpty)
                          Text('Executive: ${o.executiveName}',
                              style: const TextStyle(fontSize: 12, color: Rgt.muted)),
                      ],
                    ),
                  ),
                  StatusChip(o.status),
                ],
              ),
              const Divider(height: 20),
              for (var i = 0; i < steps.length; i++)
                _timelineRow(steps[i][0], steps[i][1], o.status != 'cancelled' && i <= doneIndex),
              if (o.status == 'cancelled')
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Cancel: ${o.cancelReason}',
                      style: const TextStyle(fontSize: 12, color: Rgt.red)),
                ),
            ],
          ),
        ),
        const SectionTitle('Items'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              for (final it in o.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(it.name,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600)),
                            Text('${it.qty.toStringAsFixed(0)} × ${money(it.price)} · ${it.unit}',
                                style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                          ],
                        ),
                      ),
                      Text(money(it.lineTotal),
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SectionTitle('Bill'),
        AppCard(
          child: Column(
            children: [
              InfoRow('Subtotal', money(o.subtotal)),
              if (o.offerDiscount > 0) InfoRow('Offer discount', '- ${money(o.offerDiscount)}'),
              if (o.manualDiscount > 0) InfoRow('Manual discount', '- ${money(o.manualDiscount)}'),
              const Divider(height: 16),
              InfoRow('Total', money(o.total), bold: true),
              if (o.taxTotal > 0) ...[
                InfoRow('Isme GST', money(o.taxTotal)),
                InfoRow('Taxable value', money(o.taxableValue)),
              ],
              if (o.paid > 0) InfoRow('Received', money(o.paid)),
              if (o.due > 0) InfoRow('Balance due', money(o.due), valueColor: Rgt.red),
              if (o.invoiceNo.isNotEmpty) InfoRow('Invoice', o.invoiceNo),
            ],
          ),
        ),
        if (o.notes.isNotEmpty) ...[
          const SizedBox(height: 10),
          AppCard(
            child: Text('Note: ${o.notes}',
                style: const TextStyle(fontSize: 12.5, color: Rgt.muted)),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => InvoiceScreen(orderId: o.id))),
              icon: const Icon(Icons.receipt_long, size: 18),
              label: const Text('GST invoice'),
            ),
            if (_session.isCustomer && o.status == 'placed')
              OutlinedButton(
                onPressed: _busy ? null : () => _changeStatus('cancelled'),
                child: const Text('Cancel order', style: TextStyle(color: Rgt.red)),
              ),
            if (!_session.isCustomer) ...[
              OutlinedButton.icon(
                onPressed: () => _sendWhatsApp(o.status),
                icon: const Icon(Icons.chat_outlined, size: 18),
                label: const Text('WhatsApp update'),
              ),
              OutlinedButton(
                onPressed: () => _sendWhatsApp('due'),
                child: const Text('Baki reminder'),
              ),
              if (o.status == 'delivered' && o.due > 0)
                OutlinedButton(
                  onPressed: _collectPayment,
                  child: const Text('Payment collect'),
                ),
            ],
          ],
        ),
        if (!_session.isCustomer && o.nextAllowed.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('Agla step',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Rgt.muted)),
          const SizedBox(height: 8),
          for (final s in o.nextAllowed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: s == 'delivered'
                        ? Rgt.accent
                        : s == 'cancelled'
                            ? Rgt.redSoft
                            : Rgt.primary,
                    foregroundColor: s == 'cancelled' ? Rgt.red : Colors.white),
                onPressed: _busy ? null : () => _changeStatus(s),
                child: Text(_actionLabel[s] ?? s),
              ),
            ),
        ],
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _timelineRow(String label, String time, bool done) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 14,
            height: 14,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: done ? Rgt.primary : Rgt.line,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: done ? FontWeight.w700 : FontWeight.w400,
                        color: done ? Rgt.ink : Rgt.muted)),
                if (time.isNotEmpty)
                  Text(prettyDateTime(time),
                      style: const TextStyle(fontSize: 11, color: Rgt.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
