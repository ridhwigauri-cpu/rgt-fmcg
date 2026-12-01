import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../shared/order_detail_screen.dart';

/// Executive ka "Order Box" aur admin ki "Orders" list - ek hi screen.
class OrderBoxScreen extends StatefulWidget {
  const OrderBoxScreen({super.key, this.adminView = false});
  final bool adminView;

  @override
  State<OrderBoxScreen> createState() => _OrderBoxScreenState();
}

class _OrderBoxScreenState extends State<OrderBoxScreen> {
  final _session = AppSession.instance;
  List<Order> _orders = [];
  String _filter = '';
  bool _loading = true;
  String? _error;

  static const _filters = [
    ['', 'Sab'],
    ['placed', 'Naye'],
    ['confirmed', 'Confirmed'],
    ['ready', 'Ready'],
    ['loaded', 'Loaded'],
    ['delivered', 'Delivered'],
    ['cancelled', 'Cancelled'],
  ];

  static const _actionLabel = {
    'confirmed': 'Call & Confirm',
    'ready': 'Order Ready',
    'loaded': 'Load',
    'delivered': 'Delivered',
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
      final raw = await _session.api.orders(status: _filter);
      setState(() {
        _orders = raw.map((e) => Order(asMap(e))).toList();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _quickAction(Order o, String status) async {
    try {
      await _session.api.changeStatus(o.id, status);
      await _load();
      if (mounted) showSnack(context, 'Status update: $status');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.adminView ? 'Sab Orders' : 'Order Box'),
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
                  for (final f in _filters)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f[1]),
                        selected: _filter == f[0],
                        onSelected: (_) {
                          setState(() => _filter = f[0]);
                          _load();
                        },
                        showCheckmark: false,
                        labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _filter == f[0] ? Colors.white : const Color(0xFF48574E)),
                        selectedColor: Rgt.primary,
                        backgroundColor: Colors.white,
                        side: BorderSide(color: _filter == f[0] ? Rgt.primary : Rgt.line),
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
                    : _orders.isEmpty
                        ? const EmptyView('Is filter me koi order nahi hai',
                            icon: Icons.inbox_outlined)
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(12),
                              itemCount: _orders.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (context, i) => _card(_orders[i]),
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _card(Order o) {
    final next = o.nextAllowed.where((s) => s != 'cancelled').toList();
    return AppCard(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: o.id)))
          .then((_) => _load()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.orderNo,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                    Text('${o.shopName.isEmpty ? o.customerName : o.shopName} · ${o.route}',
                        style: const TextStyle(fontSize: 12, color: Rgt.muted)),
                    Text('${o.itemCount} items · ${prettyDateTime(o.createdAt)}',
                        style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(money(o.total),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 4),
                  StatusChip(o.status),
                ],
              ),
            ],
          ),
          if (next.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final s in next)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      backgroundColor: s == 'delivered' ? Rgt.accent : Rgt.primary,
                    ),
                    onPressed: () => _quickAction(o, s),
                    child: Text(_actionLabel[s] ?? s, style: const TextStyle(fontSize: 12.5)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
