import 'package:flutter/material.dart';

import '../../core/brand.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Admin: beat plan banao (area/route wise), aur aaj ke visits dekho.
class BeatsScreen extends StatefulWidget {
  const BeatsScreen({super.key});
  @override
  State<BeatsScreen> createState() => _BeatsScreenState();
}

class _BeatsScreenState extends State<BeatsScreen> {
  final _session = AppSession.instance;
  List<Beat> _beats = [];
  List<Map<String, dynamic>> _visits = [];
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
      final raw = await _session.api.beats();
      final visits = await _session.api.beatVisits().catchError((_) => <dynamic>[]);
      setState(() {
        _beats = raw.map((e) => Beat(asMap(e))).toList();
        _visits = asList(visits);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _edit([Beat? beat]) async {
    final name = TextEditingController(text: beat?.name ?? '');
    final area = TextEditingController(text: beat?.area ?? '');
    final route = TextEditingController(text: beat?.route ?? '');
    final day = TextEditingController(text: beat?.dayOfWeek ?? 'Mon-Sat');
    final note = TextEditingController(text: beat?.note ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(beat == null ? 'Naya beat' : 'Beat edit'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Beat ka naam')),
              const SizedBox(height: 8),
              TextField(controller: area, decoration: const InputDecoration(labelText: 'Area')),
              const SizedBox(height: 8),
              TextField(
                  controller: route,
                  decoration: const InputDecoration(
                      labelText: 'Route code', hintText: 'jaise R1 (customers se match hoga)')),
              const SizedBox(height: 8),
              TextField(
                  controller: day,
                  decoration: const InputDecoration(labelText: 'Din', hintText: 'Mon-Sat / all')),
              const SizedBox(height: 8),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'Note')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    final body = {
      'name': name.text.trim(),
      'area': area.text.trim(),
      'route': route.text.trim(),
      'day_of_week': day.text.trim(),
      'note': note.text.trim(),
    };
    try {
      if (beat == null) {
        await _session.api.createBeat(body);
      } else {
        await _session.api.updateBeat(beat.id, body);
      }
      await _load();
      if (mounted) showSnack(context, 'Beat save ho gaya');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _toggle(Beat beat) async {
    try {
      await _session.api.updateBeat(beat.id, {'active': beat.active ? 0 : 1});
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandTitle('Beat Plan', subtitle: 'AREA / ROUTE WISE'),
        actions: [
          IconButton(onPressed: () => _edit(), icon: const Icon(Icons.add)),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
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
                      const SectionTitle('Beats'),
                      if (_beats.isEmpty)
                        const AppCard(
                            child: Text('Koi beat nahi — + se naya beat banayein',
                                style: TextStyle(color: Rgt.muted))),
                      for (final b in _beats)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            onTap: () => _edit(b),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(b.name,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700, fontSize: 13.5)),
                                      Text(b.subtitle,
                                          style: const TextStyle(
                                              fontSize: 11.5, color: Rgt.muted)),
                                      if (b.note.isNotEmpty)
                                        Text(b.note,
                                            style: const TextStyle(
                                                fontSize: 11, color: Rgt.muted)),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => _toggle(b),
                                  child: Text(b.active ? 'Band' : 'Chalu',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: b.active ? Rgt.red : Rgt.accent)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SectionTitle('Aaj ke beat visits'),
                      if (_visits.isEmpty)
                        const AppCard(
                            child: Text('Aaj kisi executive ne beat select nahi kiya',
                                style: TextStyle(color: Rgt.muted))),
                      for (final v in _visits)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('${v['executive_name'] ?? '-'} · ${v['beat_name'] ?? ''}',
                                          style: const TextStyle(
                                              fontSize: 12.5, fontWeight: FontWeight.w700)),
                                      Text(
                                          'Start: ${prettyDateTime('${v['started_at']}')}'
                                          '${v['ended_at'] == null ? ' · chalu' : ' · band'}',
                                          style: const TextStyle(
                                              fontSize: 11, color: Rgt.muted)),
                                    ],
                                  ),
                                ),
                                StatusChip(v['ended_at'] == null ? 'approved' : 'placed',
                                    customLabel: v['ended_at'] == null ? 'Active' : 'Closed'),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}
