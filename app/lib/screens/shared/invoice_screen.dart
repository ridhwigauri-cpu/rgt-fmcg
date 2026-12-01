import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class InvoiceScreen extends StatefulWidget {
  const InvoiceScreen({super.key, required this.orderId});
  final int orderId;

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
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
      final data = await _session.api.invoice(widget.orderId);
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
      appBar: AppBar(title: const Text('Tax Invoice')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(_error!, onRetry: _load)
              : _invoice(),
    );
  }

  Widget _invoice() {
    final order = Order(asMap(_data?['order']));
    final company = asMap(_data?['company']);
    final customer = asMap(_data?['customer']);
    final items = asList(_data?['items']).map((e) => OrderItem(e)).toList();
    final gstin = '${company['gstin'] ?? ''}';

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${company['brand_name'] ?? 'RGT The Smart Choice'}',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w900)),
                        Text('${company['company_name'] ?? ''}',
                            style: const TextStyle(fontSize: 11.5, color: Rgt.muted)),
                        const SizedBox(height: 4),
                        Text('${company['address'] ?? ''}',
                            style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                        Text(
                            gstin.isEmpty
                                ? 'GSTIN: set nahi hai (Settings me daalein)'
                                : 'GSTIN: $gstin',
                            style: TextStyle(
                                fontSize: 11,
                                color: gstin.isEmpty ? Rgt.red : Rgt.muted,
                                fontWeight: FontWeight.w600)),
                        Text('${company['phone'] ?? ''} ${company['email'] ?? ''}',
                            style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('TAX INVOICE',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                      Text(order.invoiceNo.isEmpty ? 'DRAFT' : order.invoiceNo,
                          style: const TextStyle(fontSize: 12)),
                      Text(prettyDate(order.invoiceDate.isEmpty ? order.createdAt : order.invoiceDate),
                          style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                    ],
                  ),
                ],
              ),
              const Divider(height: 22),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('BILL TO',
                            style: TextStyle(
                                fontSize: 9.5, letterSpacing: .8, color: Rgt.muted)),
                        Text('${customer['shop_name'] ?? customer['name'] ?? ''}',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w800)),
                        Text('${customer['name'] ?? ''} · ${customer['phone'] ?? ''}',
                            style: const TextStyle(fontSize: 11.5)),
                        if ('${customer['gstin'] ?? ''}'.isNotEmpty)
                          Text('GSTIN: ${customer['gstin']}',
                              style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('ORDER',
                            style: TextStyle(
                                fontSize: 9.5, letterSpacing: .8, color: Rgt.muted)),
                        Text(order.orderNo, style: const TextStyle(fontSize: 12)),
                        Text('Place of supply: ${order.placeOfSupply}',
                            style: const TextStyle(fontSize: 11)),
                        Text(order.due > 0 ? 'Credit / due' : 'Received',
                            style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 22),
              _itemHeader(),
              for (final it in items) _itemRow(it),
              const Divider(height: 18),
              InfoRow('Gross amount', money(order.subtotal)),
              if (order.subtotal - order.total > 0.01)
                InfoRow('Discount / offer', '- ${money(order.subtotal - order.total)}'),
              InfoRow('Taxable value', money(order.taxableValue)),
              if (order.igst > 0)
                InfoRow('IGST', money(order.igst))
              else ...[
                InfoRow('CGST', money(order.cgst)),
                InfoRow('SGST', money(order.sgst)),
              ],
              const Divider(height: 16),
              InfoRow('Invoice total', money(order.total), bold: true),
              if (order.paid > 0) InfoRow('Received', money(order.paid)),
              if (order.due > 0) InfoRow('Balance due', money(order.due), valueColor: Rgt.red),
              const SizedBox(height: 14),
              Text(
                [
                  if ('${company['bank_name'] ?? ''}'.isNotEmpty)
                    'Bank: ${company['bank_name']} · A/c ${company['bank_account']} · IFSC ${company['bank_ifsc']}',
                  if ('${company['upi_id'] ?? ''}'.isNotEmpty) 'UPI: ${company['upi_id']}',
                  if ('${company['terms'] ?? ''}'.isNotEmpty) '${company['terms']}',
                ].join('\n'),
                style: const TextStyle(fontSize: 10.5, color: Rgt.muted, height: 1.5),
              ),
              const SizedBox(height: 16),
              const Align(
                alignment: Alignment.centerRight,
                child: Text('Authorised signatory',
                    style: TextStyle(fontSize: 10.5, color: Rgt.muted)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Tip: bill ka screenshot lein ya PDF ke liye "printing" package add karein (README dekhein).',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: Rgt.muted),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _itemHeader() => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: const [
            Expanded(flex: 4, child: Text('ITEM', style: TextStyle(fontSize: 9.5, color: Rgt.muted))),
            Expanded(flex: 2, child: Text('HSN', style: TextStyle(fontSize: 9.5, color: Rgt.muted))),
            Expanded(flex: 1, child: Text('QTY', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, color: Rgt.muted))),
            Expanded(flex: 2, child: Text('AMOUNT', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, color: Rgt.muted))),
          ],
        ),
      );

  Widget _itemRow(OrderItem it) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(it.name, style: const TextStyle(fontSize: 12)),
                  Text('${it.qty.toStringAsFixed(0)} × ${money(it.price)} · GST ${it.gstRate.toStringAsFixed(0)}%',
                      style: const TextStyle(fontSize: 10, color: Rgt.muted)),
                ],
              ),
            ),
            Expanded(
                flex: 2,
                child: Text(it.hsn.isEmpty ? '-' : it.hsn,
                    style: const TextStyle(fontSize: 11))),
            Expanded(
                flex: 1,
                child: Text(it.qty.toStringAsFixed(0),
                    textAlign: TextAlign.right, style: const TextStyle(fontSize: 11))),
            Expanded(
                flex: 2,
                child: Text(money(it.net),
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
          ],
        ),
      );
}
