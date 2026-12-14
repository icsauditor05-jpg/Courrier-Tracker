import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import 'core/api.dart';
import 'core/hub.dart';
import 'core/remote.dart';
import 'core/server.dart';
import 'ui/pair_page.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  pdfrxFlutterInitialize();

  final DataSource ds;
  HubServer? server;
  if (Platform.isAndroid || Platform.isIOS) {
    // Phone: no data of its own, everything lives on the PC
    ds = await RemoteApi.open();
  } else {
    // PC: owns the data and lets the phone connect
    final hub = await Hub.open();
    server = HubServer(hub);
    await server.start();
    ds = hub;
  }
  runApp(CourierApp(ds: ds, server: server));
}

class CourierApp extends StatelessWidget {
  final DataSource ds;
  final HubServer? server;
  const CourierApp({super.key, required this.ds, this.server});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Courier Desk',
      debugShowCheckedModeBanner: false,
      theme: OneUi.theme(Brightness.light),
      darkTheme: OneUi.theme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: ListenableBuilder(
        listenable: ds,
        builder: (context, _) {
          final d = ds;
          // First run on the phone: pair with the PC before anything else
          if (d is RemoteApi && !d.configured) return PairPage(api: d, first: true);
          return Shell(ds: ds, server: server);
        },
      ),
    );
  }
}
