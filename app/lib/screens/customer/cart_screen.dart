import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/product_image.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'customer_orders_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _session = AppSession.instance;
  final _address = TextEditingController();
  final _notes = TextEditingController();
  List<Product> _products = [];
  Map<String, dynamic>? _preview;
  bool _loading = true;
  bool _placing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final cust = _session.user?['customer'];
    if (cust is Map) _address.text = '${cust['address'] ?? ''}';
    _load();
  }

  @override
  void dispose() {
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await _session.api.products();
      _products = raw.map((e) => Product(asMap(e))).toList();
      await _refreshPreview();
      setState(() => _loading = false);
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  List<MapEntry<Product, int>> get _lines => _session.cart.entries
      .map((e) {
        final p = _products.where((x) => x.id == e.key).toList();
        return p.isEmpty ? null : MapEntry(p.first, e.value);
      })
      .whereType<MapEntry<Product, int>>()
      .toList();

  Future<void> _refreshPreview() async {
    if (_session.cart.isEmpty) {
      _preview = null;
      return;
    }
    try {
      _preview = await _session.api.previewOffers(_session.cart.entries
          .map((e) => {'product_id': e.key, 'qty': e.value})
          .toList());
    } catch (_) {
      _preview = null;
    }
  }

  Future<void> _placeOrder() async {
    if (_session.cart.isEmpty) return;
    setState(() => _placing = true);
    try {
      final order = await _session.api.createOrder(
        _session.cart.entries.map((e) => {'product_id': e.key, 'qty': e.value}).toList(),
        notes: _notes.text.trim(),
        address: _address.text.trim(),
      );
      _session.clearCart();
      if (!mounted) return;
      showSnack(context, 'Order ${order['order_no']} mil gaya. Executive call karega.');
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const CustomerOrdersScreen()));
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final subtotal = _lines.fold<double>(0, (a, l) => a + l.key.price * l.value);
    final discount = _preview == null ? 0.0 : double.tryParse('${_preview!['discount'] ?? 0}') ?? 0;
    final total = _preview == null ? subtotal : double.tryParse('${_preview!['total'] ?? subtotal}') ?? subtotal;
    final applied = (_preview?['applied'] as List?) ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Mera Cart')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(_error!, onRetry: _load)
              : _lines.isEmpty
                  ? EmptyView('Cart khali hai',
                      icon: Icons.shopping_cart_outlined,
                      action: FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Shopping karein'),
                      ))
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        AppCard(
                          child: Column(
                            children: [
                              for (final line in _lines) _cartLine(line.key, line.value),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        AppCard(
                          child: Column(
                            children: [
                              InfoRow('Subtotal', money(subtotal)),
                              for (final a in applied)
                                InfoRow('Offer: ${asMap(a)['title']}',
                                    '- ${money(asMap(a)['amount'])}',
                                    valueColor: Rgt.primary),
                              const Divider(height: 18),
                              InfoRow('Total', money(total), bold: true),
                              if (discount > 0)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text('Aapko ${money(discount)} ki bachat mil rahi hai',
                                      style: const TextStyle(
                                          fontSize: 12, color: Rgt.primary, fontWeight: FontWeight.w600)),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        AppCard(
                          child: Column(
                            children: [
                              TextField(
                                controller: _address,
                                maxLines: 2,
                                decoration: const InputDecoration(labelText: 'Delivery address'),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _notes,
                                decoration: const InputDecoration(
                                    labelText: 'Order note (optional)',
                                    hintText: 'Jaise: subah 9 baje delivery'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: _placing ? null : _placeOrder,
                          child: _placing
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2))
                              : Text('Order confirm karein · ${money(total)}'),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Order confirm karne ke baad executive aapko call karke confirm karega.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11.5, color: Rgt.muted),
                        ),
                        const SizedBox(height: 30),
                      ],
                    ),
    );
  }

  Widget _cartLine(Product p, int qty) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          ProductImage(imageUrl: p.imageUrl, width: 38, height: 38, radius: 8),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                Text('${p.unit} · ${money(p.price)}',
                    style: const TextStyle(fontSize: 11.5, color: Rgt.muted)),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
                color: const Color(0xFFEEF2EE), borderRadius: BorderRadius.circular(9)),
            child: Row(
              children: [
                IconButton(
                    onPressed: () {
                      _session.setQty(p.id, qty - 1);
                      _refreshPreview().then((_) => setState(() {}));
                    },
                    iconSize: 16,
                    icon: const Icon(Icons.remove, color: Rgt.primary)),
                Text('$qty', style: const TextStyle(fontWeight: FontWeight.w800)),
                IconButton(
                    onPressed: () {
                      _session.setQty(p.id, qty + 1);
                      _refreshPreview().then((_) => setState(() {}));
                    },
                    iconSize: 16,
                    icon: const Icon(Icons.add, color: Rgt.primary)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 74,
            child: Text(money(p.price * qty),
                textAlign: TextAlign.right,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
