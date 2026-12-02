import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/product_image.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class ListingsScreen extends StatefulWidget {
  const ListingsScreen({super.key});
  @override
  State<ListingsScreen> createState() => _ListingsScreenState();
}

class _ListingsScreenState extends State<ListingsScreen> {
  final _session = AppSession.instance;
  final _search = TextEditingController();
  List<Product> _products = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await _session.api.products(includeInactive: true);
      setState(() {
        _products = raw.map((e) => Product(asMap(e))).toList();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  List<Product> get _visible {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return _products;
    return _products
        .where((p) => '${p.name} ${p.sku} ${p.category}'.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Listings'),
        actions: [
          if (_session.isAdmin)
            IconButton(
              onPressed: () async {
                await showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const ProductEditSheet(),
                );
                _load();
              },
              icon: const Icon(Icons.add),
            ),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Product search…',
                prefixIcon: Icon(Icons.search, size: 20),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? ErrorView(_error!, onRetry: _load)
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: _visible.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, i) {
                            final p = _visible[i];
                            return AppCard(
                              onTap: () async {
                                await showModalBottomSheet<void>(
                                  context: context,
                                  isScrollControlled: true,
                                  builder: (_) => ProductEditSheet(product: p),
                                );
                                _load();
                              },
                              child: Row(
                                children: [
                                  ProductImage(
                                    imageUrl: p.imageUrl,
                                    width: 46,
                                    height: 46,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(p.name,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700, fontSize: 13.5)),
                                        Text('${p.sku} · ${p.unit} · ${p.category}',
                                            style: const TextStyle(
                                                fontSize: 11, color: Rgt.muted)),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Text('Rate ${money(p.price)}',
                                                style: const TextStyle(
                                                    fontSize: 12, fontWeight: FontWeight.w700)),
                                            const SizedBox(width: 10),
                                            Text('Stock ${p.stockQty.toStringAsFixed(0)}',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color: p.lowStockFlag
                                                        ? Rgt.red
                                                        : Rgt.muted)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!p.active)
                                    const StatusChip('cancelled', customLabel: 'Off')
                                  else
                                    const Icon(Icons.chevron_right, color: Rgt.muted),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class ProductEditSheet extends StatefulWidget {
  const ProductEditSheet({super.key, this.product});
  final Product? product;

  @override
  State<ProductEditSheet> createState() => _ProductEditSheetState();
}

class _ProductEditSheetState extends State<ProductEditSheet> {
  final _session = AppSession.instance;
  late final TextEditingController _name;
  late final TextEditingController _category;
  late final TextEditingController _unit;
  late final TextEditingController _sku;
  late final TextEditingController _mrp;
  late final TextEditingController _price;
  late final TextEditingController _purchase;
  late final TextEditingController _stock;
  late final TextEditingController _low;
  late final TextEditingController _hsn;
  late final TextEditingController _gst;
  bool _active = true;
  bool _saving = false;

  bool get _isNew => widget.product == null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _name = TextEditingController(text: p?.name ?? '');
    _category = TextEditingController(text: p?.category ?? '');
    _unit = TextEditingController(text: p?.unit ?? '1 kg');
    _sku = TextEditingController(text: p?.sku ?? '');
    _mrp = TextEditingController(text: (p?.mrp ?? 0).toStringAsFixed(0));
    _price = TextEditingController(text: (p?.price ?? 0).toStringAsFixed(0));
    _purchase = TextEditingController(text: (p?.purchaseRate ?? 0).toStringAsFixed(0));
    _stock = TextEditingController(text: (p?.stockQty ?? 0).toStringAsFixed(0));
    _low = TextEditingController(text: (p?.lowStock ?? 10).toStringAsFixed(0));
    _hsn = TextEditingController(text: p?.hsn ?? '');
    _gst = TextEditingController(text: (p?.gstRate ?? 5).toStringAsFixed(0));
    _active = p?.active ?? true;
  }

  @override
  void dispose() {
    for (final c in [_name, _category, _unit, _sku, _mrp, _price, _purchase, _stock, _low, _hsn, _gst]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final body = <String, dynamic>{
      'mrp': double.tryParse(_mrp.text) ?? 0,
      'price': double.tryParse(_price.text) ?? 0,
      'purchase_rate': double.tryParse(_purchase.text) ?? 0,
      'stock_qty': double.tryParse(_stock.text) ?? 0,
      'low_stock': double.tryParse(_low.text) ?? 0,
      'active': _active ? 1 : 0,
    };
    if (_session.isAdmin) {
      body.addAll({
        'name': _name.text.trim(),
        'category': _category.text.trim(),
        'unit': _unit.text.trim(),
        'hsn': _hsn.text.trim(),
        'gst_rate': double.tryParse(_gst.text) ?? 0,
      });
    }
    try {
      if (_isNew) {
        await _session.api.createProduct({
          ...body,
          'sku': _sku.text.trim(),
          'name': _name.text.trim(),
          'category': _category.text.trim(),
          'unit': _unit.text.trim(),
          'brand': 'RGT',
        });
      } else {
        await _session.api.updateProduct(widget.product!.id, body);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _stockEntry() async {
    final qty = TextEditingController();
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Stock entry'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: qty,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Qty change (+ naya maal, - damage)')),
            const SizedBox(height: 10),
            TextField(
                controller: note,
                decoration: const InputDecoration(labelText: 'Note (optional)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _session.api.stockEntry(widget.product!.id, double.tryParse(qty.text) ?? 0,
          note: note.text.trim());
      if (mounted) {
        Navigator.pop(context);
        showSnack(context, 'Stock update ho gaya');
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = _session.isAdmin;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_isNew ? 'Naya product' : (widget.product?.name ?? ''),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            if (admin || _isNew) ...[
              TextField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Product name')),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: _category,
                          decoration: const InputDecoration(labelText: 'Category'))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: TextField(
                          controller: _unit,
                          decoration: const InputDecoration(labelText: 'Unit (1 kg)'))),
                ],
              ),
              const SizedBox(height: 10),
              if (_isNew)
                TextField(
                    controller: _sku,
                    decoration: const InputDecoration(labelText: 'SKU (unique)')),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: _hsn,
                          decoration: const InputDecoration(labelText: 'HSN'))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: TextField(
                          controller: _gst,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'GST %'))),
                ],
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                    child: TextField(
                        controller: _mrp,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'MRP'))),
                const SizedBox(width: 10),
                Expanded(
                    child: TextField(
                        controller: _price,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Selling rate'))),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                    child: TextField(
                        controller: _stock,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Stock qty'))),
                const SizedBox(width: 10),
                Expanded(
                    child: TextField(
                        controller: _low,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Low stock alert'))),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
                controller: _purchase,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Purchase rate')),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              title: const Text('Active (customer ko dikhega)'),
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 6),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
            if (!_isNew) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _stockEntry,
                child: const Text('Stock entry (purchase / adjustment)'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
