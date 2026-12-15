import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  if (Platform.isAndroid) {
    // Phones: portrait only (the camera and forms are designed for it). Tablets may rotate.
    final v = WidgetsBinding.instance.platformDispatcher.views.first;
    final shortest = v.physicalSize.shortestSide / v.devicePixelRatio;
    if (shortest < 600) await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    // draw behind the system bars; the app handles the insets itself
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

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
      builder: (context, child) {
        // keep the layout intact when the phone's font size is set very large or very small
        final mq = MediaQuery.of(context);
        final dk = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          // clock / battery icons: dark on a light page, light on a dark page (every screen, not just ones with an app bar)
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: dk ? Brightness.light : Brightness.dark,
            statusBarBrightness: dk ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: dk ? Brightness.light : Brightness.dark,
            systemNavigationBarContrastEnforced: false,
          ),
          child: MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.2)),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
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
