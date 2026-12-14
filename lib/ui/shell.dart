import 'dart:io';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/server.dart';
import 'customers_page.dart';
import 'home_page.dart';
import 'scan_page.dart';
import 'settings_page.dart';

/// Navigation frame. Wide screen (PC) = rail on the left; phone = rounded bottom bar.
/// The pages inside are the same widgets on both.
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
    const _Dest('settings', 'Settings', Icons.settings_outlined, Icons.settings_rounded),
  ];

  Widget _page(String id, bool wide) {
    switch (id) {
      case 'scan':
        return ScanPage(ds: widget.ds);
      case 'customers':
        return CustomersPage(ds: widget.ds);
      case 'settings':
        return SettingsPage(ds: widget.ds, server: widget.server);
      default:
        return HomePage(ds: widget.ds, wide: wide);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;
    final page = SafeArea(bottom: false, child: _page(_dests[_i].id, wide));
    if (wide) {
      return Scaffold(
        body: Row(children: [
          NavigationRail(
            selectedIndex: _i,
            onDestinationSelected: (v) => setState(() => _i = v),
            labelType: NavigationRailLabelType.all,
            leading: const Padding(
              padding: EdgeInsets.fromLTRB(0, 18, 0, 10),
              child: Icon(Icons.local_shipping_rounded, size: 30, color: Color(0xFF3E91FF)),
            ),
            destinations: [
              for (final d in _dests)
                NavigationRailDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selected), label: Text(d.label)),
            ],
          ),
          Expanded(child: page),
        ]),
      );
    }
    return Scaffold(
      body: page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: [
          for (final d in _dests) NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selected), label: d.label),
        ],
      ),
    );
  }
}
