import 'package:flutter/material.dart';

import 'theme.dart';

class StatusStyle {
  const StatusStyle(this.bg, this.fg, this.label);
  final Color bg;
  final Color fg;
  final String label;
}

StatusStyle orderStatusStyle(String status) {
  switch (status) {
    case 'placed':
      return const StatusStyle(Rgt.blueSoft, Rgt.blue, 'Order mila');
    case 'confirmed':
      return const StatusStyle(Color(0xFFE7F3FF), Color(0xFF0369A1), 'Confirmed');
    case 'ready':
      return const StatusStyle(Rgt.amberSoft, Rgt.amber, 'Ready');
    case 'loaded':
      return const StatusStyle(Rgt.violetSoft, Rgt.violet, 'Loaded');
    case 'delivered':
      return const StatusStyle(Rgt.primarySoft, Rgt.primary, 'Delivered');
    case 'cancelled':
      return const StatusStyle(Rgt.redSoft, Rgt.red, 'Cancelled');
    case 'pending':
      return const StatusStyle(Rgt.amberSoft, Rgt.amber, 'Approval pending');
    case 'approved':
      return const StatusStyle(Rgt.primarySoft, Rgt.primary, 'Approved');
    case 'rejected':
      return const StatusStyle(Rgt.redSoft, Rgt.red, 'Rejected');
    default:
      return StatusStyle(Rgt.bg, Rgt.muted, status);
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key, this.customLabel});
  final String status;
  final String? customLabel;

  @override
  Widget build(BuildContext context) {
    final s = orderStatusStyle(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: s.bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        customLabel ?? s.label,
        style: TextStyle(color: s.fg, fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.label, required this.value, this.sub, this.dark = false});
  final String label;
  final String value;
  final String? sub;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? Rgt.primary : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: dark ? Rgt.primary : Rgt.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label.toUpperCase(),
              style: TextStyle(
                fontSize: 10.5,
                letterSpacing: .8,
                fontWeight: FontWeight.w700,
                color: dark ? const Color(0xFFB7DCC6) : Rgt.muted,
              )),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: dark ? Colors.white : Rgt.ink,
              )),
          if (sub != null)
            Text(sub!,
                style: TextStyle(
                    fontSize: 11.5, color: dark ? const Color(0xFFCFE7D8) : Rgt.muted)),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(text.toUpperCase(),
                style: const TextStyle(
                    fontSize: 11.5, letterSpacing: .9, fontWeight: FontWeight.w800, color: Rgt.muted)),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Rgt.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.bold = false, this.valueColor});
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontSize: bold ? 15 : 13.5,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
                    color: bold ? Rgt.ink : Rgt.muted)),
          ),
          Text(value,
              style: TextStyle(
                  fontSize: bold ? 16 : 13.5,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  color: valueColor ?? Rgt.ink)),
        ],
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView(this.message, {super.key, this.icon = Icons.inbox_outlined, this.action});
  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: Rgt.muted),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Rgt.muted)),
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView(this.message, {super.key, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 40, color: Rgt.red),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onRetry, child: const Text('Dobara koshish karein')),
            ],
          ],
        ),
      ),
    );
  }
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? Rgt.red : Rgt.ink,
      duration: Duration(seconds: error ? 4 : 2),
    ));
}

Future<bool> confirmDialog(BuildContext context, String title, String message,
    {String yes = 'Haan', String no = 'Nahi'}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(no)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
      ],
    ),
  );
  return res ?? false;
}

/// Tablet / phone ke hisaab se columns.
int responsiveColumns(BuildContext context, {double minWidth = 320, int max = 4}) {
  final width = MediaQuery.of(context).size.width;
  final cols = (width / minWidth).floor();
  return cols.clamp(1, max);
}

bool isTablet(BuildContext context) => MediaQuery.of(context).size.width >= 700;


/// RGT logo (assets/ me). markOnly = sirf cart mark.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 30, this.markOnly = false});
  final double height;
  final bool markOnly;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      markOnly ? 'assets/logo_mark.png' : 'assets/logo.png',
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );
  }
}
