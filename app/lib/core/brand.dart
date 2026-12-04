import 'package:flutter/material.dart';

import 'theme.dart';

/// Background me halka RGT logo (watermark) - sabhi screens par.
/// Scaffold ka background transparent hai (theme me), isliye ye peeche dikhta hai.
class BrandWatermark extends StatelessWidget {
  const BrandWatermark({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Rgt.bg,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: Alignment.center,
                child: FractionallySizedBox(
                  widthFactor: 0.72,
                  child: Opacity(
                    opacity: 0.055,
                    child: Image.asset('assets/logo_mark.png', fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// AppBar ke liye brand title - logo mark + naam.
class BrandTitle extends StatelessWidget {
  const BrandTitle(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset('assets/logo_mark.png', height: 26),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              if (subtitle != null)
                Text(subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 9.5, letterSpacing: .6, color: Rgt.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Brand footer - parent company + copyright.
class BrandFooter extends StatelessWidget {
  const BrandFooter({super.key, this.compact = false, this.dark = true});
  final bool compact;
  final bool dark;

  static const String brand = 'RGT The Smart Choice';
  static const String parent = 'RGT Consumer Products (OPC) Pvt Ltd';
  static const String copyright = '© 2026 RGT Consumer Products (OPC) Pvt Ltd';

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : Rgt.ink;
    final sub = dark ? const Color(0xFFB9C7DE) : Rgt.muted;
    return Container(
      width: double.infinity,
      color: dark ? Rgt.primary : Colors.white,
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 6 : 14),
      child: compact
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset('assets/logo_mark_white.png', height: 14),
                const SizedBox(width: 6),
                Flexible(
                  child: Text('$brand · $copyright',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 9.5, color: sub)),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset('assets/logo_mark_white.png', height: 20),
                    const SizedBox(width: 8),
                    Text(brand,
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800, color: fg)),
                  ],
                ),
                const SizedBox(height: 6),
                Text('A unit of $parent',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: sub)),
                const SizedBox(height: 2),
                Text('$copyright · All rights reserved',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: sub)),
              ],
            ),
    );
  }
}
