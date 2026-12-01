import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

// ---------------------------------------------------------------- TARGETS

class TargetsScreen extends StatefulWidget {
  const TargetsScreen({super.key});
  @override
  State<TargetsScreen> createState() => _TargetsScreenState();
}

class _TargetsScreenState extends State<TargetsScreen> {
  final _session = AppSession.instance;
  String _date = todayIso();
  Map<String, dynamic>? _data;
  List<AppUser> _execs = [];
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
      final data = await _session.api.targets(_date);
      final users = await _session.api.users();
      setState(() {
        _data = data;
        _execs = users
            .map((e) => AppUser(asMap(e)))
            .where((u) => u.role == 'executive')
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

  Future<void> _setTarget() async {
    final amount = TextEditingController();
    int? execId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Daily target'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int?>(
                initialValue: execId,
                decoration: const InputDecoration(labelText: 'Kiske liye'),
                items: [
                  const DropdownMenuItem<int?>(value: null, child: Text('Sabke liye (company)')),
                  for (final u in _execs)
                    DropdownMenuItem<int?>(value: u.id, child: Text(u.name)),
                ],
                onChanged: (v) => setSt(() => execId = v),
              ),
              const SizedBox(height: 10),
              TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Target amount ₹')),
            ],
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
      await _session.api
          .setTarget(_date, double.tryParse(amount.text) ?? 0, executiveId: execId);
      await _load();
      if (mounted) showSnack(context, 'Target save ho gaya');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = asList(_data?['targets']);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Target'),
        actions: [
          IconButton(onPressed: _setTarget, icon: const Icon(Icons.add)),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(_error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    AppCard(
                      child: InfoRow('Date', prettyDate(_date), bold: true),
                    ),
                    const SectionTitle('Targets'),
                    if (rows.isEmpty)
                      const AppCard(
                          child: Text('Is din ka target set nahi hai',
                              style: TextStyle(color: Rgt.muted))),
                    for (final t in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          child: Column(
                            children: [
                              InfoRow('${t['executive_name'] ?? 'Company (sab)'}',
                                  money(num.tryParse('${t['target_amount']}') ?? 0),
                                  bold: true),
                              InfoRow('Achieved',
                                  money(num.tryParse('${t['achieved']}') ?? 0),
                                  valueColor: Rgt.primary),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }
}

// ---------------------------------------------------------------- USERS

class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});
  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _session = AppSession.instance;
  List<AppUser> _users = [];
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
      final raw = await _session.api.users();
      setState(() {
        _users = raw.map((e) => AppUser(asMap(e))).toList();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _newExecutive() async {
    final name = TextEditingController();
    final username = TextEditingController();
    final password = TextEditingController();
    final phone = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Naya executive'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Naam')),
              const SizedBox(height: 8),
              TextField(
                  controller: username,
                  decoration: const InputDecoration(labelText: 'Username')),
              const SizedBox(height: 8),
              TextField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password')),
              const SizedBox(height: 8),
              TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Mobile')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _session.api.createUser({
        'role': 'executive',
        'name': name.text.trim(),
        'username': username.text.trim(),
        'password': password.text,
        'phone': phone.text.trim(),
      });
      await _load();
      if (mounted) showSnack(context, 'Executive add ho gaya');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _toggle(AppUser u) async {
    try {
      await _session.api.updateUser(u.id, {'active': u.active ? 0 : 1});
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _resetPassword(AppUser u) async {
    final pass = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Password reset — ${u.name}'),
        content: TextField(
            controller: pass,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Naya password')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _session.api.updateUser(u.id, {'password': pass.text});
      if (mounted) showSnack(context, 'Password reset ho gaya');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Team & Logins'),
        actions: [
          IconButton(onPressed: _newExecutive, icon: const Icon(Icons.person_add_alt)),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(_error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    for (final u in _users)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(u.name,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700, fontSize: 13.5)),
                                        Text(
                                            '${u.role} · ${u.username.isEmpty ? u.phone : u.username}',
                                            style: const TextStyle(
                                                fontSize: 11, color: Rgt.muted)),
                                      ],
                                    ),
                                  ),
                                  StatusChip(u.active ? 'approved' : 'rejected',
                                      customLabel: u.active ? 'Active' : 'Blocked'),
                                ],
                              ),
                              if (u.role != 'customer') ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    if (u.role != 'admin')
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () => _toggle(u),
                                          child: Text(u.active ? 'Block' : 'Unblock',
                                              style: const TextStyle(fontSize: 12)),
                                        ),
                                      ),
                                    if (u.role != 'admin') const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () => _resetPassword(u),
                                        child: const Text('Password reset',
                                            style: TextStyle(fontSize: 12)),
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
                ),
    );
  }
}

// ---------------------------------------------------------------- SETTINGS

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _session = AppSession.instance;
  final _controllers = <String, TextEditingController>{};
  bool _loading = true;
  bool _saving = false;
  bool _whatsappReady = false;
  String? _error;

  static const _fields = [
    ['company_name', 'Company name'],
    ['brand_name', 'Brand name'],
    ['gstin', 'GSTIN'],
    ['pan', 'PAN'],
    ['address', 'Address'],
    ['state', 'State (place of supply)'],
    ['phone', 'Phone'],
    ['email', 'Email'],
    ['invoice_prefix', 'Invoice prefix'],
    ['bank_name', 'Bank name'],
    ['bank_account', 'Account no'],
    ['bank_ifsc', 'IFSC'],
    ['upi_id', 'UPI ID'],
    ['terms', 'Terms & conditions'],
    ['whatsapp_number', 'Company WhatsApp number'],
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _session.api.settings();
      for (final f in _fields) {
        _controllers[f[0]] = TextEditingController(text: '${data[f[0]] ?? ''}');
      }
      _whatsappReady = data['whatsapp_ready'] == true;
      setState(() => _loading = false);
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _session.api.saveSettings(
          _controllers.map((k, v) => MapEntry(k, v.text.trim())));
      if (mounted) showSnack(context, 'Settings save ho gayi');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Company Settings')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(_error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    AppCard(
                      child: Text(
                        _whatsappReady
                            ? 'WhatsApp: Cloud API se auto-send chalu hai.'
                            : 'WhatsApp: link mode (message copy karke bhejna) chalu hai.',
                        style: const TextStyle(fontSize: 12, color: Rgt.muted),
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final f in _fields) ...[
                      TextField(
                        controller: _controllers[f[0]],
                        maxLines: f[0] == 'address' || f[0] == 'terms' ? 2 : 1,
                        decoration: InputDecoration(labelText: f[1]),
                      ),
                      const SizedBox(height: 10),
                    ],
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Settings save karein'),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
    );
  }
}
