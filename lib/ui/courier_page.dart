import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/models.dart';
import 'actions.dart';
import 'forms.dart';
import 'pdf_page.dart';
import 'pick.dart';
import 'theme.dart';
import 'widgets.dart';

/// One courier: tracking, firm, invoices, billed-to and deliver-to. Same screen on PC and phone.
class CourierPage extends StatefulWidget {
  final DataSource ds;
  final int courierId;
  final bool embedded; // true when shown in the right-hand pane on a wide screen
  const CourierPage({super.key, required this.ds, required this.courierId, this.embedded = false});

  @override
  State<CourierPage> createState() => _CourierPageState();
}

class _CourierPageState extends State<CourierPage> {
  final _courierName = TextEditingController();
  final _notes = TextEditingController();
  final _custName = TextEditingController();
  final _custGstin = TextEditingController();
  final _billing = TextEditingController();
  final _shipName = TextEditingController();
  final _shipContact = TextEditingController();
  final _shipPhone = TextEditingController();
  final _shipAddr = TextEditingController();
  final _addrLabel = TextEditingController();

  int? _companyId;
  int? _carrierId;
  String _choice = 'same';
  bool _saveAddr = true;
  final Set<int> _removed = {};
  bool _busy = false;

  DataSource get ds => widget.ds;

  @override
  void initState() {
    super.initState();
    final c = ds.snap.courier(widget.courierId);
    if (c != null) _loadFrom(c);
  }

  @override
  void dispose() {
    for (final t in [_courierName, _notes, _custName, _custGstin, _billing, _shipName, _shipContact, _shipPhone, _shipAddr, _addrLabel]) {
      t.dispose();
    }
    super.dispose();
  }

  void _loadFrom(Courier c) {
    _companyId = c.companyId;
    _courierName.text = c.courierName;
    _carrierId = c.carrierId;
    if (_carrierId == null && c.courierName.isNotEmpty) {
      for (final k in ds.snap.carriers) {
        if (k.name.toLowerCase() == c.courierName.toLowerCase()) _carrierId = k.id;
      }
    }
    _notes.text = c.notes;
    _custName.text = c.customerName;
    _custGstin.text = c.customerGstin;
    _billing.text = c.billingAddress;
    _shipName.text = c.shipName;
    _shipContact.text = c.shipContact;
    _shipPhone.text = c.shipPhone;
    final same = c.shipAddress.isEmpty || c.shipAddress == c.billingAddress;
    _shipAddr.text = same ? '' : c.shipAddress;
    _choice = same ? 'same' : (c.shipAddressId != null ? '${c.shipAddressId}' : 'new');
    _removed.clear();
  }

  Customer? _matchCustomer() {
    final g = _custGstin.text.trim().toUpperCase();
    final n = _custName.text.trim().toLowerCase();
    final all = ds.snap.customers;
    if (g.isNotEmpty) {
      for (final c in all) {
        if (c.gstin == g) return c;
      }
    }
    if (n.isNotEmpty) {
      for (final c in all) {
        if (c.name.toLowerCase() == n && (c.gstin.isEmpty || g.isEmpty)) return c;
      }
    }
    return null;
  }

  /// When the customer is typed/changed, bring in their saved billing address.
  void _customerChanged() {
    final c = _matchCustomer();
    if (c != null && _billing.text.trim().isEmpty) _billing.text = c.billingAddress;
    setState(() {});
  }

  void _chooseAddress(String choice, List<SavedAddress> saved) {
    setState(() {
      _choice = choice;
      for (final a in saved) {
        if ('${a.id}' == choice) {
          _shipName.text = a.name;
          _shipContact.text = a.contact;
          _shipPhone.text = a.phone;
          _shipAddr.text = a.address;
        }
      }
      if (choice == 'new') {
        _shipAddr.clear();
        _shipContact.clear();
        _shipPhone.clear();
        _shipName.text = _custName.text;
      }
    });
  }

  CourierEdit _edit({bool wait = false}) => CourierEdit(
        courierId: widget.courierId,
        companyId: _companyId,
        carrierId: _carrierId,
        courierName: _courierName.text,
        notes: _notes.text,
        customerName: _custName.text,
        customerGstin: _custGstin.text,
        billingAddress: _billing.text,
        addrChoice: _choice,
        shipName: _shipName.text,
        shipContact: _shipContact.text,
        shipPhone: _shipPhone.text,
        shipAddress: _shipAddr.text,
        saveAddress: _saveAddr,
        addrLabel: _addrLabel.text,
        removeInvoiceIds: _removed.toList(),
        waitForScan: wait,
      );

  Future<void> _save({bool wait = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final msgs = await ds.saveCourier(_edit(wait: wait));
      if (!mounted) return;
      final c = ds.snap.courier(widget.courierId);
      if (c != null) _loadFrom(c);
      toast(context, msgs.isEmpty ? 'Saved' : msgs.join('\n'));
      if (wait && !widget.embedded && Navigator.of(context).canPop()) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) toast(context, 'Could not save: PC not reachable');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addInvoices() async {
    final files = await pickPdfs();
    if (files.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      await ds.saveCourier(_edit()); // keep what was typed
      final msgs = await ds.addInvoices(widget.courierId, files);
      if (!mounted) return;
      final c = ds.snap.courier(widget.courierId);
      if (c != null) _loadFrom(c);
      if (msgs.isNotEmpty) toast(context, msgs.join('\n'));
    } catch (e) {
      if (mounted) toast(context, 'Could not add invoices: PC not reachable');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _manualTracking(Courier c) async {
    final t = TextEditingController(text: c.trackingNo);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Tracking number'),
        content: TextField(controller: t, autofocus: true, decoration: const InputDecoration(prefixIcon: Icon(Icons.tag_rounded), hintText: 'Type or paste')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      final err = await ds.setTracking(c.id, t.text);
      if (err != null && mounted) toast(context, err);
    }
    t.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ds,
      builder: (context, _) {
        final c = ds.snap.courier(widget.courierId);
        if (c == null) {
          return Scaffold(
            appBar: widget.embedded ? null : AppBar(),
            body: const Center(child: EmptyState(Icons.local_shipping_outlined, 'This courier no longer exists')),
          );
        }
        final cust = _matchCustomer();
        final saved = cust?.addresses ?? const <SavedAddress>[];
        return Scaffold(
          appBar: widget.embedded ? null : AppBar(title: Text('Courier #${c.id}')),
          body: LayoutBuilder(builder: (context, box) {
            // wide window: two columns of cards side by side, so the space is used; phone: one column
            final two = box.maxWidth >= 880;
            final left = <Widget>[
              _headerCard(c),
              const SectionLabel('SENDING FIRM', icon: Icons.apartment_rounded),
              _firmCard(),
              const SectionLabel('COURIER COMPANY', icon: Icons.local_shipping_rounded),
              _carrierCard(c),
              const SectionLabel('INVOICES IN THIS PARCEL', icon: Icons.receipt_long_rounded),
              _invoicesCard(c),
            ];
            final right = <Widget>[
              const SectionLabel('BILLED TO', icon: Icons.badge_rounded),
              _billedCard(),
              const SectionLabel('CONTACT PERSONS', icon: Icons.contacts_rounded),
              _contactsCard(cust),
              const SectionLabel('DELIVER TO', icon: Icons.location_on_rounded),
              _deliverCard(saved),
            ];
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: two ? 1700 : 820),
                    child: two
                        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: left)),
                            const SizedBox(width: 16),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: right)),
                          ])
                        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...left, ...right]),
                  ),
                ),
              ],
            );
          }),
          // hide the Save bar while the keyboard is open so it does not eat the screen
          bottomNavigationBar: MediaQuery.of(context).viewInsets.bottom > 0
              ? null
              : SafeArea(
            child: Container(
              color: OneUi.canvas(context),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width >= 880 ? 1700 : 820),
                  child: Row(children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: _busy ? null : () => _save(),
                        icon: const Icon(Icons.save_rounded),
                        label: const Text('Save'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : () => _save(wait: true),
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        label: Text(MediaQuery.of(context).size.width < 360 ? 'Save & scan' : 'Save & wait for scan', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------------ cards
  Widget _headerCard(Courier c) {
    final hasTrack = c.trackingNo.isNotEmpty;
    return OneCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconBubble(c.status == 'dispatched' ? Icons.check_rounded : Icons.local_shipping_rounded,
              color: c.status == 'dispatched' ? OneUi.green : (c.status == 'awaiting_scan' ? OneUi.orange : null), size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.customerName.isEmpty ? 'Courier #${c.id}' : c.customerName,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('#${c.id} · ${c.createdAt.length >= 10 ? c.createdAt.substring(0, 10) : ''}', style: TextStyle(color: OneUi.muted(context))),
              const SizedBox(height: 8),
              StatusChip(c.status),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: OneUi.soft(context), borderRadius: BorderRadius.circular(OneUi.radiusSmall)),
          child: Row(children: [
            Icon(Icons.pin_rounded, color: hasTrack ? OneUi.green : OneUi.muted(context)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Tracking number', style: TextStyle(fontSize: 12, color: OneUi.muted(context), fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                hasTrack
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: SelectableText(c.trackingNo, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: 1, fontFamily: 'Consolas')),
                      )
                    : Text(c.status == 'awaiting_scan' ? 'Waiting for the phone to scan...' : 'Not scanned yet',
                        style: TextStyle(fontSize: 16, color: OneUi.muted(context))),
                if (c.scannedAt.isNotEmpty) Text('Scanned ${c.scannedAt}', style: TextStyle(fontSize: 12, color: OneUi.muted(context))),
              ]),
            ),
            if (hasTrack)
              IconButton(
                tooltip: 'Copy tracking number',
                icon: const Icon(Icons.copy_rounded),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: c.trackingNo));
                  toast(context, 'Tracking number copied');
                },
              ),
          ]),
        ),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          if (c.status != 'awaiting_scan')
            FilledButton.tonalIcon(
              onPressed: () => ds.markWaiting(c.id),
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: Text(hasTrack ? 'Re-scan' : 'Wait for scan'),
            ),
          OutlinedButton.icon(onPressed: () => _manualTracking(c), icon: const Icon(Icons.keyboard_rounded), label: const Text('Type number')),
          OutlinedButton.icon(
            onPressed: () {
              final lines = [c.deliveryName, c.deliveryAddress, if (c.shipContact.isNotEmpty || c.shipPhone.isNotEmpty) 'Attn: ${c.shipContact} ${c.shipPhone}'.trim()];
              Clipboard.setData(ClipboardData(text: lines.where((e) => e.isNotEmpty).join('\n')));
              toast(context, 'Delivery address copied');
            },
            icon: const Icon(Icons.content_copy_rounded),
            label: const Text('Copy address'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: OneUi.red),
            onPressed: () async {
              if (await confirm(context, 'Delete this courier?', 'The entry and its invoice PDFs will be removed.')) {
                await ds.deleteCourier(c.id);
                if (mounted && !widget.embedded && Navigator.of(context).canPop()) Navigator.of(context).pop();
              }
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Delete'),
          ),
        ]),
      ]),
    );
  }

  Widget _carrierCard(Courier c) {
    final carriers = ds.snap.carriers;
    final Carrier? cur = carriers.where((k) => k.id == _carrierId).firstOrNull;
    Widget kv(IconData icon, String text, {VoidCallback? onTap, String? tip, IconData? action}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Icon(icon, size: 19, color: OneUi.muted(context)),
            const SizedBox(width: 10),
            Expanded(child: SelectableText(text)),
            if (onTap != null) IconButton(tooltip: tip, visualDensity: VisualDensity.compact, icon: Icon(action ?? Icons.open_in_new_rounded), onPressed: onTap),
          ]),
        );
    return OneCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in carriers)
            ChoiceChip(
              avatar: const Icon(Icons.local_shipping_rounded, size: 18),
              label: _chipLabel(k.name),
              selected: _carrierId == k.id,
              onSelected: (_) => setState(() {
                _carrierId = k.id;
                _courierName.text = k.name;
              }),
            ),
          ActionChip(
            avatar: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add'),
            onPressed: () async {
              final id = await showCarrierDialog(context, ds);
              if (id != null && mounted) {
                setState(() {
                  _carrierId = id;
                  for (final k in ds.snap.carriers) {
                    if (k.id == id) _courierName.text = k.name;
                  }
                });
              }
            },
          ),
        ]),
        if (cur != null) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: OneUi.soft(context), borderRadius: BorderRadius.circular(OneUi.radiusSmall)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (cur.contactName.isNotEmpty) kv(Icons.person_rounded, cur.contactName),
              if (cur.phone.isNotEmpty) kv(Icons.call_rounded, cur.phone, onTap: () => callPhone(context, cur.phone), tip: 'Call / copy number', action: Icons.call_rounded),
              if (cur.email.isNotEmpty) kv(Icons.email_rounded, cur.email, onTap: () => emailTo(context, cur.email), tip: 'Email', action: Icons.send_rounded),
              if (cur.website.isNotEmpty) kv(Icons.language_rounded, cur.website, onTap: () => openWebsite(context, cur.website), tip: 'Open website'),
              if (cur.contactName.isEmpty && cur.phone.isEmpty && cur.email.isEmpty && cur.website.isEmpty)
                Text('No contact details saved yet. Press "Edit details".', style: TextStyle(color: OneUi.muted(context))),
            ]),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 10, children: [
            FilledButton.tonalIcon(
              onPressed: () => openTracking(context, cur, c.trackingNo),
              icon: const Icon(Icons.travel_explore_rounded),
              label: Text(c.trackingNo.isEmpty ? 'Open tracking site' : 'Track this parcel'),
            ),
            OutlinedButton.icon(onPressed: () => showCarrierDialog(context, ds, carrier: cur), icon: const Icon(Icons.edit_rounded), label: const Text('Edit details')),
          ]),
        ] else
          Padding(padding: const EdgeInsets.only(top: 12), child: Text('Choose the courier company used for this parcel, or add a new one.', style: TextStyle(color: OneUi.muted(context)))),
      ]),
    );
  }

  Widget _contactsCard(Customer? cust) {
    return OneCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (cust == null)
          Text('Save this courier once (with the customer name filled in) to add contact persons for the company.', style: TextStyle(color: OneUi.muted(context)))
        else ...[
          if (cust.contacts.isEmpty)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('No contact person saved for ${cust.name}.', style: TextStyle(color: OneUi.muted(context)))),
          for (final p in cust.contacts)
            ContactRow(
              c: p,
              onCall: (x) => callPhone(context, x.phone),
              onEmail: (x) => emailTo(context, x.email),
              onEdit: () => showContactDialog(context, ds, cust.id, contact: p),
              onDelete: () async {
                if (await confirm(context, 'Remove ${p.name}?', 'This contact person will be deleted.', yes: 'Remove')) {
                  await ds.deleteContact(cust.id, p.id);
                }
              },
            ),
          FilledButton.tonalIcon(
            onPressed: () => showContactDialog(context, ds, cust.id),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Add contact person'),
          ),
        ],
      ]),
    );
  }

  /// Chip text that can never be wider than the screen (long firm / address names on small phones).
  Widget _chipLabel(String s) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: (MediaQuery.of(context).size.width - 150).clamp(120.0, 520.0)),
        child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis),
      );

  Widget _firmCard() {
    return OneCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in kCompanies)
            ChoiceChip(
              avatar: CircleAvatar(radius: 6, backgroundColor: firmColor(f.id)),
              label: _chipLabel(f.name),
              selected: _companyId == f.id,
              onSelected: (_) => setState(() => _companyId = f.id),
            ),
        ]),
        const SizedBox(height: 16),
        OneField('Notes (optional)', _notes, icon: Icons.sticky_note_2_outlined),
      ]),
    );
  }

  Widget _invoicesCard(Courier c) {
    return OneCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (c.invoices.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('No invoice in this parcel. Fill in the customer and address below by hand, or add invoice PDFs.',
                style: TextStyle(color: OneUi.muted(context))),
          ),
        for (final i in c.invoices)
          Opacity(
            opacity: _removed.contains(i.id) ? .4 : 1,
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
              decoration: BoxDecoration(color: OneUi.soft(context), borderRadius: BorderRadius.circular(OneUi.radiusSmall)),
              // two rows so nothing is squeezed on a narrow phone: details on top, actions below
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(children: [
                    const IconBubble(Icons.description_rounded, size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(i.invoiceNo.isEmpty ? 'Invoice (unreadable)' : i.invoiceNo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w700, decoration: _removed.contains(i.id) ? TextDecoration.lineThrough : null)),
                        Text([_dmy(i.invoiceDate), i.description].where((e) => e.isNotEmpty).join(' · '),
                            maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: OneUi.muted(context))),
                      ]),
                    ),
                    if (i.total != null) ...[
                      const SizedBox(width: 8),
                      Text(money(i.total), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ]),
                ),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (i.rawText.isNotEmpty)
                  IconButton(
                    tooltip: 'What the app read from this PDF',
                    icon: const Icon(Icons.manage_search_rounded),
                    onPressed: () => showDialog(
                      context: context,
                      builder: (d) => AlertDialog(
                        title: const Text('Text the app read'),
                        content: SizedBox(width: (MediaQuery.of(context).size.width - 96).clamp(200.0, 560.0), child: SingleChildScrollView(child: SelectableText(i.rawText, style: const TextStyle(fontFamily: 'Consolas', fontSize: 12)))),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: i.rawText));
                              toast(context, 'Copied');
                            },
                            child: const Text('Copy all'),
                          ),
                          FilledButton(onPressed: () => Navigator.pop(d), child: const Text('Close')),
                        ],
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: 'View invoice',
                  icon: const Icon(Icons.visibility_rounded),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => PdfPage(ds: ds, invoiceId: i.id, title: i.invoiceNo.isEmpty ? 'Invoice' : i.invoiceNo))),
                ),
                IconButton(
                  tooltip: _removed.contains(i.id) ? 'Undo remove' : 'Remove from this parcel',
                  icon: Icon(_removed.contains(i.id) ? Icons.undo_rounded : Icons.close_rounded, color: OneUi.red),
                  onPressed: () => setState(() => _removed.contains(i.id) ? _removed.remove(i.id) : _removed.add(i.id)),
                ),
                ]),
              ]),
            ),
          ),
        FilledButton.tonalIcon(onPressed: _busy ? null : _addInvoices, icon: const Icon(Icons.upload_file_rounded), label: const Text('Add invoice PDFs')),
        if (_removed.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text('Removed invoices are deleted when you press Save.', style: TextStyle(fontSize: 12.5, color: OneUi.muted(context)))),
      ]),
    );
  }

  Widget _billedCard() {
    return OneCard(
      child: Column(children: [
        OneField('Customer name', _custName, icon: Icons.business_rounded, onChanged: (_) => setState(() {}), onEditingComplete: _customerChanged),
        OneField('Customer GSTIN', _custGstin, icon: Icons.tag_rounded, caps: TextCapitalization.characters, onEditingComplete: _customerChanged),
        OneField('Billing address', _billing, icon: Icons.home_work_outlined, maxLines: 3),
      ]),
    );
  }

  Widget _deliverCard(List<SavedAddress> saved) {
    return OneCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(
            avatar: const Icon(Icons.home_work_outlined, size: 18),
            label: const Text('Same as billing'),
            selected: _choice == 'same',
            onSelected: (_) => _chooseAddress('same', saved),
          ),
          for (final a in saved)
            ChoiceChip(
              avatar: const Icon(Icons.bookmark_rounded, size: 18),
              label: _chipLabel(a.label),
              selected: _choice == '${a.id}',
              onSelected: (_) => _chooseAddress('${a.id}', saved),
            ),
          ChoiceChip(
            avatar: const Icon(Icons.add_location_alt_rounded, size: 18),
            label: const Text('Different address'),
            selected: _choice == 'new',
            onSelected: (_) => _chooseAddress('new', saved),
          ),
        ]),
        const SizedBox(height: 16),
        if (_choice == 'same')
          Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('The parcel goes to the billing address above.', style: TextStyle(color: OneUi.muted(context))))
        else
          OneField('Receiver / company name', _shipName, icon: Icons.apartment_rounded),
        // pick the person to contact from the company's saved contacts
        if ((_matchCustomer()?.contacts ?? const <ContactPerson>[]).isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('Contact:', style: TextStyle(fontWeight: FontWeight.w600, color: OneUi.muted(context))),
              for (final p in _matchCustomer()!.contacts)
                ActionChip(
                  avatar: const Icon(Icons.person_rounded, size: 18),
                  label: _chipLabel(p.name),
                  onPressed: () => setState(() {
                    _shipContact.text = p.name;
                    _shipPhone.text = p.phone;
                  }),
                ),
            ]),
          ),
        // side by side on wide screens, stacked on a narrow phone
        LayoutBuilder(builder: (context, box) {
          final contact = OneField('Contact person', _shipContact, icon: Icons.person_rounded);
          final phone = OneField('Phone', _shipPhone, icon: Icons.call_rounded, keyboard: TextInputType.phone);
          if (box.maxWidth < 420) return Column(children: [contact, phone]);
          return Row(children: [Expanded(child: contact), const SizedBox(width: 12), Expanded(child: phone)]);
        }),
        if (_choice != 'same') ...[
          OneField('Delivery address', _shipAddr, icon: Icons.location_on_outlined, maxLines: 4),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            decoration: BoxDecoration(color: OneUi.soft(context), borderRadius: BorderRadius.circular(OneUi.radiusSmall)),
            child: Column(children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Save this address for this customer'),
                subtitle: const Text('Offered next time together with the billing address'),
                value: _saveAddr,
                onChanged: (v) => setState(() => _saveAddr = v),
              ),
              if (_saveAddr)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, right: 8),
                  child: TextField(controller: _addrLabel, decoration: const InputDecoration(labelText: 'Short name, e.g. Asoj plant', prefixIcon: Icon(Icons.bookmark_add_rounded))),
                ),
            ]),
          ),
        ],
      ]),
    );
  }

  String _dmy(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}-${p[1]}-${p[0]}' : iso;
  }
}
