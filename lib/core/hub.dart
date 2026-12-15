import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'api.dart';
import 'invoice_parser.dart';
import 'models.dart';

String nowStamp() {
  final d = DateTime.now();
  String t(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${t(d.month)}-${t(d.day)} ${t(d.hour)}:${t(d.minute)}:${t(d.second)}';
}

/// Courier QR codes are normally the plain number, but some hold a tracking link.
String extractTracking(String raw) {
  raw = raw.trim();
  if (RegExp(r'^https?://', caseSensitive: false).hasMatch(raw)) {
    final u = Uri.tryParse(raw);
    if (u != null) {
      final q = {for (final e in u.queryParameters.entries) e.key.toLowerCase(): e.value};
      for (final k in const [
        'awb', 'awbno', 'awb_no', 'tracking', 'trackingno', 'tracking_no', 'trackno', 'docket', 'docketno',
        'cn', 'cnno', 'consignment', 'consignmentno', 'waybill', 'id', 'no'
      ]) {
        final v = q[k]?.trim() ?? '';
        if (v.isNotEmpty) return v;
      }
      final segs = u.pathSegments.where((e) => e.isNotEmpty).toList();
      if (segs.isNotEmpty) return segs.last;
    }
  }
  return raw.replaceAll(RegExp(r'\s+'), '');
}

/// The PC side. Owns all data, saves it to a JSON file in the app's data folder.
/// (A courier register for one office is thousands of rows at most, so a single file is plenty.)
class Hub extends DataSource {
  late final Directory _dir;
  late final Directory _pdfDir;
  late final File _file;

  int _nextId = 1;
  int version = 1;
  final List<Courier> _couriers = [];
  final List<Customer> _customers = [];
  final List<Carrier> _carriers = [];
  final List<ScanRec> _scans = [];

  // settings
  String hubId = '';
  String token = '';
  int port = 5000;
  String defaultCourier = 'Shree Mahavir Express';

  Hub._();

  static Future<Hub> open() async {
    final h = Hub._();
    final base = await getApplicationSupportDirectory();
    h._dir = Directory('${base.path}${Platform.pathSeparator}CourierDesk');
    h._pdfDir = Directory('${h._dir.path}${Platform.pathSeparator}invoices');
    await h._pdfDir.create(recursive: true);
    h._file = File('${h._dir.path}${Platform.pathSeparator}courierdesk.json');
    await h._load();
    return h;
  }

  String get dataPath => _dir.path;

  @override
  bool get isHub => true;
  @override
  String? get error => null;

  @override
  Snapshot get snap {
    final waiting = _couriers.where((c) => c.status == 'awaiting_scan').toList()
      ..sort((a, b) => b.activatedAt.compareTo(a.activatedAt));
    return Snapshot(
      version: version,
      couriers: _couriers.reversed.toList(),
      customers: _customers,
      carriers: _carriers,
      unassigned: _scans.where((s) => s.courierId == null).toList().reversed.toList(),
      waitingCourierId: waiting.isEmpty ? null : waiting.first.id,
      waitingCount: waiting.length,
      defaultCourier: defaultCourier,
      hubName: Platform.localHostname,
    );
  }

  // ------------------------------------------------------------------ storage
  Future<void> _load() async {
    var changed = false;
    if (await _file.exists()) {
      try {
        final j = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
        _nextId = (j['nextId'] as int?) ?? 1;
        hubId = (j['hubId'] ?? '') as String;
        token = (j['token'] ?? '') as String;
        port = (j['port'] as int?) ?? 5000;
        defaultCourier = (j['defaultCourier'] ?? defaultCourier) as String;
        for (final e in (j['couriers'] as List? ?? [])) {
          _couriers.add(Courier.fromJson(Map<String, dynamic>.from(e)));
        }
        for (final e in (j['customers'] as List? ?? [])) {
          _customers.add(Customer.fromJson(Map<String, dynamic>.from(e)));
        }
        for (final e in (j['carriers'] as List? ?? [])) {
          _carriers.add(Carrier.fromJson(Map<String, dynamic>.from(e)));
        }
        for (final e in (j['scans'] as List? ?? [])) {
          _scans.add(ScanRec.fromJson(Map<String, dynamic>.from(e)));
        }
      } catch (_) {
        // keep a copy of a damaged file instead of overwriting it
        try {
          await _file.copy('${_file.path}.damaged-${DateTime.now().millisecondsSinceEpoch}');
        } catch (_) {}
      }
    }
    final r = Random.secure();
    String hex(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
    if (hubId.isEmpty) {
      hubId = hex(12);
      changed = true;
    }
    if (token.isEmpty) {
      token = hex(8);
      changed = true;
    }
    if (_carriers.isEmpty) {
      _carriers.add(Carrier(id: _id(), name: defaultCourier)); // starter entry, fill in its contact details
      changed = true;
    }
    if (changed) await _write();
  }

  bool _writing = false;
  bool _again = false;
  Future<void> _write() async {
    if (_writing) {
      _again = true;
      return;
    }
    _writing = true;
    try {
      do {
        _again = false;
        final data = jsonEncode({
          'nextId': _nextId,
          'hubId': hubId,
          'token': token,
          'port': port,
          'defaultCourier': defaultCourier,
          'couriers': _couriers.map((e) => e.toJson()).toList(),
          'customers': _customers.map((e) => e.toJson()).toList(),
          'carriers': _carriers.map((e) => e.toJson()).toList(),
          'scans': _scans.map((e) => e.toJson()).toList(),
        });
        final tmp = File('${_file.path}.tmp');
        await tmp.writeAsString(data, flush: true);
        await tmp.rename(_file.path); // atomic replace: a power cut can't corrupt the register
      } while (_again);
    } finally {
      _writing = false;
    }
  }

  void _changed() {
    version++;
    _write();
    notifyListeners();
  }

  int _id() => _nextId++;

  Future<void> regenerateToken() async {
    final r = Random.secure();
    token = List.generate(8, (_) => r.nextInt(16).toRadixString(16)).join();
    _changed();
  }

  // ------------------------------------------------------------------ helpers
  Customer? _findCustomer(String gstin, String name) {
    final g = gstin.trim().toUpperCase();
    final n = name.trim().toLowerCase();
    if (g.isNotEmpty) {
      for (final c in _customers) {
        if (c.gstin == g) return c;
      }
    }
    if (n.isNotEmpty) {
      for (final c in _customers) {
        if (c.name.toLowerCase() == n && (c.gstin.isEmpty || g.isEmpty)) return c;
      }
    }
    return null;
  }

  Customer? _upsertCustomer(String name, String gstin, String billing) {
    name = name.trim();
    gstin = gstin.trim().toUpperCase();
    if (name.isEmpty && gstin.isEmpty) return null;
    final c = _findCustomer(gstin, name);
    if (c != null) {
      if (name.isNotEmpty) c.name = name;
      if (gstin.isNotEmpty) c.gstin = gstin;
      if (billing.isNotEmpty) c.billingAddress = billing;
      return c;
    }
    final n = Customer(id: _id(), name: name, gstin: gstin, billingAddress: billing);
    _customers.add(n);
    return n;
  }

  Courier? _courier(int id) {
    for (final c in _couriers) {
      if (c.id == id) return c;
    }
    return null;
  }

  Company? _companyFor(String gstin) {
    final g = gstin.trim().toUpperCase();
    for (final c in kCompanies) {
      if (c.gstin == g) return c;
    }
    return null;
  }

  String _norm(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();

  // ------------------------------------------------------------------ DataSource
  @override
  Future<void> refresh() async => notifyListeners();

  @override
  Future<int> createCourier() async {
    final c = Courier(id: _id(), courierName: defaultCourier, createdAt: nowStamp(), updatedAt: nowStamp());
    _couriers.add(c);
    _changed();
    return c.id;
  }

  @override
  Future<List<String>> addInvoices(int courierId, List<UploadFile> files) async {
    final msgs = <String>[];
    final c = _courier(courierId);
    if (c == null) return ['Courier not found'];
    for (final f in files) {
      if (!f.name.toLowerCase().endsWith('.pdf')) {
        msgs.add('${f.name}: only PDF invoices are supported');
        continue;
      }
      final bytes = Uint8List.fromList(f.bytes);
      final stored = '${_id()}.pdf';
      await File('${_pdfDir.path}${Platform.pathSeparator}$stored').writeAsBytes(bytes, flush: true);
      final d = await parseInvoice(bytes);
      if (!d.ok) msgs.add('${f.name}: could not read this invoice - fill the details by hand');

      if (d.invoiceNo.isNotEmpty) {
        for (final o in _couriers) {
          if (o.id != courierId && o.invoices.any((i) => i.invoiceNo == d.invoiceNo && i.sellerGstin == d.sellerGstin)) {
            msgs.add('Invoice ${d.invoiceNo} was already sent in courier #${o.id}');
          }
        }
      }
      c.invoices.add(Invoice(
        id: _id(),
        courierId: courierId,
        invoiceNo: d.invoiceNo,
        invoiceDate: d.invoiceDate,
        soNo: d.soNo,
        poNo: d.poNo,
        sellerGstin: d.sellerGstin,
        buyerGstin: d.buyerGstin,
        description: d.description,
        subTotal: d.subTotal,
        total: d.total,
        pdfFile: stored,
        originalName: f.name,
        rawText: d.rawText,
      ));

      final co = _companyFor(d.sellerGstin);
      if (co != null && c.companyId == null) {
        c.companyId = co.id;
      } else if (d.sellerGstin.isNotEmpty && co == null) {
        msgs.add('${f.name}: seller GSTIN ${d.sellerGstin} is not one of your 4 firms');
      } else if (co != null && c.companyId != null && c.companyId != co.id) {
        msgs.add('${f.name}: this invoice is from ${co.name}, but the courier is set to a different firm');
      }
      if (d.buyerName.isNotEmpty && c.customerName.isEmpty) {
        c.customerName = d.buyerName;
        c.customerGstin = d.buyerGstin;
        c.billingAddress = d.buyerAddress;
      } else if (d.buyerGstin.isNotEmpty && c.customerGstin.isNotEmpty && d.buyerGstin != c.customerGstin) {
        msgs.add('${f.name}: billed to a different customer (${d.buyerName}) than this courier');
      }
    }
    // pre-fill the delivery address from the customer's last used one
    if (c.customerName.isNotEmpty && c.shipAddress.isEmpty) {
      final cust = _findCustomer(c.customerGstin, c.customerName);
      if (cust != null && cust.lastAddressId != null) {
        for (final a in cust.addresses) {
          if (a.id == cust.lastAddressId) {
            c.shipName = a.name;
            c.shipContact = a.contact;
            c.shipPhone = a.phone;
            c.shipAddress = a.address;
            c.shipAddressId = a.id;
            msgs.add("Used the saved delivery address '${a.label}' for ${cust.name}");
          }
        }
      }
    }
    c.updatedAt = nowStamp();
    _changed();
    return msgs;
  }

  @override
  Future<List<String>> saveCourier(CourierEdit e) async {
    final c = _courier(e.courierId);
    if (c == null) return ['Courier not found'];
    final msgs = <String>[];
    final custName = e.customerName.trim();
    final custGstin = e.customerGstin.trim().toUpperCase();
    final billing = e.billingAddress.trim();
    final same = e.addrChoice == 'same';
    final shipName = same ? custName : (e.shipName.trim().isEmpty ? custName : e.shipName.trim());
    final shipContact = e.shipContact.trim();
    final shipPhone = e.shipPhone.trim();
    final shipAddr = same ? billing : e.shipAddress.trim();

    for (final iid in e.removeInvoiceIds) {
      final idx = c.invoices.indexWhere((i) => i.id == iid);
      if (idx >= 0) {
        final pdf = File('${_pdfDir.path}${Platform.pathSeparator}${c.invoices[idx].pdfFile}');
        try {
          if (await pdf.exists()) await pdf.delete();
        } catch (_) {}
        c.invoices.removeAt(idx);
      }
    }

    c.companyId = e.companyId;
    c.customerName = custName;
    c.customerGstin = custGstin;
    c.billingAddress = billing;
    c.shipName = shipName;
    c.shipContact = shipContact;
    c.shipPhone = shipPhone;
    c.shipAddress = shipAddr;
    c.courierName = e.courierName.trim();
    c.carrierId = e.carrierId;
    if (e.carrierId != null) {
      for (final k in _carriers) {
        if (k.id == e.carrierId) c.courierName = k.name;
      }
    }
    c.notes = e.notes.trim();
    c.updatedAt = nowStamp();

    final cust = _upsertCustomer(custName, custGstin, billing);
    c.customerId = cust?.id;

    // remember the delivery address for next time
    int? addrId;
    if (cust != null && shipAddr.isNotEmpty && !same) {
      SavedAddress? existing;
      for (final a in cust.addresses) {
        if (_norm(a.address) == _norm(shipAddr)) existing = a;
      }
      if (existing != null) {
        addrId = existing.id;
        existing.name = shipName;
        existing.contact = shipContact;
        existing.phone = shipPhone;
      } else if (e.saveAddress) {
        var label = e.addrLabel.trim();
        if (label.isEmpty) {
          final parts = shipAddr.split('\n').where((s) => s.trim().isNotEmpty).toList();
          label = parts.isEmpty ? 'Address' : parts.last.trim();
        }
        if (label.length > 60) label = label.substring(0, 60);
        final a = SavedAddress(
            id: _id(), customerId: cust.id, label: label, name: shipName, contact: shipContact, phone: shipPhone, address: shipAddr);
        cust.addresses.insert(0, a);
        addrId = a.id;
        msgs.add('Saved this delivery address for ${cust.name}');
      }
    }
    if (cust != null) cust.lastAddressId = addrId;
    c.shipAddressId = addrId;

    if (e.waitForScan) {
      c.status = 'awaiting_scan';
      c.activatedAt = nowStamp();
      msgs.add('Ready - now scan the parcel with the phone');
    }
    _changed();
    return msgs;
  }

  @override
  Future<Uint8List> invoicePdf(int invoiceId) async {
    for (final c in _couriers) {
      for (final i in c.invoices) {
        if (i.id == invoiceId) {
          return File('${_pdfDir.path}${Platform.pathSeparator}${i.pdfFile}').readAsBytes();
        }
      }
    }
    throw Exception('Invoice not found');
  }

  @override
  Future<String?> setTracking(int courierId, String tracking) async {
    final c = _courier(courierId);
    if (c == null) return 'Courier not found';
    final t = extractTracking(tracking);
    if (t.isEmpty) {
      c.trackingNo = '';
      c.status = 'draft';
      c.scannedAt = '';
    } else {
      for (final o in _couriers) {
        if (o.id != courierId && o.trackingNo == t) return 'Tracking number $t is already used in courier #${o.id}';
      }
      c.trackingNo = t;
      c.status = 'dispatched';
      c.scannedAt = nowStamp();
    }
    c.updatedAt = nowStamp();
    _changed();
    return null;
  }

  @override
  Future<void> markWaiting(int courierId) async {
    final c = _courier(courierId);
    if (c == null) return;
    c.status = 'awaiting_scan';
    c.activatedAt = nowStamp();
    c.updatedAt = nowStamp();
    _changed();
  }

  @override
  Future<void> deleteCourier(int courierId) async {
    final c = _courier(courierId);
    if (c == null) return;
    for (final i in c.invoices) {
      try {
        final f = File('${_pdfDir.path}${Platform.pathSeparator}${i.pdfFile}');
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    _couriers.remove(c);
    for (final s in _scans) {
      if (s.courierId == courierId) s.courierId = null;
    }
    _changed();
  }

  @override
  Future<ScanResult> scan(String code, String device) async {
    final raw = code.trim();
    if (raw.isEmpty) return const ScanResult(ok: false, message: 'Empty scan');
    final t = extractTracking(raw);
    for (final c in _couriers) {
      if (c.trackingNo == t) {
        return ScanResult(
            ok: false,
            duplicate: true,
            tracking: t,
            message: '$t is already saved for ${c.customerName.isEmpty ? 'courier #${c.id}' : c.customerName}');
      }
    }
    if (_scans.any((s) => s.trackingNo == t && s.courierId == null)) {
      return ScanResult(ok: false, duplicate: true, tracking: t, message: '$t is already waiting in the inbox');
    }
    Courier? target;
    for (final c in _couriers) {
      if (c.status == 'awaiting_scan' && (target == null || c.activatedAt.compareTo(target.activatedAt) > 0)) target = c;
    }
    _scans.add(ScanRec(id: _id(), raw: raw, trackingNo: t, device: device, scannedAt: nowStamp(), courierId: target?.id));
    String msg;
    if (target != null) {
      target.trackingNo = t;
      target.status = 'dispatched';
      target.scannedAt = nowStamp();
      target.updatedAt = nowStamp();
      msg = 'Saved $t -> ${target.customerName.isEmpty ? 'courier #${target.id}' : target.customerName}';
    } else {
      msg = 'Saved $t. No courier was waiting - attach it on the PC.';
    }
    _changed();
    return ScanResult(ok: true, assigned: target != null, tracking: t, message: msg);
  }

  @override
  Future<String?> assignScan(int scanId, int courierId) async {
    ScanRec? sc;
    for (final s in _scans) {
      if (s.id == scanId) sc = s;
    }
    final c = _courier(courierId);
    if (sc == null || c == null) return 'Not found';
    for (final o in _couriers) {
      if (o.trackingNo == sc.trackingNo) return 'Tracking number ${sc.trackingNo} is already used in courier #${o.id}';
    }
    c.trackingNo = sc.trackingNo;
    c.status = 'dispatched';
    c.scannedAt = nowStamp();
    c.updatedAt = nowStamp();
    sc.courierId = courierId;
    _changed();
    return null;
  }

  @override
  Future<void> deleteScan(int scanId) async {
    _scans.removeWhere((s) => s.id == scanId && s.courierId == null);
    _changed();
  }

  @override
  Future<void> deleteAddress(int addressId) async {
    for (final c in _customers) {
      c.addresses.removeWhere((a) => a.id == addressId);
      if (c.lastAddressId == addressId) c.lastAddressId = null;
    }
    _changed();
  }

  @override
  Future<void> saveContact(int customerId, ContactPerson c) async {
    Customer? cu;
    for (final x in _customers) {
      if (x.id == customerId) cu = x;
    }
    if (cu == null || c.name.trim().isEmpty) return;
    c.name = c.name.trim();
    final i = c.id == 0 ? -1 : cu.contacts.indexWhere((e) => e.id == c.id);
    if (i >= 0) {
      cu.contacts[i] = c;
    } else {
      c.id = _id();
      cu.contacts.add(c);
    }
    _changed();
  }

  @override
  Future<void> deleteContact(int customerId, int contactId) async {
    for (final x in _customers) {
      if (x.id == customerId) x.contacts.removeWhere((e) => e.id == contactId);
    }
    _changed();
  }

  @override
  Future<int> saveCarrier(Carrier c) async {
    c.name = c.name.trim();
    if (c.name.isEmpty) return c.id;
    final i = c.id == 0 ? -1 : _carriers.indexWhere((e) => e.id == c.id);
    if (i >= 0) {
      _carriers[i] = c;
      // keep the name shown on couriers already linked to it
      for (final co in _couriers) {
        if (co.carrierId == c.id) co.courierName = c.name;
      }
    } else {
      c.id = _id();
      _carriers.add(c);
    }
    _changed();
    return c.id;
  }

  @override
  Future<void> deleteCarrier(int carrierId) async {
    _carriers.removeWhere((e) => e.id == carrierId);
    for (final co in _couriers) {
      if (co.carrierId == carrierId) co.carrierId = null; // keeps the courier name text
    }
    _changed();
  }

  @override
  Future<void> setDefaultCourier(String name) async {
    defaultCourier = name.trim();
    _changed();
  }

  @override
  Future<String> exportCsv() async {
    String q(String s) => '"${s.replaceAll('"', '""').replaceAll('\n', ', ')}"';
    final firm = {for (final c in kCompanies) c.id: c.name};
    final sb = StringBuffer('﻿');
    sb.writeln('No,Created,Firm,Customer,GSTIN,Billing address,Deliver to,Contact,Phone,Delivery address,Courier,Tracking no,Scanned,Status,Invoices,Invoice total');
    for (final c in _couriers.reversed) {
      final total = c.invoices.fold<double>(0, (a, b) => a + (b.total ?? 0));
      sb.writeln([
        c.id.toString(),
        c.createdAt,
        firm[c.companyId] ?? '',
        c.customerName,
        c.customerGstin,
        c.billingAddress,
        c.shipName,
        c.shipContact,
        c.shipPhone,
        c.shipAddress,
        c.courierName,
        c.trackingNo,
        c.scannedAt,
        c.status,
        c.invoiceNumbers,
        total == 0 ? '' : total.toStringAsFixed(2),
      ].map(q).join(','));
    }
    return sb.toString();
  }
}
