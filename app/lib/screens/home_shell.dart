import 'package:flutter/material.dart';

import '../core/brand.dart';
import '../core/logout.dart';
import '../core/profile.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import 'about_screen.dart';
import 'customer/account_screen.dart';
import 'customer/cart_screen.dart';
import 'customer/customer_orders_screen.dart';
import 'customer/offers_screen.dart';
import 'customer/shop_screen.dart';
import 'team/admin_screens.dart';
import 'team/customers_screen.dart';
import 'team/deletion_screen.dart';
import 'team/dashboard_screen.dart';
import 'team/listings_screen.dart';
import 'team/loading_sheet_screen.dart';
import 'team/order_box_screen.dart';
import 'team/beats_screen.dart';
import 'team/payments_screen.dart';
import 'team/tracking_screen.dart';
import 'team/reports_screen.dart';

class _Destination {
  const _Destination(this.icon, this.label, this.builder);
  final IconData icon;
  final String label;
  final WidgetBuilder builder;
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _session = AppSession.instance;
  int _index = 0;

  List<_Destination> get _destinations {
    if (_session.isCustomer) {
      return [
        _Destination(Icons.storefront_outlined, 'Shop', (_) => const ShopScreen()),
        _Destination(Icons.shopping_cart_outlined, 'Cart', (_) => const CartScreen()),
        _Destination(Icons.receipt_long_outlined, 'Orders', (_) => const CustomerOrdersScreen()),
        _Destination(Icons.local_offer_outlined, 'Offers', (_) => const OffersScreen()),
        _Destination(Icons.account_balance_wallet_outlined, 'Account', (_) => const AccountScreen()),
        _Destination(Icons.info_outline, 'About', (_) => const AboutScreen()),
      ];
    }
    if (_session.isExecutive) {
      return [
        _Destination(Icons.dashboard_outlined, 'Dashboard', (_) => const DashboardScreen()),
        _Destination(Icons.inbox_outlined, 'Orders', (_) => const OrderBoxScreen()),
        _Destination(Icons.local_shipping_outlined, 'Loading', (_) => const LoadingSheetScreen()),
        _Destination(Icons.inventory_2_outlined, 'Items', (_) => const ListingsScreen()),
        _Destination(Icons.more_horiz, 'More', (_) => const _MoreScreen()),
      ];
    }
    return [
      _Destination(Icons.dashboard_outlined, 'Dashboard', (_) => const DashboardScreen()),
      _Destination(Icons.receipt_long_outlined, 'Orders', (_) => const OrderBoxScreen(adminView: true)),
      _Destination(Icons.payments_outlined, 'Payments', (_) => const PaymentsScreen()),
      _Destination(Icons.local_shipping_outlined, 'Loading', (_) => const LoadingSheetScreen()),
      _Destination(Icons.more_horiz, 'More', (_) => const _MoreScreen()),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final dests = _destinations;
    if (_index >= dests.length) _index = 0;
    final wide = isTablet(context);
    final pages = dests.map((d) => d.builder(context)).toList();
    final body = IndexedStack(index: _index, children: pages);

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              backgroundColor: Colors.white,
              indicatorColor: Rgt.primarySoft,
              labelType: NavigationRailLabelType.all,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: BrandLogo(markOnly: true, height: 36),
              ),
              destinations: [
                for (final d in dests)
                  NavigationRailDestination(
                    icon: d.label == 'Cart' && _session.cartCount > 0
                        ? Badge(label: Text('${_session.cartCount}'), child: Icon(d.icon))
                        : Icon(d.icon),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: const Border(top: BorderSide(color: Rgt.line)),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 14,
                    offset: const Offset(0, -3)),
              ],
            ),
            child: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        backgroundColor: Colors.white,
        indicatorColor: Rgt.primarySoft,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (final d in dests)
            NavigationDestination(
              icon: d.label == 'Cart' && _session.cartCount > 0
                  ? Badge(label: Text('${_session.cartCount}'), child: Icon(d.icon))
                  : Icon(d.icon),
              label: d.label,
            ),
        ],
            ),
          ),
          const BrandFooter(compact: true),
        ],
      ),
    );
  }
}

class _MoreScreen extends StatelessWidget {
  const _MoreScreen();

  @override
  Widget build(BuildContext context) {
    final session = AppSession.instance;
    final items = <List<Object>>[];
    if (session.isExecutive) {
      items.addAll([
        ['Customers', Icons.people_outline, const CustomersScreen()],
        ['Collections', Icons.payments_outlined, const PaymentsScreen()],
        ['Offers', Icons.local_offer_outlined, const OffersScreen()],
        ['About Us', Icons.info_outline, const AboutScreen()],
      ]);
    } else {
      items.addAll([
        ['Listings', Icons.inventory_2_outlined, const ListingsScreen()],
        ['Offers', Icons.local_offer_outlined, const OffersScreen()],
        ['Customers', Icons.people_outline, const CustomersScreen()],
        ['Executive Tracking', Icons.my_location, const TrackingScreen()],
        ['Beat Plan', Icons.route_outlined, const BeatsScreen()],
        ['Reports', Icons.bar_chart, const ReportsScreen()],
        ['Stock', Icons.warehouse_outlined, const _StockReportWrapper()],
        ['Targets', Icons.flag_outlined, const TargetsScreen()],
        ['Team & Logins', Icons.group_outlined, const UsersScreen()],
        ['Delete & Archive', Icons.delete_outline, const DeletionScreen()],
        ['Settings', Icons.settings_outlined, const SettingsScreen()],
        ['About Us', Icons.info_outline, const AboutScreen()],
      ]);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('More'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: () async {
              final ok = await confirmDialog(context, 'Logout', 'Logout karna hai?');
              if (ok) await performLogout(context);
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          AppCard(
            child: Row(
              children: [
                const ProfilePhotoButton(size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(session.displayName,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 14)),
                      Text(session.role.toUpperCase(),
                          style: const TextStyle(
                              fontSize: 10.5, letterSpacing: .8, color: Rgt.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final item in items)
                  ListTile(
                    leading: Icon(item[1] as IconData, color: Rgt.primary),
                    title: Text('${item[0]}'),
                    trailing: const Icon(Icons.chevron_right, color: Rgt.muted),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => item[2] as Widget)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () async {
              final ok = await confirmDialog(context, 'Logout', 'Logout karna hai?');
              if (ok) await performLogout(context);
            },
            child: const Text('Logout', style: TextStyle(color: Rgt.red)),
          ),
        ],
      ),
    );
  }
}

/// Stock tab reports ke andar hai — More se seedha wahan le jaate hain.
class _StockReportWrapper extends StatelessWidget {
  const _StockReportWrapper();
  @override
  Widget build(BuildContext context) => const ReportsScreen();
}
