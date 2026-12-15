import 'dart:io';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/server.dart';
import 'carriers_page.dart';
import 'customers_page.dart';
import 'home_page.dart';
import 'scan_page.dart';
import 'settings_page.dart';
import 'theme.dart';

/// Navigation frame, identical on PC and phone: one column of floating cards with a rounded
/// floating bar at the bottom. On a wide PC window the column is centred, not split in panels.
class Shell extends StatefulWidget {
  final DataSource ds;
  final HubServer? server;
  const Shell({super.key, required this.ds, this.server});
  @override
  State<Shell> createState() => _ShellState();
}

class _Dest {
  final String id;
  final String label;
  final IconData icon;
  final IconData selected;
  const _Dest(this.id, this.label, this.icon, this.selected);
}

class _ShellState extends State<Shell> {
  int _i = 0;

  late final List<_Dest> _dests = [
    const _Dest('couriers', 'Couriers', Icons.local_shipping_outlined, Icons.local_shipping_rounded),
    if (Platform.isAndroid) const _Dest('scan', 'Scan', Icons.qr_code_scanner_rounded, Icons.qr_code_scanner_rounded),
    const _Dest('customers', 'Customers', Icons.people_outline_rounded, Icons.people_alt_rounded),
    const _Dest('carriers', 'Couriers Co.', Icons.support_agent_outlined, Icons.support_agent_rounded),
    const _Dest('settings', 'Settings', Icons.settings_outlined, Icons.settings_rounded),
  ];

  Widget _page(String id) {
    switch (id) {
      case 'scan':
        return ScanPage(ds: widget.ds);
      case 'customers':
        return CustomersPage(ds: widget.ds);
      case 'carriers':
        return CarriersPage(ds: widget.ds);
      case 'settings':
        return SettingsPage(ds: widget.ds, server: widget.server);
      default:
        return HomePage(ds: widget.ds, wide: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = OneUi.dark(context);
    final narrow = MediaQuery.of(context).size.width < 350;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1800),
            child: _page(_dests[_i].id),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Material(
                color: OneUi.card(context),
                elevation: dark ? 6 : 4,
                shadowColor: Colors.black.withValues(alpha: .28),
                surfaceTintColor: Colors.transparent,
                shape: StadiumBorder(side: BorderSide(color: dark ? Colors.transparent : OneUi.border(context))),
                clipBehavior: Clip.antiAlias,
                child: NavigationBar(
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  height: narrow ? 62 : 68,
                  // very narrow phones: show only the selected label so nothing is squeezed
                  labelBehavior: narrow ? NavigationDestinationLabelBehavior.onlyShowSelected : NavigationDestinationLabelBehavior.alwaysShow,
                  selectedIndex: _i,
                  onDestinationSelected: (v) => setState(() => _i = v),
                  destinations: [
                    for (final d in _dests) NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selected), label: d.label, tooltip: d.label),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
