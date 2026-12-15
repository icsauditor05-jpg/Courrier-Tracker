// Plain data classes shared by the PC app and the Android app.
// Everything is JSON-serialisable because the phone talks to the PC with the same objects.

String _s(dynamic v) => v == null ? '' : v.toString();
int? _i(dynamic v) => v == null ? null : (v is int ? v : int.tryParse(v.toString()));
double? _d(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse(v.toString()));
List<dynamic> _l(dynamic v) => v is List ? v : const [];

class Company {
  final int id;
  final String name;
  final String gstin;
  const Company(this.id, this.name, this.gstin);
  factory Company.fromJson(Map<String, dynamic> j) => Company(_i(j['id'])!, _s(j['name']), _s(j['gstin']));
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'gstin': gstin};
}

/// The four firms. The seller GSTIN printed on an invoice decides which one it is.
const kCompanies = <Company>[
  Company(1, 'ICS International Certification', '24AAKFI5907Q1ZT'),
  Company(2, 'New Infinity Consultancy Services', '24FIJPS4819F1ZZ'),
  Company(3, 'Old Infinity Consultancy Services', '24AMZPS4014P1Z8'),
  Company(4, 'ICS International Certification LLP', '24AALFI8045G1ZA'),
];

class Invoice {
  int id;
  int courierId;
  String invoiceNo, invoiceDate, soNo, poNo, sellerGstin, buyerGstin, description, pdfFile, originalName;
  String rawText; // text the app extracted, kept only for invoices it could not fully read
  double? subTotal, total;
  Invoice({
    required this.id,
    required this.courierId,
    this.rawText = '',
    this.invoiceNo = '',
    this.invoiceDate = '',
    this.soNo = '',
    this.poNo = '',
    this.sellerGstin = '',
    this.buyerGstin = '',
    this.description = '',
    this.pdfFile = '',
    this.originalName = '',
    this.subTotal,
    this.total,
  });
  factory Invoice.fromJson(Map<String, dynamic> j) => Invoice(
        id: _i(j['id'])!,
        courierId: _i(j['courierId']) ?? 0,
        invoiceNo: _s(j['invoiceNo']),
        invoiceDate: _s(j['invoiceDate']),
        soNo: _s(j['soNo']),
        poNo: _s(j['poNo']),
        sellerGstin: _s(j['sellerGstin']),
        buyerGstin: _s(j['buyerGstin']),
        description: _s(j['description']),
        pdfFile: _s(j['pdfFile']),
        originalName: _s(j['originalName']),
        rawText: _s(j['rawText']),
        subTotal: _d(j['subTotal']),
        total: _d(j['total']),
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'courierId': courierId,
        'invoiceNo': invoiceNo,
        'invoiceDate': invoiceDate,
        'soNo': soNo,
        'poNo': poNo,
        'sellerGstin': sellerGstin,
        'buyerGstin': buyerGstin,
        'description': description,
        'pdfFile': pdfFile,
        'originalName': originalName,
        'rawText': rawText,
        'subTotal': subTotal,
        'total': total,
      };
}

class Courier {
  int id;
  int? companyId;
  int? customerId;
  int? carrierId;
  String customerName, customerGstin, billingAddress;
  String shipName, shipContact, shipPhone, shipAddress;
  int? shipAddressId;
  String courierName, trackingNo, notes;
  String status; // draft | awaiting_scan | dispatched
  String createdAt, updatedAt, activatedAt, scannedAt;
  List<Invoice> invoices;

  Courier({
    required this.id,
    this.companyId,
    this.customerId,
    this.carrierId,
    this.customerName = '',
    this.customerGstin = '',
    this.billingAddress = '',
    this.shipName = '',
    this.shipContact = '',
    this.shipPhone = '',
    this.shipAddress = '',
    this.shipAddressId,
    this.courierName = '',
    this.trackingNo = '',
    this.notes = '',
    this.status = 'draft',
    this.createdAt = '',
    this.updatedAt = '',
    this.activatedAt = '',
    this.scannedAt = '',
    List<Invoice>? invoices,
  }) : invoices = invoices ?? [];

  /// Where the parcel actually goes (falls back to the billing address).
  String get deliveryAddress => shipAddress.isNotEmpty ? shipAddress : billingAddress;
  String get deliveryName => shipName.isNotEmpty ? shipName : customerName;
  String get invoiceNumbers => invoices.map((e) => e.invoiceNo).where((e) => e.isNotEmpty).join(', ');

  factory Courier.fromJson(Map<String, dynamic> j) => Courier(
        id: _i(j['id'])!,
        companyId: _i(j['companyId']),
        customerId: _i(j['customerId']),
        carrierId: _i(j['carrierId']),
        customerName: _s(j['customerName']),
        customerGstin: _s(j['customerGstin']),
        billingAddress: _s(j['billingAddress']),
        shipName: _s(j['shipName']),
        shipContact: _s(j['shipContact']),
        shipPhone: _s(j['shipPhone']),
        shipAddress: _s(j['shipAddress']),
        shipAddressId: _i(j['shipAddressId']),
        courierName: _s(j['courierName']),
        trackingNo: _s(j['trackingNo']),
        notes: _s(j['notes']),
        status: _s(j['status']).isEmpty ? 'draft' : _s(j['status']),
        createdAt: _s(j['createdAt']),
        updatedAt: _s(j['updatedAt']),
        activatedAt: _s(j['activatedAt']),
        scannedAt: _s(j['scannedAt']),
        invoices: _l(j['invoices']).map((e) => Invoice.fromJson(Map<String, dynamic>.from(e))).toList(),
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'companyId': companyId,
        'customerId': customerId,
        'carrierId': carrierId,
        'customerName': customerName,
        'customerGstin': customerGstin,
        'billingAddress': billingAddress,
        'shipName': shipName,
        'shipContact': shipContact,
        'shipPhone': shipPhone,
        'shipAddress': shipAddress,
        'shipAddressId': shipAddressId,
        'courierName': courierName,
        'trackingNo': trackingNo,
        'notes': notes,
        'status': status,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'activatedAt': activatedAt,
        'scannedAt': scannedAt,
        'invoices': invoices.map((e) => e.toJson()).toList(),
      };
}

class SavedAddress {
  int id;
  int customerId;
  String label, name, contact, phone, address;
  SavedAddress({
    required this.id,
    required this.customerId,
    this.label = '',
    this.name = '',
    this.contact = '',
    this.phone = '',
    required this.address,
  });
  factory SavedAddress.fromJson(Map<String, dynamic> j) => SavedAddress(
        id: _i(j['id'])!,
        customerId: _i(j['customerId']) ?? 0,
        label: _s(j['label']),
        name: _s(j['name']),
        contact: _s(j['contact']),
        phone: _s(j['phone']),
        address: _s(j['address']),
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'customerId': customerId,
        'label': label,
        'name': name,
        'contact': contact,
        'phone': phone,
        'address': address,
      };
}

/// A person to contact at a customer company.
class ContactPerson {
  int id; // 0 = not saved yet
  String name, role, phone, email;
  ContactPerson({this.id = 0, required this.name, this.role = '', this.phone = '', this.email = ''});
  factory ContactPerson.fromJson(Map<String, dynamic> j) => ContactPerson(
        id: _i(j['id']) ?? 0,
        name: _s(j['name']),
        role: _s(j['role']),
        phone: _s(j['phone']),
        email: _s(j['email']),
      );
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'role': role, 'phone': phone, 'email': email};
}

/// A courier company (Shree Mahavir Express, ...) and how to reach it.
class Carrier {
  int id; // 0 = not saved yet
  String name, contactName, phone, email, website, trackingUrl, notes;
  Carrier({
    this.id = 0,
    required this.name,
    this.contactName = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.trackingUrl = '',
    this.notes = '',
  });
  factory Carrier.fromJson(Map<String, dynamic> j) => Carrier(
        id: _i(j['id']) ?? 0,
        name: _s(j['name']),
        contactName: _s(j['contactName']),
        phone: _s(j['phone']),
        email: _s(j['email']),
        website: _s(j['website']),
        trackingUrl: _s(j['trackingUrl']),
        notes: _s(j['notes']),
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'contactName': contactName,
        'phone': phone,
        'email': email,
        'website': website,
        'trackingUrl': trackingUrl,
        'notes': notes,
      };
}

class Customer {
  int id;
  String name, gstin, billingAddress;
  int? lastAddressId;
  List<SavedAddress> addresses;
  List<ContactPerson> contacts;
  Customer({required this.id, required this.name, this.gstin = '', this.billingAddress = '', this.lastAddressId, List<SavedAddress>? addresses, List<ContactPerson>? contacts})
      : addresses = addresses ?? [],
        contacts = contacts ?? [];
  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
        id: _i(j['id'])!,
        name: _s(j['name']),
        gstin: _s(j['gstin']),
        billingAddress: _s(j['billingAddress']),
        lastAddressId: _i(j['lastAddressId']),
        addresses: _l(j['addresses']).map((e) => SavedAddress.fromJson(Map<String, dynamic>.from(e))).toList(),
        contacts: _l(j['contacts']).map((e) => ContactPerson.fromJson(Map<String, dynamic>.from(e))).toList(),
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'gstin': gstin,
        'billingAddress': billingAddress,
        'lastAddressId': lastAddressId,
        'addresses': addresses.map((e) => e.toJson()).toList(),
        'contacts': contacts.map((e) => e.toJson()).toList(),
      };
}

/// A scan that arrived while no courier was waiting for one.
class ScanRec {
  int id;
  String raw, trackingNo, device, scannedAt;
  int? courierId;
  ScanRec({required this.id, this.raw = '', required this.trackingNo, this.device = '', this.scannedAt = '', this.courierId});
  factory ScanRec.fromJson(Map<String, dynamic> j) => ScanRec(
        id: _i(j['id'])!,
        raw: _s(j['raw']),
        trackingNo: _s(j['trackingNo']),
        device: _s(j['device']),
        scannedAt: _s(j['scannedAt']),
        courierId: _i(j['courierId']),
      );
  Map<String, dynamic> toJson() =>
      {'id': id, 'raw': raw, 'trackingNo': trackingNo, 'device': device, 'scannedAt': scannedAt, 'courierId': courierId};
}

/// Everything the screens need, in one object. The phone downloads this whenever the PC says something changed.
class Snapshot {
  final int version;
  final List<Courier> couriers; // newest first
  final List<Customer> customers;
  final List<Carrier> carriers;
  final List<ScanRec> unassigned;
  final int? waitingCourierId;
  final int waitingCount;
  final String defaultCourier;
  final String hubName;
  const Snapshot({
    this.version = 0,
    this.couriers = const [],
    this.customers = const [],
    this.carriers = const [],
    this.unassigned = const [],
    this.waitingCourierId,
    this.waitingCount = 0,
    this.defaultCourier = '',
    this.hubName = '',
  });

  Courier? courier(int id) {
    for (final c in couriers) {
      if (c.id == id) return c;
    }
    return null;
  }

  Courier? get waiting => waitingCourierId == null ? null : courier(waitingCourierId!);

  factory Snapshot.fromJson(Map<String, dynamic> j) => Snapshot(
        version: _i(j['version']) ?? 0,
        couriers: _l(j['couriers']).map((e) => Courier.fromJson(Map<String, dynamic>.from(e))).toList(),
        customers: _l(j['customers']).map((e) => Customer.fromJson(Map<String, dynamic>.from(e))).toList(),
        carriers: _l(j['carriers']).map((e) => Carrier.fromJson(Map<String, dynamic>.from(e))).toList(),
        unassigned: _l(j['unassigned']).map((e) => ScanRec.fromJson(Map<String, dynamic>.from(e))).toList(),
        waitingCourierId: _i(j['waitingCourierId']),
        waitingCount: _i(j['waitingCount']) ?? 0,
        defaultCourier: _s(j['defaultCourier']),
        hubName: _s(j['hubName']),
      );
  Map<String, dynamic> toJson() => {
        'version': version,
        'couriers': couriers.map((e) => e.toJson()).toList(),
        'customers': customers.map((e) => e.toJson()).toList(),
        'carriers': carriers.map((e) => e.toJson()).toList(),
        'unassigned': unassigned.map((e) => e.toJson()).toList(),
        'waitingCourierId': waitingCourierId,
        'waitingCount': waitingCount,
        'defaultCourier': defaultCourier,
        'hubName': hubName,
      };
}

/// What the edit screen sends back when you press Save.
class CourierEdit {
  int courierId;
  int? companyId;
  int? carrierId;
  String courierName, notes;
  String customerName, customerGstin, billingAddress;
  String addrChoice; // 'same' | 'new' | '<saved address id>'
  String shipName, shipContact, shipPhone, shipAddress;
  bool saveAddress;
  String addrLabel;
  List<int> removeInvoiceIds;
  bool waitForScan;
  CourierEdit({
    required this.courierId,
    this.companyId,
    this.carrierId,
    this.courierName = '',
    this.notes = '',
    this.customerName = '',
    this.customerGstin = '',
    this.billingAddress = '',
    this.addrChoice = 'same',
    this.shipName = '',
    this.shipContact = '',
    this.shipPhone = '',
    this.shipAddress = '',
    this.saveAddress = true,
    this.addrLabel = '',
    this.removeInvoiceIds = const [],
    this.waitForScan = false,
  });
  factory CourierEdit.fromJson(Map<String, dynamic> j) => CourierEdit(
        courierId: _i(j['courierId'])!,
        companyId: _i(j['companyId']),
        carrierId: _i(j['carrierId']),
        courierName: _s(j['courierName']),
        notes: _s(j['notes']),
        customerName: _s(j['customerName']),
        customerGstin: _s(j['customerGstin']),
        billingAddress: _s(j['billingAddress']),
        addrChoice: _s(j['addrChoice']).isEmpty ? 'same' : _s(j['addrChoice']),
        shipName: _s(j['shipName']),
        shipContact: _s(j['shipContact']),
        shipPhone: _s(j['shipPhone']),
        shipAddress: _s(j['shipAddress']),
        saveAddress: j['saveAddress'] == true,
        addrLabel: _s(j['addrLabel']),
        removeInvoiceIds: _l(j['removeInvoiceIds']).map((e) => _i(e)!).toList(),
        waitForScan: j['waitForScan'] == true,
      );
  Map<String, dynamic> toJson() => {
        'courierId': courierId,
        'companyId': companyId,
        'carrierId': carrierId,
        'courierName': courierName,
        'notes': notes,
        'customerName': customerName,
        'customerGstin': customerGstin,
        'billingAddress': billingAddress,
        'addrChoice': addrChoice,
        'shipName': shipName,
        'shipContact': shipContact,
        'shipPhone': shipPhone,
        'shipAddress': shipAddress,
        'saveAddress': saveAddress,
        'addrLabel': addrLabel,
        'removeInvoiceIds': removeInvoiceIds,
        'waitForScan': waitForScan,
      };
}

class UploadFile {
  final String name;
  final List<int> bytes;
  const UploadFile(this.name, this.bytes);
}

class ScanResult {
  final bool ok;
  final bool duplicate;
  final bool assigned;
  final String tracking;
  final String message;
  const ScanResult({required this.ok, this.duplicate = false, this.assigned = false, this.tracking = '', required this.message});
  factory ScanResult.fromJson(Map<String, dynamic> j) => ScanResult(
        ok: j['ok'] == true,
        duplicate: j['duplicate'] == true,
        assigned: j['assigned'] == true,
        tracking: _s(j['tracking']),
        message: _s(j['message']),
      );
  Map<String, dynamic> toJson() =>
      {'ok': ok, 'duplicate': duplicate, 'assigned': assigned, 'tracking': tracking, 'message': message};
}
