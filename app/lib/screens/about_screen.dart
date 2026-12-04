import 'package:flutter/material.dart';

import '../core/brand.dart';
import '../core/theme.dart';

/// About Us - teeno login me available.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const BrandTitle('About Us', subtitle: 'RGT THE SMART CHOICE')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Rgt.primary,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Image.asset('assets/logo_white.png', height: 54),
                const SizedBox(height: 12),
                const Text('RGT The Smart Choice',
                    style: TextStyle(
                        color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                const Text('Wholesale & Retail · FMCG, Kirana aur Cattle Feed',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFB9C7DE), fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _card('Hamare baare me', [
            'RGT The Smart Choice, RGT Consumer Products (OPC) Pvt Ltd ka wholesale aur retail '
                'chain brand hai. Hum kirana stores, dairies aur general stores ko packaged rice, '
                'atta, maida, suji, soya badi, garam masala, dry fruits, FMCG products aur '
                'cattle feed supply karte hain.',
            'Is app se customers ghar/dukaan se order kar sakte hain, executive order confirm '
                'karke delivery karte hain, aur admin poora sale, stock, khata aur '
                'field team ek jagah manage karta hai.',
          ]),
          _card('App me kya milta hai', [
            'Customer: listing, offers, order, GST bill aur khata (len-den)',
            'Executive: order box, beat plan, GPS duty tracking, stock aur customer visits',
            'Admin: sale report, payment approval, stock verification, team tracking aur beat plan',
          ]),
          _card('Company', [
            'Brand: RGT The Smart Choice',
            'Parent company: ${BrandFooter.parent}',
            'Business: FMCG, Kirana staples aur Cattle Feed (wholesale + retail)',
            'Region: Delhi NCR aur aas-paas ke areas',
          ]),
          _card('Contact', [
            'Order ya complaint ke liye apne assigned sales executive se baat karein.',
            'Admin office timing: Monday se Saturday, 9:30 AM – 6:30 PM.',
          ]),
          const SizedBox(height: 8),
          const Text('Version 1.1.0',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Rgt.muted)),
          const SizedBox(height: 16),
          const BrandFooter(),
        ],
      ),
    );
  }

  Widget _card(String title, List<String> lines) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Rgt.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title.toUpperCase(),
                style: const TextStyle(
                    fontSize: 11, letterSpacing: .8, fontWeight: FontWeight.w800, color: Rgt.muted)),
            const SizedBox(height: 8),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 5, right: 8),
                      child: SizedBox(
                        width: 5,
                        height: 5,
                        child: DecoratedBox(
                            decoration: BoxDecoration(color: Rgt.accent, shape: BoxShape.circle)),
                      ),
                    ),
                    Expanded(
                      child: Text(line,
                          style: const TextStyle(fontSize: 12.8, height: 1.45, color: Rgt.ink)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
