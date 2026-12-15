import 'package:flutter/foundation.dart';

import 'models.dart';

/// The single interface the screens talk to.
///  - On the PC it is implemented by [Hub] (real data, lives on the PC).
///  - On the phone it is implemented by [RemoteApi] (forwards every call to the PC over Wi-Fi).
/// Because the screens only use this, both apps look and behave exactly the same.
abstract class DataSource extends ChangeNotifier {
  /// True on the PC (owns the data), false on the phone.
  bool get isHub;

  /// Latest data. Never null; empty until the first load finishes.
  Snapshot get snap;

  /// Non-null when the data could not be loaded (phone: PC unreachable).
  String? get error;

  Future<int> createCourier();
  Future<List<String>> saveCourier(CourierEdit e);
  Future<List<String>> addInvoices(int courierId, List<UploadFile> files);
  Future<Uint8List> invoicePdf(int invoiceId);

  /// Empty [tracking] clears it. Returns an error message, or null when saved.
  Future<String?> setTracking(int courierId, String tracking);
  Future<void> markWaiting(int courierId);
  Future<void> deleteCourier(int courierId);

  Future<ScanResult> scan(String code, String device);
  Future<String?> assignScan(int scanId, int courierId);
  Future<void> deleteScan(int scanId);
  Future<void> deleteAddress(int addressId);

  /// Contact persons of a customer company. [c].id == 0 adds a new one.
  Future<void> saveContact(int customerId, ContactPerson c);
  Future<void> deleteContact(int customerId, int contactId);

  /// Courier companies directory. [c].id == 0 adds a new one; returns the id.
  Future<int> saveCarrier(Carrier c);
  Future<void> deleteCarrier(int carrierId);
  Future<String> exportCsv();
  Future<void> setDefaultCourier(String name);

  /// Pull the newest data now.
  Future<void> refresh();
}
