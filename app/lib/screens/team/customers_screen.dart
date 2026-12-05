import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/models.dart';
import '../../core/product_image.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/field_service.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _session = AppSession.instance;
  final _search = TextEditingController();
  List<Customer> _customers = [];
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
      final raw = await _session.api.customers(q: _search.text.trim());
      setState(() {
        _customers = raw.map((e) => Customer(asMap(e))).toList();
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
        title: const Text('Customer Database'),
        actions: [
          IconButton(
            onPressed: () async {
              await showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const NewCustomerSheet(),
              );
              _load();
            },
            icon: const Icon(Icons.person_add_alt_1),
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
              onChanged: (_) => _load(),
              decoration: const InputDecoration(
                hintText: 'Naam, dukaan, phone ya area…',
                prefixIcon: Icon(Icons.search, size: 20),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? ErrorView(_error!, onRetry: _load)
                    : _customers.isEmpty
                        ? const EmptyView('Koi customer nahi mila', icon: Icons.people_outline)
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(12),
                              itemCount: _customers.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (context, i) {
                                final c = _customers[i];
                                return AppCard(
                                  onTap: () => Navigator.of(context)
                                      .push(MaterialPageRoute(
                                          builder: (_) => CustomerDetailScreen(customerId: c.id)))
                                      .then((_) => _load()),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(c.displayName,
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13.5)),
                                            Text('${c.name} · ${c.phone}',
                                                style: const TextStyle(
                                                    fontSize: 11, color: Rgt.muted)),
                                            Text('${c.area} · Route ${c.route}',
                                                style: const TextStyle(
                                                    fontSize: 11, color: Rgt.muted)),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text(money(c.outstanding),
                                              style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: c.outstanding > c.creditLimit
                                                      ? Rgt.red
                                                      : Rgt.ink)),
                                          Text('${c.orderCount} orders',
                                              style: const TextStyle(
                                                  fontSize: 10.5, color: Rgt.muted)),
                                        ],
                                      ),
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

class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({super.key, required this.customerId});
  final int customerId;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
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
      final data = await _session.api.customer(widget.customerId);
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

  Future<void> _addEntry() async {
    final amount = TextEditingController();
    final note = TextEditingController();
    String direction = 'credit';
    String mode = 'cash';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Khata entry'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: direction,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(value: 'credit', child: Text('Jama (paisa mila)')),
                    DropdownMenuItem(value: 'debit', child: Text('Udhaar (paisa diya)')),
                  ],
                  onChanged: (v) => setSt(() => direction = v ?? 'credit'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount ₹'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: mode,
                  decoration: const InputDecoration(labelText: 'Mode'),
                  items: const [
                    DropdownMenuItem(value: 'cash', child: Text('Cash')),
                    DropdownMenuItem(value: 'upi', child: Text('UPI')),
                    DropdownMenuItem(value: 'bank', child: Text('Bank')),
                    DropdownMenuItem(value: 'cheque', child: Text('Cheque')),
                  ],
                  onChanged: (v) => setSt(() => mode = v ?? 'cash'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(labelText: 'Note'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final res = await _session.api.addLedger(widget.customerId, {
        'direction': direction,
        'amount': double.tryParse(amount.text) ?? 0,
        'mode': mode,
        'note': note.text.trim(),
        'type': 'adjustment',
      });
      await _load();
      if (mounted) {
        showSnack(context,
            res['status'] == 'pending' ? 'Entry admin approval ke liye bheji gayi' : 'Entry save ho gayi');
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _deleteCustomer() async {
    final ok = await confirmDialog(context, 'Customer delete karein',
        'Account band ho jayega, par history (orders, khata) admin panel me save rahegi.');
    if (!ok) return;
    try {
      await _session.api.deleteCustomer(widget.customerId);
      if (mounted) {
        showSnack(context, 'Customer delete ho gaya (history save hai)');
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _requestDelete() async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete request'),
        content: TextField(
          controller: reason,
          maxLines: 3,
          decoration: const InputDecoration(
              labelText: 'Reason', hintText: 'Kyun delete karna hai?'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Bhejein')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _session.api.raiseDeletionRequest(
        entityType: 'customer',
        entityId: widget.customerId,
        reason: reason.text.trim(),
      );
      if (mounted) showSnack(context, 'Request admin ke paas chali gayi');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_data == null ? 'Customer' : Customer(_data!).displayName),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
          if (_session.isAdmin || _session.isExecutive)
            PopupMenuButton<String>(
              onSelected: (v) => v == 'delete' ? _deleteCustomer() : _requestDelete(),
              itemBuilder: (_) => [
                if (_session.isAdmin)
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Customer delete karein',
                        style: TextStyle(color: Rgt.red, fontSize: 13)),
                  ),
                if (_session.isExecutive)
                  const PopupMenuItem(
                    value: 'request',
                    child: Text('Delete request bhejein', style: TextStyle(fontSize: 13)),
                  ),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(_error!, onRetry: _load)
              : _body(),
    );
  }

  Widget _body() {
    final c = Customer(_data!);
    final b = c.balance;
    final entries = c.ledger.map((e) => LedgerEntry(e)).toList();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          children: [
            Expanded(
                child: StatCard(
                    label: 'Baki', value: money(_num(b['balance'])), dark: true)),
            const SizedBox(width: 10),
            Expanded(
                child: StatCard(
                    label: 'Kharida', value: money(_num(b['total_sale'])))),
          ],
        ),
        const SizedBox(height: 10),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${c.name} · ${c.phone}',
                  style: const TextStyle(fontSize: 12.5, color: Rgt.muted)),
              Text('${c.area} · Route ${c.route}',
                  style: const TextStyle(fontSize: 12.5, color: Rgt.muted)),
              Text('GSTIN: ${c.gstin.isEmpty ? '-' : c.gstin} · State: ${c.state}',
                  style: const TextStyle(fontSize: 12.5, color: Rgt.muted)),
              Text('Credit limit: ${money(c.creditLimit)}',
                  style: const TextStyle(fontSize: 12.5, color: Rgt.muted)),
              if ('${c.raw['executive_name'] ?? ''}'.isNotEmpty)
                Text('Executive: ${c.raw['executive_name']}',
                    style: const TextStyle(fontSize: 12, color: Rgt.accent)),
              const SizedBox(height: 10),
              Row(
                children: [
                  ProductImage(imageUrl: c.photoUrl, width: 64, height: 64, radius: 10),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            c.lat == 0 && c.lng == 0
                                ? 'Shop location save nahi hui'
                                : 'Location: ${FieldService.coordsText(c.lat, c.lng)}',
                            style: const TextStyle(fontSize: 11.5, color: Rgt.muted)),
                        if (c.capturedAt.isNotEmpty)
                          Text('Photo: ${prettyDateTime(c.capturedAt)}',
                              style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                        if (c.mapsUrl.isNotEmpty)
                          TextButton(
                            style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 30),
                                alignment: Alignment.centerLeft),
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: c.mapsUrl));
                              if (context.mounted) {
                                showSnack(context, 'Maps link copy ho gaya');
                              }
                            },
                            child: const Text('Maps link copy karein',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: c.phone));
                      if (mounted) showSnack(context, 'Number copy ho gaya');
                    },
                    icon: const Icon(Icons.phone_outlined, size: 16),
                    label: Text(c.phone),
                  ),
                ],
              ),
            ],
          ),
        ),
        SectionTitle('Khata',
            action: TextButton(onPressed: _addEntry, child: const Text('+ Entry'))),
        AppCard(
          padding: EdgeInsets.zero,
          child: entries.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Koi entry nahi', style: TextStyle(color: Rgt.muted)))
              : Column(
                  children: [
                    for (final e in entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(e.note.isEmpty ? e.type : e.note,
                                      style: const TextStyle(
                                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                                  Text(
                                      '${prettyDate(e.createdAt)}${e.orderNo.isEmpty ? '' : ' · ${e.orderNo}'}',
                                      style: const TextStyle(fontSize: 10.5, color: Rgt.muted)),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('${e.isDebit ? '' : '-'}${money(e.amount)}',
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: e.isDebit ? Rgt.ink : Rgt.primary)),
                                const SizedBox(height: 3),
                                StatusChip(e.status),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  num _num(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;
}

class NewCustomerSheet extends StatefulWidget {
  const NewCustomerSheet({super.key});
  @override
  State<NewCustomerSheet> createState() => _NewCustomerSheetState();
}

class _NewCustomerSheetState extends State<NewCustomerSheet> {
  final _session = AppSession.instance;
  final _shop = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _area = TextEditingController();
  final _route = TextEditingController();
  final _address = TextEditingController();
  final _gstin = TextEditingController();
  final _state = TextEditingController(text: 'Delhi');
  final _credit = TextEditingController(text: '0');
  final _opening = TextEditingController(text: '0');
  String? _photo;
  double? _lat;
  double? _lng;
  int? _execId;
  late final Future<List<Map<String, dynamic>>> _execFuture =
      AppSession.instance.isAdmin ? _loadExecs() : Future.value(<Map<String, dynamic>>[]);

  Future<List<Map<String, dynamic>>> _loadExecs() async {
    final raw = await AppSession.instance.api.users();
    return asList(raw)
        .map((e) => asMap(e))
        .where((e) => '${e['role']}' == 'executive')
        .toList();
  }
  bool _busy = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_shop, _name, _phone, _area, _route, _address, _gstin, _state, _credit, _opening]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _takePhoto(bool camera) async {
    setState(() => _busy = true);
    try {
      final data = await FieldService.instance.pickPhoto(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 900,
        quality: 55,
      );
      if (data != null) setState(() => _photo = data);
    } catch (e) {
      if (mounted) showSnack(context, 'Photo nahi mili: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _takeLocation() async {
    setState(() => _busy = true);
    try {
      final p = await FieldService.instance.currentPosition();
      setState(() {
        _lat = p.latitude;
        _lng = p.longitude;
      });
      if (mounted) showSnack(context, 'Location mil gayi');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty && _shop.text.trim().isEmpty) {
      showSnack(context, 'Naam daalein', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await _session.api.createCustomer({
        'name': _name.text.trim().isEmpty ? _shop.text.trim() : _name.text.trim(),
        'shop_name': _shop.text.trim(),
        'phone': _phone.text.trim(),
        'area': _area.text.trim(),
        'route': _route.text.trim(),
        'address': _address.text.trim(),
        'gstin': _gstin.text.trim(),
        'state': _state.text.trim(),
        'credit_limit': double.tryParse(_credit.text) ?? 0,
        'opening_balance': double.tryParse(_opening.text) ?? 0,
        if (_photo != null) 'photo_url': _photo,
        if (_execId != null) 'assigned_executive_id': _execId,
        if (_lat != null) 'lat': _lat,
        if (_lng != null) 'lng': _lng,
        if (_lat != null) 'geo_address': '${_area.text.trim()} ${_route.text.trim()}'.trim(),
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          left: 16, right: 16, top: 16, bottom: MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Naya customer',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            TextField(
                controller: _shop,
                decoration: const InputDecoration(labelText: 'Dukaan ka naam')),
            const SizedBox(height: 10),
            TextField(
                controller: _name, decoration: const InputDecoration(labelText: 'Owner ka naam')),
            const SizedBox(height: 10),
            TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                decoration: const InputDecoration(
                    labelText: 'Mobile (10 digit)', counterText: ''),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                    child: TextField(
                        controller: _area,
                        decoration: const InputDecoration(labelText: 'Area'))),
                const SizedBox(width: 10),
                Expanded(
                    child: TextField(
                        controller: _route,
                        decoration: const InputDecoration(labelText: 'Route (R1)'))),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
                controller: _address, decoration: const InputDecoration(labelText: 'Address')),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                    child: TextField(
                        controller: _gstin,
                        decoration: const InputDecoration(labelText: 'GSTIN (optional)'))),
                const SizedBox(width: 10),
                Expanded(
                    child: TextField(
                        controller: _state, decoration: const InputDecoration(labelText: 'State'))),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                    child: TextField(
                        controller: _credit,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Credit limit ₹'))),
                const SizedBox(width: 10),
                Expanded(
                    child: TextField(
                        controller: _opening,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Opening udhaar ₹'))),
              ],
            ),
            if (AppSession.instance.isAdmin) ...[
              const SizedBox(height: 12),
              const Text('Executive assign karein',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _execFuture,
                builder: (context, snap) {
                  final list = snap.data ?? const <Map<String, dynamic>>[];
                  if (list.isEmpty) {
                    return const Text('Koi executive nahi mila',
                        style: TextStyle(fontSize: 11, color: Rgt.muted));
                  }
                  return Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final e in list)
                        ChoiceChip(
                          label: Text('${e['name']}'),
                          selected: _execId == (int.tryParse('${e['id']}') ?? 0),
                          showCheckmark: false,
                          selectedColor: Rgt.primary,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                              color: _execId == (int.tryParse('${e['id']}') ?? 0)
                                  ? Rgt.primary
                                  : Rgt.line),
                          labelStyle: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _execId == (int.tryParse('${e['id']}') ?? 0)
                                  ? Colors.white
                                  : const Color(0xFF48574E)),
                          onSelected: (_) => setState(
                              () => _execId = int.tryParse('${e['id']}')),
                        ),
                    ],
                  );
                },
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                ProductImage(imageUrl: _photo, width: 72, height: 72, radius: 10),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _busy ? null : () => _takePhoto(true),
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: const Text('Dukaan ki photo'),
                      ),
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _takeLocation,
                        icon: const Icon(Icons.my_location, size: 18),
                        label: Text(_lat == null
                            ? 'Shop ki GPS location'
                            : FieldService.coordsText(_lat!, _lng!)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
                _lat == null
                    ? 'Photo + GPS se pata chalta hai ki customer visit site par hui thi.'
                    : 'GPS capture ho gaya — save karte hi customer ke saath jud jayega.',
                style: const TextStyle(fontSize: 10.5, color: Rgt.muted)),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Customer add karein'),
            ),
            const SizedBox(height: 8),
            const Text('Customer isi mobile number se OTP login karega.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Rgt.muted)),
          ],
        ),
      ),
    );
  }
}
