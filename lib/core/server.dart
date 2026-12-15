import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'hub.dart';
import 'models.dart';

const int kDiscoveryPort = 45821;

/// Lets the phone talk to the PC app over Wi-Fi.
///  - HTTP  /rpc   : every phone action (needs the pairing token)
///  - HTTP  /ping  : "is this my PC?" (no data returned)
///  - UDP broadcast: phone shouts "COURIERDESK?", PC answers with its address, so the phone finds the PC
///                   again by itself if the router gives the PC a new IP.
class HubServer {
  final Hub hub;
  HttpServer? _http;
  RawDatagramSocket? _udp;
  String? startError;

  HubServer(this.hub);

  bool get running => _http != null;

  Future<void> start() async {
    try {
      _http = await HttpServer.bind(InternetAddress.anyIPv4, hub.port, shared: false);
      _http!.listen(_handle, onError: (_) {});
    } catch (e) {
      startError = 'Could not open port ${hub.port}: $e';
    }
    try {
      _udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, kDiscoveryPort, reuseAddress: true);
      _udp!.listen((ev) {
        if (ev != RawSocketEvent.read) return;
        final d = _udp!.receive();
        if (d == null) return;
        final msg = utf8.decode(d.data, allowMalformed: true).trim();
        if (msg == 'COURIERDESK?') {
          _udp!.send(utf8.encode('COURIERDESK|${hub.hubId}|${hub.port}|${Platform.localHostname}'), d.address, d.port);
        }
      });
    } catch (_) {
      // discovery is optional - pairing by QR still works
    }
  }

  Future<void> stop() async {
    await _http?.close(force: true);
    _udp?.close();
    _http = null;
    _udp = null;
  }

  /// Addresses the phone can use to reach this PC.
  static Future<List<String>> lanAddresses() async {
    final out = <String>[];
    try {
      for (final ni in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
        for (final a in ni.addresses) {
          if (!a.isLoopback && !a.address.startsWith('169.254.')) out.add(a.address);
        }
      }
    } catch (_) {}
    return out;
  }

  /// Text put inside the pairing QR shown on the PC.
  Future<String> pairingPayload() async {
    final ips = await lanAddresses();
    return jsonEncode({'a': 'courierdesk', 'i': hub.hubId, 't': hub.token, 'p': hub.port, 'ips': ips});
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    res.headers.contentType = ContentType.json;
    try {
      if (req.method == 'GET' && req.uri.path == '/ping') {
        res.write(jsonEncode({'app': 'courierdesk', 'id': hub.hubId, 'name': Platform.localHostname}));
      } else if (req.method == 'POST' && req.uri.path == '/rpc') {
        final tok = req.headers.value('x-token') ?? '';
        if (tok.isEmpty || tok != hub.token) {
          res.statusCode = 401;
          res.write(jsonEncode({'error': 'Wrong token - pair the phone again'}));
        } else {
          final body = jsonDecode(await utf8.decoder.bind(req).join()) as Map<String, dynamic>;
          final r = await _dispatch(body['m'] as String, Map<String, dynamic>.from(body['a'] ?? {}));
          res.write(jsonEncode({'r': r}));
        }
      } else {
        res.statusCode = 404;
        res.write(jsonEncode({'error': 'not found'}));
      }
    } catch (e) {
      res.statusCode = 500;
      res.write(jsonEncode({'error': e.toString()}));
    }
    await res.close();
  }

  Future<dynamic> _dispatch(String m, Map<String, dynamic> a) async {
    switch (m) {
      case 'version':
        return hub.version;
      case 'snapshot':
        return hub.snap.toJson();
      case 'createCourier':
        return hub.createCourier();
      case 'saveCourier':
        return hub.saveCourier(CourierEdit.fromJson(Map<String, dynamic>.from(a['e'])));
      case 'addInvoices':
        final files = (a['files'] as List)
            .map((f) => UploadFile(f['name'] as String, base64Decode(f['data'] as String)))
            .toList();
        return hub.addInvoices(a['id'] as int, files);
      case 'invoicePdf':
        return base64Encode(await hub.invoicePdf(a['id'] as int));
      case 'setTracking':
        return hub.setTracking(a['id'] as int, a['t'] as String);
      case 'markWaiting':
        await hub.markWaiting(a['id'] as int);
        return null;
      case 'deleteCourier':
        await hub.deleteCourier(a['id'] as int);
        return null;
      case 'scan':
        return (await hub.scan(a['code'] as String, (a['device'] ?? '') as String)).toJson();
      case 'assignScan':
        return hub.assignScan(a['scan'] as int, a['courier'] as int);
      case 'deleteScan':
        await hub.deleteScan(a['id'] as int);
        return null;
      case 'deleteAddress':
        await hub.deleteAddress(a['id'] as int);
        return null;
      case 'saveContact':
        await hub.saveContact(a['customer'] as int, ContactPerson.fromJson(Map<String, dynamic>.from(a['c'])));
        return null;
      case 'deleteContact':
        await hub.deleteContact(a['customer'] as int, a['id'] as int);
        return null;
      case 'saveCarrier':
        return hub.saveCarrier(Carrier.fromJson(Map<String, dynamic>.from(a['c'])));
      case 'deleteCarrier':
        await hub.deleteCarrier(a['id'] as int);
        return null;
      case 'exportCsv':
        return hub.exportCsv();
      case 'setDefaultCourier':
        await hub.setDefaultCourier(a['name'] as String);
        return null;
      default:
        throw Exception('Unknown call $m');
    }
  }
}
