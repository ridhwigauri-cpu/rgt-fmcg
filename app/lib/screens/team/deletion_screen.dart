import 'package:flutter/material.dart';

import '../../core/brand.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Admin: delete requests, archived customers aur removed executives.
class DeletionScreen extends StatefulWidget {
  const DeletionScreen({super.key});
  @override
  State<DeletionScreen> createState() => _DeletionScreenState();
}

class _DeletionScreenState extends State<DeletionScreen>
    with SingleTickerProviderStateMixin {
  final _session = AppSession.instance;
  late final TabController _tabs = TabController(length: 4, vsync: this);

  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _archivedCustomers = [];
  List<Map<String, dynamic>> _archivedUsers = [];
  List<Map<String, dynamic>> _executives = [];
  List<Map<String, dynamic>> _productRequests = [];
  List<Map<String, dynamic>> _archivedProducts = [];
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
      final reqs = await _session.api.deletionRequests();
      final ac = await _session.api.archiveCustomers();
      final au = await _session.api.archiveUsers();
      final users = await _session.api.users();
      final pr = await _session.api.productRequests();
      final ap = await _session.api.archiveProducts();
      setState(() {
        _requests = asList(reqs);
        _archivedCustomers = asList(ac);
        _archivedUsers = asList(au).where((u) => '${u['role']}' == 'executive').toList();
        _productRequests = asList(pr);
        _archivedProducts = asList(ap);
        _executives = asList(users)
            .where((u) => '${u['role']}' == 'executive' && u['active'] == 1)
            .toList();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _decide(Map<String, dynamic> req, bool approve) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(approve ? 'Delete approve karein' : 'Request reject karein'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${req['entity_name'] ?? ''} (${req['entity_type']})',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: note,
              decoration: InputDecoration(labelText: approve ? 'Note (optional)' : 'Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      if (approve) {
        await _session.api.approveDeletionRequest(int.parse('${req['id']}'), note: note.text.trim());
      } else {
        await _session.api.rejectDeletionRequest(int.parse('${req['id']}'), note: note.text.trim());
      }
      await _load();
      if (mounted) showSnack(context, approve ? 'Delete approve ho gaya' : 'Request reject ho gayi');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _removeExecutive(Map<String, dynamic> u) async {
    final ok = await confirmDialog(context, 'Executive hatayein',
        '${u['name']} ka account remove karna hai? History admin panel me save rahegi.');
    if (!ok) return;
    try {
      await _session.api.deleteUser(int.parse('${u['id']}'));
      await _load();
      if (mounted) showSnack(context, 'Executive remove ho gaya');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _restoreUser(Map<String, dynamic> u) async {
    final pwd = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${u['name']} ko wapas jodein'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Naya password set karein — purana account aur history wahi rahegi.',
                style: TextStyle(fontSize: 12, color: Rgt.muted)),
            const SizedBox(height: 10),
            TextField(
              controller: pwd,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Naya password'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restore')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _session.api.restoreUser(int.parse('${u['id']}'), pwd.text.trim());
      await _load();
      if (mounted) showSnack(context, 'Account wapas chalu ho gaya');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _restoreCustomer(Map<String, dynamic> c) async {
    try {
      await _session.api.restoreCustomer(int.parse('${c['id']}'));
      await _load();
      if (mounted) showSnack(context, 'Customer wapas chalu ho gaya');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandTitle('Delete & Archive', subtitle: 'ADMIN ONLY'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
        bottom: TabBar(
          controller: _tabs,
          labelColor: Rgt.primary,
          unselectedLabelColor: Rgt.muted,
          indicatorColor: Rgt.primary,
          tabs: const [
            Tab(text: 'Requests'),
            Tab(text: 'Customers'),
            Tab(text: 'Executives'),
            Tab(text: 'Products'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(_error!, onRetry: _load)
              : TabBarView(
                  controller: _tabs,
                  children: [
                    _requestsTab(),
                    _customersTab(),
                    _executivesTab(),
                    _productsTab(),
                  ],
                ),
    );
  }

  Widget _requestsTab() {
    if (_requests.isEmpty) {
      return const Center(
          child: Text('Koi delete request nahi', style: TextStyle(color: Rgt.muted)));
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final r in _requests)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('${r['entity_name'] ?? ''}',
                            style: const TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w800)),
                      ),
                      StatusChip(
                        r['status'] == 'pending'
                            ? 'placed'
                            : (r['status'] == 'approved' ? 'delivered' : 'cancelled'),
                        customLabel: '${r['status']}',
                      ),
                    ],
                  ),
                  Text('${r['entity_type']} · request by ${r['requested_by_name'] ?? '-'}',
                      style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                  if ('${r['reason'] ?? ''}'.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Reason: ${r['reason']}',
                          style: const TextStyle(fontSize: 11.5)),
                    ),
                  Text(prettyDateTime('${r['created_at']}'),
                      style: const TextStyle(fontSize: 10.5, color: Rgt.muted)),
                  if (r['status'] == 'pending') ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _decide(r, false),
                            child: const Text('Reject'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => _decide(r, true),
                            child: const Text('Approve delete'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _customersTab() {
    if (_archivedCustomers.isEmpty) {
      return const Center(
          child: Text('Koi deleted customer nahi', style: TextStyle(color: Rgt.muted)));
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final c in _archivedCustomers)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${c['shop_name'] ?? c['name']}',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                        Text('${c['phone']} · ${c['area'] ?? ''}',
                            style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                        Text(
                            'Orders: ${c['order_count'] ?? 0} · Sale: ₹${c['total_sale'] ?? 0}'
                            '${c['deleted_at'] == null ? '' : ' · deleted ${prettyDateTime('${c['deleted_at']}')}'}',
                            style: const TextStyle(fontSize: 10.5, color: Rgt.muted)),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _restoreCustomer(c),
                    child: const Text('Restore'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _productsTab() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionTitle('Product requests (executive ki taraf se)'),
        if (_productRequests.where((r) => r['status'] == 'pending').isEmpty)
          const AppCard(
              child: Text('Koi pending product request nahi',
                  style: TextStyle(color: Rgt.muted))),
        for (final r in _productRequests.where((r) => r['status'] == 'pending'))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${r['action'] == 'add' ? 'Naya product' : 'Delete'}: ${r['product_name'] ?? ''}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  Text('By ${r['requested_by_name'] ?? '-'} · ${prettyDateTime('${r['created_at']}')}',
                      style: const TextStyle(fontSize: 10.5, color: Rgt.muted)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            try {
                              await _session.api.rejectProductRequest(int.parse('${r['id']}'));
                              await _load();
                              if (mounted) showSnack(context, 'Request reject ho gayi');
                            } catch (e) {
                              if (mounted) showSnack(context, '$e', error: true);
                            }
                          },
                          child: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            try {
                              await _session.api.approveProductRequest(int.parse('${r['id']}'));
                              await _load();
                              if (mounted) showSnack(context, 'Approve ho gaya');
                            } catch (e) {
                              if (mounted) showSnack(context, '$e', error: true);
                            }
                          },
                          child: const Text('Approve'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SectionTitle('Deleted products (archive)'),
        if (_archivedProducts.isEmpty)
          const AppCard(
              child: Text('Koi deleted product nahi', style: TextStyle(color: Rgt.muted))),
        for (final p in _archivedProducts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${p['name']}', style: const TextStyle(fontSize: 13)),
                        Text('${p['sku']} · ${p['category'] ?? ''}',
                            style: const TextStyle(fontSize: 10.5, color: Rgt.muted)),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      try {
                        await _session.api.restoreProduct(int.parse('${p['id']}'));
                        await _load();
                        if (mounted) showSnack(context, 'Product wapas chalu');
                      } catch (e) {
                        if (mounted) showSnack(context, '$e', error: true);
                      }
                    },
                    child: const Text('Restore'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _executivesTab() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionTitle('Active executives'),
        if (_executives.isEmpty)
          const AppCard(child: Text('Koi executive nahi', style: TextStyle(color: Rgt.muted))),
        for (final u in _executives)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${u['name']}',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                        Text('${u['username']} · ${u['phone'] ?? ''}',
                            style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _removeExecutive(u),
                    child: const Text('Remove', style: TextStyle(color: Rgt.red)),
                  ),
                ],
              ),
            ),
          ),
        const SectionTitle('Removed executives (history)'),
        if (_archivedUsers.isEmpty)
          const AppCard(
              child: Text('Koi removed executive nahi', style: TextStyle(color: Rgt.muted))),
        for (final u in _archivedUsers)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${u['name']}',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                        Text(
                            '${u['username']} · removed ${u['deleted_at'] == null ? '-' : prettyDateTime('${u['deleted_at']}')}',
                            style: const TextStyle(fontSize: 10.5, color: Rgt.muted)),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _restoreUser(u),
                    child: const Text('Restore'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
