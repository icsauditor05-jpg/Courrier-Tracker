import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';
import 'server.dart';

class FoundHub {
  final String ip;
  final int port;
  final String id;
  final String name;
  const FoundHub(this.ip, this.port, this.id, this.name);
  String get url => 'http://$ip:$port';
}

/// The Android side. Has no data of its own: every call goes to the PC app, so both screens always agree.
class RemoteApi extends DataSource {
  String url = '';
  String token = '';
  String hubId = '';

  Snapshot _snap = const Snapshot();
  String? _error;
  bool _busy = false;
  Timer? _timer;
  int _failures = 0;
  bool _disposed = false;

  RemoteApi._();

  static Future<RemoteApi> open() async {
    final r = RemoteApi._();
    final p = await SharedPreferences.getInstance();
    r.url = p.getString('url') ?? '';
    r.token = p.getString('token') ?? '';
    r.hubId = p.getString('hubId') ?? '';
    if (r.configured) r.start();
    return r;
  }

  bool get configured => url.isNotEmpty && token.isNotEmpty;
  bool get connected => configured && _error == null && _snap.version > 0;

  @override
  bool get isHub => false;
  @override
  Snapshot get snap => _snap;
  @override
  String? get error => _error;

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ------------------------------------------------------------------ pairing
  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('url', url);
    await p.setString('token', token);
    await p.setString('hubId', hubId);
  }

  /// Pair using the QR code shown on the PC. Returns null on success, otherwise a message.
  Future<String?> pairFromQr(String payload) async {
    Map<String, dynamic> j;
    try {
      j = jsonDecode(payload) as Map<String, dynamic>;
    } catch (_) {
      return 'That is not the Courier Desk pairing QR';
    }
    if (j['a'] != 'courierdesk') return 'That is not the Courier Desk pairing QR';
    final port = (j['p'] as int?) ?? 5000;
    final ips = (j['ips'] as List? ?? []).map((e) => e.toString()).toList();
    for (final ip in ips) {
      final id = await _ping('http://$ip:$port');
      if (id != null) {
        return _finishPair('http://$ip:$port', (j['t'] ?? '').toString(), id);
      }
    }
    // PC address not reachable directly: try the Wi-Fi search for that PC
    final found = await discover();
    for (final h in found) {
      if (h.id == j['i']) return _finishPair(h.url, (j['t'] ?? '').toString(), h.id);
    }
    return 'Could not reach the PC. Is it on the same Wi-Fi and is Courier Desk open?';
  }

  Future<String?> pairManual(String address, String tok) async {
    var u = address.trim();
    if (u.isEmpty || tok.trim().isEmpty) return 'Enter the address and the token';
    if (!u.startsWith('http')) u = 'http://$u';
    if (!RegExp(r':\d+$').hasMatch(u)) u = '$u:5000';
    final id = await _ping(u);
    if (id == null) return 'Could not reach $u';
    return _finishPair(u, tok.trim(), id);
  }

  Future<String?> _finishPair(String u, String tok, String id) async {
    url = u;
    token = tok;
    hubId = id;
    await _save();
    _error = null;
    _failures = 0;
    _notify(); // lets the app leave the pairing screen straight away
    try {
      await refresh();
    } catch (_) {}
    if (_error != null) {
      return _error;
    }
    start();
    return null;
  }

  Future<void> forget() async {
    _timer?.cancel();
    url = '';
    token = '';
    hubId = '';
    _snap = const Snapshot();
    _error = null;
    await _save();
    _notify();
  }

  Future<String?> _ping(String base) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      final req = await c.getUrl(Uri.parse('$base/ping')).timeout(const Duration(seconds: 3));
      final res = await req.close().timeout(const Duration(seconds: 3));
      final body = await utf8.decoder.bind(res).join();
      final j = jsonDecode(body) as Map<String, dynamic>;
      if (j['app'] == 'courierdesk') return (j['id'] ?? '').toString();
    } catch (_) {
    } finally {
      c.close(force: true);
    }
    return null;
  }

  /// Find PCs running Courier Desk on this Wi-Fi.
  Future<List<FoundHub>> discover({Duration wait = const Duration(milliseconds: 1500)}) async {
    final found = <FoundHub>[];
    RawDatagramSocket? s;
    try {
      s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      s.broadcastEnabled = true;
      final sub = s.listen((ev) {
        if (ev != RawSocketEvent.read) return;
        final d = s!.receive();
        if (d == null) return;
        final parts = utf8.decode(d.data, allowMalformed: true).trim().split('|');
        if (parts.length >= 3 && parts[0] == 'COURIERDESK') {
          final h = FoundHub(d.address.address, int.tryParse(parts[2]) ?? 5000, parts[1], parts.length > 3 ? parts[3] : '');
          if (!found.any((e) => e.id == h.id && e.ip == h.ip)) found.add(h);
        }
      });
      for (var i = 0; i < 3; i++) {
        s.send(utf8.encode('COURIERDESK?'), InternetAddress('255.255.255.255'), kDiscoveryPort);
        await Future.delayed(wait ~/ 3);
      }
      await Future.delayed(const Duration(milliseconds: 300));
      await sub.cancel();
    } catch (_) {
    } finally {
      s?.close();
    }
    return found;
  }

  // ------------------------------------------------------------------ live sync
  void start() {
    _timer?.cancel();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _tick());
  }

  Future<void> _tick() async {
    if (_busy || !configured) return;
    _busy = true;
    try {
      final v = await _rpc('version', {}) as int;
      if (v != _snap.version || _error != null) {
        await refresh();
      }
      _failures = 0;
    } catch (e) {
      _failures++;
      _error = _friendly(e);
      _notify();
      // the PC may have a new IP after a router restart: look for it by its id
      if (_failures == 3 && hubId.isNotEmpty) {
        final found = await discover();
        for (final h in found) {
          if (h.id == hubId && h.url != url) {
            url = h.url;
            await _save();
            _failures = 0;
          }
        }
      }
    } finally {
      _busy = false;
    }
  }

  String _friendly(Object e) {
    final s = e.toString();
    if (s.contains('Wrong token')) return 'Wrong token - pair with the PC again';
    return 'PC not reachable. Same Wi-Fi? Is Courier Desk open on the PC?';
  }

  @override
  Future<void> refresh() async {
    final j = await _rpc('snapshot', {});
    _snap = Snapshot.fromJson(Map<String, dynamic>.from(j));
    _error = null;
    _notify();
  }

  Future<dynamic> _rpc(String m, Map<String, dynamic> a) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await c.postUrl(Uri.parse('$url/rpc')).timeout(const Duration(seconds: 5));
      req.headers.contentType = ContentType.json;
      req.headers.set('x-token', token);
      req.add(utf8.encode(jsonEncode({'m': m, 'a': a})));
      final res = await req.close().timeout(const Duration(seconds: 30));
      final body = await utf8.decoder.bind(res).join();
      final j = jsonDecode(body) as Map<String, dynamic>;
      if (res.statusCode != 200) throw Exception(j['error'] ?? 'Error ${res.statusCode}');
      return j['r'];
    } finally {
      c.close(force: true);
    }
  }

  /// Run a write call, then pull fresh data so the screen updates at once.
  Future<T> _write<T>(String m, Map<String, dynamic> a, T Function(dynamic) conv) async {
    final r = await _rpc(m, a);
    try {
      await refresh();
    } catch (_) {}
    return conv(r);
  }

  @override
  Future<int> createCourier() => _write('createCourier', {}, (r) => r as int);

  @override
  Future<List<String>> saveCourier(CourierEdit e) =>
      _write('saveCourier', {'e': e.toJson()}, (r) => (r as List).map((x) => x.toString()).toList());

  @override
  Future<List<String>> addInvoices(int courierId, List<UploadFile> files) => _write(
      'addInvoices',
      {
        'id': courierId,
        'files': files.map((f) => {'name': f.name, 'data': base64Encode(f.bytes)}).toList(),
      },
      (r) => (r as List).map((x) => x.toString()).toList());

  @override
  Future<Uint8List> invoicePdf(int invoiceId) async => base64Decode(await _rpc('invoicePdf', {'id': invoiceId}) as String);

  @override
  Future<String?> setTracking(int courierId, String tracking) =>
      _write('setTracking', {'id': courierId, 't': tracking}, (r) => r as String?);

  @override
  Future<void> markWaiting(int courierId) => _write('markWaiting', {'id': courierId}, (_) {});

  @override
  Future<void> deleteCourier(int courierId) => _write('deleteCourier', {'id': courierId}, (_) {});

  @override
  Future<ScanResult> scan(String code, String device) =>
      _write('scan', {'code': code, 'device': device}, (r) => ScanResult.fromJson(Map<String, dynamic>.from(r)));

  @override
  Future<String?> assignScan(int scanId, int courierId) =>
      _write('assignScan', {'scan': scanId, 'courier': courierId}, (r) => r as String?);

  @override
  Future<void> deleteScan(int scanId) => _write('deleteScan', {'id': scanId}, (_) {});

  @override
  Future<void> deleteAddress(int addressId) => _write('deleteAddress', {'id': addressId}, (_) {});

  @override
  Future<void> saveContact(int customerId, ContactPerson c) => _write('saveContact', {'customer': customerId, 'c': c.toJson()}, (_) {});

  @override
  Future<void> deleteContact(int customerId, int contactId) => _write('deleteContact', {'customer': customerId, 'id': contactId}, (_) {});

  @override
  Future<int> saveCarrier(Carrier c) => _write('saveCarrier', {'c': c.toJson()}, (r) => r as int);

  @override
  Future<void> deleteCarrier(int carrierId) => _write('deleteCarrier', {'id': carrierId}, (_) {});

  @override
  Future<String> exportCsv() async => (await _rpc('exportCsv', {})) as String;

  @override
  Future<void> setDefaultCourier(String name) => _write('setDefaultCourier', {'name': name}, (_) {});
}
