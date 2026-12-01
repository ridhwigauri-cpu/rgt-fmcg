import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'cart_screen.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});
  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final _session = AppSession.instance;
  final _search = TextEditingController();
  List<Product> _products = [];
  List<String> _categories = [];
  String _category = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _session.addListener(_onSession);
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    _search.dispose();
    super.dispose();
  }

  void _onSession() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = _session.api;
      final raw = await api.products();
      final cats = await api.categories();
      setState(() {
        _products = raw.map((e) => Product(asMap(e))).toList();
        _categories = cats.map((e) => '$e').toList();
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
    return _products.where((p) {
      if (_category.isNotEmpty && p.category != _category) return false;
      if (q.isEmpty) return true;
      return '${p.name} ${p.category} ${p.sku}'.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(8),
          child: BrandLogo(markOnly: true, height: 30),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('RGT The Smart Choice',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            Text('Wholesale & retail rate',
                style: TextStyle(fontSize: 10.5, color: Rgt.muted, letterSpacing: .4)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CartScreen())),
            icon: Badge(
              isLabelVisible: _session.cartCount > 0,
              label: Text('${_session.cartCount}'),
              backgroundColor: Rgt.accent,
              child: const Icon(Icons.shopping_cart_outlined),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(_error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: Column(
                    children: [
                      _filterBar(),
                      Expanded(child: _grid()),
                    ],
                  ),
                ),
      bottomNavigationBar: _session.cartCount == 0
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Rgt.primary),
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const CartScreen())),
                  child: Text('Cart dekhein · ${_session.cartCount} item'),
                ),
              ),
            ),
    );
  }

  Widget _filterBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Product ya category search karein…',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _chip('Sab', ''),
                for (final c in _categories) _chip(c, c),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, String value) {
    final on = _category == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: on,
        onSelected: (_) => setState(() => _category = value),
        labelStyle: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: on ? Colors.white : const Color(0xFF48574E)),
        selectedColor: Rgt.primary,
        backgroundColor: Colors.white,
        side: BorderSide(color: on ? Rgt.primary : Rgt.line),
        showCheckmark: false,
      ),
    );
  }

  Widget _grid() {
    final items = _visible;
    if (items.isEmpty) {
      return const EmptyView('Koi product nahi mila', icon: Icons.search_off);
    }
    return LayoutBuilder(builder: (context, constraints) {
      final cols = constraints.maxWidth >= 1000
          ? 4
          : constraints.maxWidth >= 720
              ? 3
              : 2;
      return GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          mainAxisExtent: 214,
        ),
        itemCount: items.length,
        itemBuilder: (context, i) => _ProductCard(
          product: items[i],
          qty: _session.cart[items[i].id] ?? 0,
          onAdd: () => _session.addToCart(items[i].id),
          onInc: () => _session.setQty(items[i].id, (_session.cart[items[i].id] ?? 0) + 1),
          onDec: () => _session.setQty(items[i].id, (_session.cart[items[i].id] ?? 0) - 1),
        ),
      );
    });
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.qty,
    required this.onAdd,
    required this.onInc,
    required this.onDec,
  });

  final Product product;
  final int qty;
  final VoidCallback onAdd;
  final VoidCallback onInc;
  final VoidCallback onDec;

  @override
  Widget build(BuildContext context) {
    final out = product.available <= 0;
    return AppCard(
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 34,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: Rgt.primarySoft, borderRadius: BorderRadius.circular(8)),
            child: Text(product.category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 10.5, fontWeight: FontWeight.w800, color: Rgt.primary)),
          ),
          const SizedBox(height: 8),
          Text(product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.25)),
          const SizedBox(height: 2),
          Text(product.unit,
              style: const TextStyle(fontSize: 11, color: Rgt.muted)),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(money(product.price),
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
              const SizedBox(width: 5),
              if (product.mrp > product.price)
                Text(money(product.mrp),
                    style: const TextStyle(
                        fontSize: 11,
                        color: Rgt.muted,
                        decoration: TextDecoration.lineThrough)),
            ],
          ),
          const SizedBox(height: 2),
          Text(out ? 'Out of stock' : 'Stock ${product.available.toStringAsFixed(0)}',
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: out ? Rgt.red : Rgt.muted)),
          const SizedBox(height: 8),
          if (out)
            const Text('Abhi available nahi',
                style: TextStyle(fontSize: 11.5, color: Rgt.muted))
          else if (qty == 0)
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 34), padding: EdgeInsets.zero),
                onPressed: onAdd,
                child: const Text('Add', style: TextStyle(fontSize: 13)),
              ),
            )
          else
            Container(
              height: 34,
              decoration: BoxDecoration(
                  color: const Color(0xFFEEF2EE), borderRadius: BorderRadius.circular(9)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                      onPressed: onDec,
                      iconSize: 16,
                      icon: const Icon(Icons.remove, color: Rgt.primary)),
                  Text('$qty', style: const TextStyle(fontWeight: FontWeight.w800)),
                  IconButton(
                      onPressed: onInc,
                      iconSize: 16,
                      icon: const Icon(Icons.add, color: Rgt.primary)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
