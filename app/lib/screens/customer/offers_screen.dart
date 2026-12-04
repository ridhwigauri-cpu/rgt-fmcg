import 'package:flutter/material.dart';

import '../../core/brand.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class OffersScreen extends StatefulWidget {
  const OffersScreen({super.key, this.canEdit = false});
  final bool canEdit;

  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  final _session = AppSession.instance;
  List<Offer> _offers = [];
  String _typeFilter = '';
  bool _activeOnly = false;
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
      final raw = await _session.api.offers(all: _session.isAdmin);
      setState(() {
        _offers = raw.map((e) => Offer(asMap(e))).toList();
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
        title: const BrandTitle('Offers', subtitle: 'CURRENT SCHEMES'),
        actions: [
          if (_session.isAdmin)
            IconButton(
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const OfferEditScreen()));
                _load();
              },
              icon: const Icon(Icons.add),
            ),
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
                    children: [
                      _filterBar(),
                      const SizedBox(height: 10),
                      if (_visible.isEmpty)
                        const EmptyView('Abhi koi offer nahi hai', icon: Icons.local_offer_outlined),
                      for (final o in _visible) ...[
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(o.title,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800, fontSize: 14.5)),
                                  ),
                                  if (!o.active)
                                    const StatusChip('rejected', customLabel: 'Off')
                                  else
                                    const StatusChip('delivered', customLabel: 'Active'),
                                ],
                              ),
                              if (o.description.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(o.description,
                                    style: const TextStyle(fontSize: 12.5, color: Rgt.muted)),
                              ],
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  _pill(o.summary),
                                  if (o.minOrderValue > 0)
                                    _pill('Min ${money(o.minOrderValue)}'),
                                  if (o.endDate.isNotEmpty) _pill('Tak ${prettyDate(o.endDate)}'),
                                ],
                              ),
                              if (_session.isAdmin)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () async {
                                      await Navigator.of(context).push(MaterialPageRoute(
                                          builder: (_) => OfferEditScreen(offer: o)));
                                      _load();
                                    },
                                    child: const Text('Edit'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 10),
                      const Text(
                        'Rule: product aur category offers sab lagte hain, order-level (percent/flat) me se sirf sabse bada wala ek lagta hai.',
                        style: TextStyle(fontSize: 11.5, color: Rgt.muted),
                      ),
                    ],
                  ),
                ),
    );
  }

  List<Offer> get _visible => _offers.where((o) {
        if (_activeOnly && !o.active) return false;
        if (_typeFilter.isEmpty) return true;
        if (_typeFilter == 'percent') return o.type == 'percent' || o.type == 'category_percent' || o.type == 'product_percent';
        if (_typeFilter == 'flat') return o.type == 'flat';
        return o.type == _typeFilter;
      }).toList();

  Widget _filterBar() {
    final types = <List<String>>[
      ['', 'Sab'],
      ['percent', '% off'],
      ['flat', '₹ off'],
      ['category_percent', 'Category'],
      ['product_percent', 'Product'],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 32,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final t in types)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(t[1]),
                    selected: _typeFilter == t[0],
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _typeFilter = t[0]),
                    selectedColor: Rgt.primary,
                    backgroundColor: Colors.white,
                    side: BorderSide(color: _typeFilter == t[0] ? Rgt.primary : Rgt.line),
                    labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _typeFilter == t[0] ? Colors.white : const Color(0xFF48574E)),
                  ),
                ),
            ],
          ),
        ),
        if (_session.isAdmin)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Sirf active'),
                  selected: _activeOnly,
                  showCheckmark: false,
                  onSelected: (v) => setState(() => _activeOnly = v),
                  selectedColor: Rgt.primary,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: _activeOnly ? Rgt.primary : Rgt.line),
                  labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _activeOnly ? Colors.white : const Color(0xFF48574E)),
                ),
                const SizedBox(width: 8),
                Text('${_visible.length} offers',
                    style: const TextStyle(fontSize: 11.5, color: Rgt.muted)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _pill(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
            color: const Color(0xFFEEF2EE), borderRadius: BorderRadius.circular(20)),
        child: Text(text,
            style: const TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF43524A))),
      );
}

class OfferEditScreen extends StatefulWidget {
  const OfferEditScreen({super.key, this.offer});
  final Offer? offer;

  @override
  State<OfferEditScreen> createState() => _OfferEditScreenState();
}

class _OfferEditScreenState extends State<OfferEditScreen> {
  final _session = AppSession.instance;
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _value = TextEditingController();
  final _min = TextEditingController(text: '0');
  String _type = 'percent';
  String _category = '';
  int? _productId;
  bool _active = true;
  bool _saving = false;
  List<Product> _products = [];

  @override
  void initState() {
    super.initState();
    final o = widget.offer;
    if (o != null) {
      _title.text = o.title;
      _desc.text = o.description;
      _value.text = o.value.toStringAsFixed(0);
      _min.text = o.minOrderValue.toStringAsFixed(0);
      _type = o.type;
      _category = o.category;
      _productId = o.productId == 0 ? null : o.productId;
      _active = o.active;
    }
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final raw = await _session.api.products();
      setState(() => _products = raw.map((e) => Product(asMap(e))).toList());
    } catch (_) {}
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _value.dispose();
    _min.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      showSnack(context, 'Title daalein', error: true);
      return;
    }
    setState(() => _saving = true);
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _desc.text.trim(),
      'type': _type,
      'value': double.tryParse(_value.text) ?? 0,
      'min_order_value': double.tryParse(_min.text) ?? 0,
      'category': _type == 'category_percent' ? _category : null,
      'product_id': _type == 'product_percent' ? _productId : null,
      'active': _active ? 1 : 0,
    };
    try {
      if (widget.offer == null) {
        await _session.api.createOffer(body);
      } else {
        await _session.api.updateOffer(widget.offer!.id, body);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = _products.map((p) => p.category).toSet().toList()..sort();
    return Scaffold(
      appBar: AppBar(title: Text(widget.offer == null ? 'Naya offer' : 'Offer edit')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Title')),
          const SizedBox(height: 10),
          TextField(
              controller: _desc,
              decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Type'),
            items: const [
              DropdownMenuItem(value: 'percent', child: Text('Percent off order')),
              DropdownMenuItem(value: 'flat', child: Text('Flat ₹ off order')),
              DropdownMenuItem(value: 'category_percent', child: Text('Category % off')),
              DropdownMenuItem(value: 'product_percent', child: Text('Product % off')),
            ],
            onChanged: (v) => setState(() => _type = v ?? 'percent'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                    controller: _value,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Value (₹ ya %)')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: _min,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Min order ₹')),
              ),
            ],
          ),
          if (_type == 'category_percent') ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _category.isEmpty ? null : _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: cats
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _category = v ?? ''),
            ),
          ],
          if (_type == 'product_percent') ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: _productId,
              decoration: const InputDecoration(labelText: 'Product'),
              items: _products
                  .map((p) => DropdownMenuItem(value: p.id, child: Text(p.name)))
                  .toList(),
              onChanged: (v) => setState(() => _productId = v),
            ),
          ],
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _active,
            title: const Text('Active'),
            onChanged: (v) => setState(() => _active = v),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Offer save karein'),
          ),
        ],
      ),
    );
  }
}
