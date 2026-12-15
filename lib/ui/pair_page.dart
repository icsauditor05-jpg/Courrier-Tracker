import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/remote.dart';
import 'theme.dart';
import 'widgets.dart';

/// Phone only: connect to the PC by scanning the pairing QR shown on the PC (Settings).
class PairPage extends StatefulWidget {
  final RemoteApi api;
  final bool first; // shown as the first screen when the phone is not paired yet
  const PairPage({super.key, required this.api, this.first = false});
  @override
  State<PairPage> createState() => _PairPageState();
}

class _PairPageState extends State<PairPage> {
  final MobileScannerController _cam = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _busy = false;
  String? _msg;

  @override
  void dispose() {
    _cam.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture cap) async {
    if (_busy) return;
    String? v;
    for (final b in cap.barcodes) {
      if (b.rawValue != null) {
        v = b.rawValue;
        break;
      }
    }
    if (v == null) return;
    setState(() {
      _busy = true;
      _msg = 'Connecting...';
    });
    final err = await widget.api.pairFromQr(v);
    if (!mounted) return;
    if (err == null) {
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _msg = err;
      });
    }
  }

  Future<void> _manual() async {
    final addr = TextEditingController(text: widget.api.url);
    final tok = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Enter manually'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: addr, decoration: const InputDecoration(labelText: 'PC address, e.g. 192.168.1.10', prefixIcon: Icon(Icons.computer_rounded))),
          const SizedBox(height: 12),
          TextField(controller: tok, decoration: const InputDecoration(labelText: 'Token (shown on the PC)', prefixIcon: Icon(Icons.key_rounded))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Connect')),
        ],
      ),
    );
    if (go == true) {
      setState(() => _msg = 'Connecting...');
      final err = await widget.api.pairManual(addr.text, tok.text);
      if (!mounted) return;
      if (err == null) {
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      } else {
        setState(() => _msg = err);
      }
    }
    addr.dispose();
    tok.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.first ? null : AppBar(title: const Text('Pair with PC')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (widget.first) ...[
            const SizedBox(height: 24),
            const Center(child: IconBubble(Icons.link_rounded, size: 72)),
            const SizedBox(height: 16),
            const Text('Connect to your PC', textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('On the PC open Courier Desk → Settings and scan the QR code shown there. Phone and PC must be on the same Wi-Fi.',
                textAlign: TextAlign.center, style: TextStyle(color: OneUi.muted(context))),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: SizedBox(
              height: (MediaQuery.of(context).size.width - 32).clamp(200.0, 380.0),
              child: MobileScanner(controller: _cam, onDetect: _onDetect),
            ),
          ),
          const SizedBox(height: 14),
          if (_msg != null)
            OneCard(
              color: (_busy ? OneUi.blue : OneUi.red).withValues(alpha: .14),
              child: Row(children: [
                Icon(_busy ? Icons.sync_rounded : Icons.error_outline_rounded, color: _busy ? OneUi.blue : OneUi.red),
                const SizedBox(width: 12),
                Expanded(child: Text(_msg!)),
              ]),
            ),
          OutlinedButton.icon(onPressed: _manual, icon: const Icon(Icons.keyboard_rounded), label: const Text('Enter address and token manually')),
        ]),
      ),
    );
  }
}
