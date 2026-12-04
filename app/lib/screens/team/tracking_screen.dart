import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/brand.dart';
import '../../core/models.dart';
import '../../core/session.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Admin: executive ka real-time movement (duty, beat, km, last location).
class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key});
  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  final _session = AppSession.instance;
  List<TrackingRow> _rows = [];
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
      final raw = await _session.api.tracking();
      setState(() {
        _rows = raw.map((e) => TrackingRow(asMap(e))).toList();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _openDetail(TrackingRow row) async {
    List<dynamic> pings = [];
    try {
      pings = await _session.api.locations(executiveId: row.executiveId);
    } catch (_) {}
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TrackingDetail(row: row, pings: pings),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandTitle('Executive Tracking', subtitle: 'LIVE MOVEMENT'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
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
                      if (_rows.isEmpty)
                        const EmptyView('Koi executive nahi mila', icon: Icons.person_off_outlined),
                      for (final r in _rows) ...[
                        AppCard(
                          onTap: () => _openDetail(r),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: r.onDuty ? Rgt.primarySoft : Rgt.line,
                                    child: Text(
                                      r.name.isEmpty ? '?' : r.name.substring(0, 1).toUpperCase(),
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: r.onDuty ? Rgt.primary : Rgt.muted),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(r.name,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w800, fontSize: 13.5)),
                                        Text(
                                            r.beatName.isEmpty
                                                ? 'Beat select nahi kiya'
                                                : 'Beat: ${r.beatName}',
                                            style: const TextStyle(
                                                fontSize: 11.5, color: Rgt.muted)),
                                      ],
                                    ),
                                  ),
                                  StatusChip(r.onDuty ? 'approved' : 'cancelled',
                                      customLabel: r.onDuty ? 'Duty ON' : 'Duty OFF'),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  _stat('Aaj ki doori', '${r.kmToday} km'),
                                  _stat('Pings', '${r.pingCount}'),
                                  _stat('Last seen',
                                      r.lastSeen.isEmpty ? '-' : prettyDateTime(r.lastSeen)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: r.hasLocation
                                          ? () async {
                                              await Clipboard.setData(
                                                  ClipboardData(text: r.mapsUrl));
                                              if (context.mounted) {
                                                showSnack(context, 'Location link copy ho gaya');
                                              }
                                            }
                                          : null,
                                      icon: const Icon(Icons.location_on_outlined, size: 16),
                                      label: Text(r.hasLocation ? 'Location copy' : 'Location nahi'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                          minimumSize: const Size(0, 40)),
                                      onPressed: () => _openDetail(r),
                                      child: const Text('Path dekhein'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 9.5, letterSpacing: .5, color: Rgt.muted)),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _TrackingDetail extends StatelessWidget {
  const _TrackingDetail({required this.row, required this.pings});
  final TrackingRow row;
  final List<dynamic> pings;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${row.name} — aaj ka path',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              StatusChip(row.onDuty ? 'approved' : 'cancelled',
                  customLabel: row.onDuty ? 'Duty ON' : 'Duty OFF'),
            ],
          ),
          const SizedBox(height: 6),
          Text(
              'Doori: ${row.kmToday} km · Pings: ${row.pingCount}'
              '${row.beatName.isEmpty ? '' : ' · Beat: ${row.beatName}'}',
              style: const TextStyle(fontSize: 12, color: Rgt.muted)),
          const SizedBox(height: 12),
          if (row.hasLocation)
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: row.mapsUrl));
                if (context.mounted) showSnack(context, 'Google Maps link copy ho gaya');
              },
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Last location ka Maps link copy karein'),
            ),
          const SizedBox(height: 14),
          if (pings.isEmpty)
            const Text('Aaj koi location ping nahi aaya',
                style: TextStyle(fontSize: 12.5, color: Rgt.muted))
          else
            for (final p in pings.reversed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    const Icon(Icons.place, size: 14, color: Rgt.accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${prettyDateTime('${asMap(p)['recorded_at']}')}  ·  '
                        '${double.tryParse('${asMap(p)['lat']}')?.toStringAsFixed(5)}, '
                        '${double.tryParse('${asMap(p)['lng']}')?.toStringAsFixed(5)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
