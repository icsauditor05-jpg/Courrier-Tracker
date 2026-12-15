import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/api.dart';
import '../core/hub.dart';
import '../core/remote.dart';
import '../core/server.dart';
import 'pair_page.dart';
import 'theme.dart';
import 'widgets.dart';

/// PC: shows the pairing QR. Phone: shows connection state and lets you pair / re-pair.
class SettingsPage extends StatefulWidget {
  final DataSource ds;
  final HubServer? server;
  const SettingsPage({super.key, required this.ds, this.server});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _courier = TextEditingController(text: widget.ds.snap.defaultCourier);
  String? _payload;
  List<String> _ips = const [];

  @override
  void initState() {
    super.initState();
    _loadPair();
  }

  Future<void> _loadPair() async {
    if (widget.server == null) return;
    final p = await widget.server!.pairingPayload();
    final ips = await HubServer.lanAddresses();
    if (mounted) {
      setState(() {
        _payload = p;
        _ips = ips;
      });
    }
  }

  @override
  void dispose() {
    _courier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ds = widget.ds;
    return CustomScrollView(slivers: [
      const OneAppBar('Settings'),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList(
          delegate: SliverChildListDelegate([
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width >= 900 ? 1400 : 820),
                child: ds is Hub ? _hub(context, ds) : _phone(context, ds as RemoteApi),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }

  // ------------------------------------------------------------------ PC
  Widget _hub(BuildContext context, Hub hub) {
    final left = <Widget>[
      const SectionLabel('CONNECT THE ANDROID PHONE', icon: Icons.phone_android_rounded),
      OneCard(
        child: Column(children: [
          if (widget.server?.startError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(widget.server!.startError!, style: const TextStyle(color: OneUi.red)),
            ),
          if (_payload != null)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
              child: QrImageView(data: _payload!, size: 220, backgroundColor: Colors.white),
            ),
          const SizedBox(height: 14),
          const Text('Open the app on the phone and scan this code once.', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text('Same Wi-Fi required. PC address: ${_ips.isEmpty ? '-' : _ips.join(', ')}  ·  port ${hub.port}',
              textAlign: TextAlign.center, style: TextStyle(color: OneUi.muted(context))),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('Token  ', style: TextStyle(color: OneUi.muted(context))),
            SelectableText(hub.token, style: const TextStyle(fontFamily: 'Consolas', fontWeight: FontWeight.w800)),
            IconButton(
              tooltip: 'Copy token',
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: hub.token));
                toast(context, 'Token copied');
              },
            ),
          ]),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: () async {
              if (await confirm(context, 'Generate a new token?', 'Phones already paired must scan the new QR code again.', yes: 'Generate', icon: Icons.key_rounded)) {
                await hub.regenerateToken();
                _loadPair();
              }
            },
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Generate new token'),
          ),
        ]),
      ),
    ];
    final right = <Widget>[
      const SectionLabel('GENERAL', icon: Icons.tune_rounded),
      OneCard(
        child: Column(children: [
          OneField('Default courier company', _courier, icon: Icons.local_shipping_outlined),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: () async {
                await hub.setDefaultCourier(_courier.text);
                if (mounted) toast(context, 'Saved');
              },
              icon: const Icon(Icons.save_rounded),
              label: const Text('Save'),
            ),
          ),
        ]),
      ),
      const SectionLabel('YOUR DATA', icon: Icons.folder_rounded),
      OneCard(
        child: Row(children: [
          const IconBubble(Icons.folder_open_rounded),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Stored on this PC. Back this folder up.', style: TextStyle(fontWeight: FontWeight.w700)),
              SelectableText(hub.dataPath, style: TextStyle(fontSize: 12.5, color: OneUi.muted(context))),
            ]),
          ),
        ]),
      ),
      const SectionLabel('FIRMS (DETECTED FROM THE INVOICE GSTIN)', icon: Icons.apartment_rounded),
      _firms(context),
      const SizedBox(height: 40),
    ];
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 900) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [...left, ...right]);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: left)),
        const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: right)),
      ]);
    });
  }

  Widget _firms(BuildContext context) => OneCard(
        child: Column(children: [
          for (final f in kFirmRows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                CircleAvatar(radius: 7, backgroundColor: firmColor(f.$1)),
                const SizedBox(width: 12),
                Expanded(child: Text(f.$2, style: const TextStyle(fontWeight: FontWeight.w600))),
                Text(f.$3, style: TextStyle(fontFamily: 'Consolas', fontSize: 12.5, color: OneUi.muted(context))),
              ]),
            ),
        ]),
      );

  // ------------------------------------------------------------------ phone
  Widget _phone(BuildContext context, RemoteApi api) {
    final ok = api.connected;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionLabel('CONNECTION', icon: Icons.wifi_rounded),
      OneCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconBubble(ok ? Icons.check_rounded : Icons.wifi_off_rounded, color: ok ? OneUi.green : OneUi.red, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ok ? 'Connected to PC' : (api.error ?? 'Not connected'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
                Text(api.url.isEmpty ? 'Not paired yet' : api.url, style: TextStyle(color: OneUi.muted(context))),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Wrap(spacing: 10, runSpacing: 10, children: [
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PairPage(api: api))),
              icon: const Icon(Icons.qr_code_2_rounded),
              label: const Text('Pair by scanning PC QR'),
            ),
            FilledButton.tonalIcon(
              onPressed: () async {
                toast(context, 'Searching the Wi-Fi...');
                final found = await api.discover();
                if (!mounted) return;
                if (found.isEmpty) {
                  toast(context, 'No PC found. Is Courier Desk open?');
                  return;
                }
                final mine = found.where((h) => h.id == api.hubId).toList();
                if (mine.isNotEmpty) {
                  api.url = mine.first.url;
                  await api.refresh();
                  if (mounted) toast(context, 'Reconnected to ${mine.first.name}');
                } else {
                  toast(context, 'Found ${found.first.name}. Pair with its QR code to connect.');
                }
              },
              icon: const Icon(Icons.search_rounded),
              label: const Text('Find PC on Wi-Fi'),
            ),
            if (api.configured)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: OneUi.red),
                onPressed: () async {
                  if (await confirm(context, 'Disconnect this phone?', 'You will need to scan the PC QR code again.', yes: 'Disconnect', icon: Icons.link_off_rounded)) {
                    await api.forget();
                  }
                },
                icon: const Icon(Icons.link_off_rounded),
                label: const Text('Disconnect'),
              ),
          ]),
        ]),
      ),
      const SectionLabel('FIRMS', icon: Icons.apartment_rounded),
      _firms(context),
      const SizedBox(height: 40),
    ]);
  }
}

const List<(int, String, String)> kFirmRows = [
  (1, 'ICS International Certification', '24AAKFI5907Q1ZT'),
  (2, 'New Infinity Consultancy Services', '24FIJPS4819F1ZZ'),
  (3, 'Old Infinity Consultancy Services', '24AMZPS4014P1Z8'),
  (4, 'ICS International Certification LLP', '24AALFI8045G1ZA'),
];
