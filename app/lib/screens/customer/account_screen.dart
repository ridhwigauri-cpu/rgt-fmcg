import 'package:flutter/material.dart';

import '../../core/logout.dart';
import '../../core/profile.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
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
      final data = await _session.api.customer(_session.customerId);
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
      appBar: AppBar(
        title: const Text('Mera Account'),
        actions: [
              const ProfilePhotoButton(size: 32),
              IconButton(
            tooltip: 'Logout',
            onPressed: () async {
              final ok = await confirmDialog(context, 'Logout', 'Logout karna hai?');
              if (ok) {
                await performLogout(context);
              }
            },
            icon: const Icon(Icons.logout),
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
                      _balanceCards(),
                      const SizedBox(height: 12),
                      _profileCard(),
                      const SectionTitle('Khata (len-den)'),
                      _ledgerList(),
                      const SizedBox(height: 20),
                      TextButton(
                        onPressed: () async {
                          final ok = await confirmDialog(context, 'Logout', 'Logout karna hai?');
                          if (ok) await performLogout(context);
                        },
                        child: const Text('Logout', style: TextStyle(color: Rgt.red)),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _balanceCards() {
    final b = asMap(_data?['balance']);
    return Row(
      children: [
        Expanded(
          child: StatCard(
            label: 'Baki (len-den)',
            value: money(double.tryParse('${b['balance'] ?? 0}') ?? 0),
            dark: true,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatCard(
            label: 'Kharida',
            value: money(double.tryParse('${b['total_sale'] ?? 0}') ?? 0),
            sub: 'Jama: ${money(double.tryParse('${b['total_paid'] ?? 0}') ?? 0)}',
          ),
        ),
      ],
    );
  }

  Widget _profileCard() {
    final c = _data == null ? null : Customer(_data!);
    if (c == null) return const SizedBox();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(c.displayName,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          Text('${c.name} · ${c.phone}',
              style: const TextStyle(fontSize: 12, color: Rgt.muted)),
          const SizedBox(height: 6),
          Text('${c.area}${c.route.isEmpty ? '' : ' · Route ${c.route}'}',
              style: const TextStyle(fontSize: 12, color: Rgt.muted)),
          Text('Credit limit: ${money(c.creditLimit)}',
              style: const TextStyle(fontSize: 12, color: Rgt.muted)),
        ],
      ),
    );
  }

  Widget _ledgerList() {
    final entries = asList(_data?['ledger']).map((e) => LedgerEntry(e)).toList();
    if (entries.isEmpty) {
      return const AppCard(child: Text('Koi entry nahi', style: TextStyle(color: Rgt.muted)));
    }
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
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
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        Text(
                            '${prettyDate(e.createdAt)}${e.mode.isEmpty || e.mode == 'na' ? '' : ' · ${e.mode}'}',
                            style: const TextStyle(fontSize: 11, color: Rgt.muted)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${e.isDebit ? '' : '-'}${money(e.amount)}',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: e.isDebit ? Rgt.ink : Rgt.primary),
                      ),
                      const SizedBox(height: 3),
                      StatusChip(e.status),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
