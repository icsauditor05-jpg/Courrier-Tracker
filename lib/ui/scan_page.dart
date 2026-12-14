import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/api.dart';
import '../core/models.dart';
import 'theme.dart';
import 'widgets.dart';

/// Phone camera: reads the courier barcode / QR and sends the tracking number to the PC.
class ScanPage extends StatefulWidget {
  final DataSource ds;
  const ScanPage({super.key, required this.ds});
  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final MobileScannerController _cam = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  String _last = '';
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _sending = false;
  bool _torch = false;
  ScanResult? _result;

  @override
  void dispose() {
    _cam.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture cap) async {
    String? code;
    for (final b in cap.barcodes) {
      final v = b.rawValue;
      if (v != null && v.trim().isNotEmpty) {
        code = v.trim();
        break;
      }
    }
    if (code == null || _sending) return;
    final now = DateTime.now();
    if (code == _last && now.difference(_lastAt).inSeconds < 4) return;
    _last = code;
    _lastAt = now;
    setState(() => _sending = true);
    ScanResult r;
    try {
      r = await widget.ds.scan(code, 'Android');
    } catch (_) {
      r = const ScanResult(ok: false, message: 'Cannot reach the PC. Same Wi-Fi? Is Courier Desk open?');
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    SystemSound.play(r.ok ? SystemSoundType.click : SystemSoundType.alert);
    setState(() {
      _sending = false;
      _result = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ds = widget.ds;
    return ListenableBuilder(
      listenable: ds,
      builder: (context, _) {
        final w = ds.snap.waiting;
        return CustomScrollView(slivers: [
          const SliverAppBar.large(title: Text('Scan')),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                OneCard(
                  color: (ds.error != null ? OneUi.red : (w != null ? OneUi.orange : OneUi.green)).withValues(alpha: .14),
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    Icon(ds.error != null ? Icons.wifi_off_rounded : (w != null ? Icons.hourglass_top_rounded : Icons.check_circle_rounded),
                        color: ds.error != null ? OneUi.red : (w != null ? OneUi.orange : OneUi.green)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        ds.error ??
                            (w != null
                                ? 'Next scan goes to: ${w.customerName.isEmpty ? 'Courier #${w.id}' : w.customerName} (${firmShort(w.companyId)})'
                                : 'No courier is waiting on the PC. Scans go to the inbox.'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ]),
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: Stack(fit: StackFit.expand, children: [
                      MobileScanner(controller: _cam, onDetect: _onDetect),
                      // viewfinder corners
                      Center(
                        child: Container(
                          width: 250,
                          height: 170,
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white.withValues(alpha: .9), width: 3),
                            borderRadius: BorderRadius.circular(28),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 14,
                        right: 14,
                        child: IconButton.filled(
                          style: IconButton.styleFrom(backgroundColor: Colors.black54),
                          tooltip: 'Torch',
                          icon: Icon(_torch ? Icons.flash_on_rounded : Icons.flash_off_rounded, color: Colors.white),
                          onPressed: () async {
                            await _cam.toggleTorch();
                            setState(() => _torch = !_torch);
                          },
                        ),
                      ),
                      if (_sending) const Center(child: CircularProgressIndicator()),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                if (_result != null)
                  OneCard(
                    color: (_result!.ok ? OneUi.green : OneUi.red).withValues(alpha: .15),
                    child: Row(children: [
                      Icon(_result!.ok ? Icons.check_circle_rounded : Icons.error_rounded, color: _result!.ok ? OneUi.green : OneUi.red, size: 30),
                      const SizedBox(width: 12),
                      Expanded(child: Text(_result!.message, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600))),
                    ]),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text('Point the camera at the courier barcode or QR code.', textAlign: TextAlign.center, style: TextStyle(color: OneUi.muted(context))),
                  ),
                const SizedBox(height: 30),
              ]),
            ),
          ),
        ]);
      },
    );
  }
}
