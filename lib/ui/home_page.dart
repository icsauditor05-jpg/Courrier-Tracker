import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../core/api.dart';
import '../core/models.dart';
import 'courier_page.dart';
import 'pick.dart';
import 'theme.dart';
import 'widgets.dart';

/// Couriers list. On a wide screen (PC) the selected courier opens in the right-hand pane.
class HomePage extends StatefulWidget {
  final DataSource ds;
  final bool wide;
  const HomePage({super.key, required this.ds, required this.wide});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _search = TextEditingController();
  int? _firm;
  String? _status;
  int? _selected;

  DataSource get ds => widget.ds;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Courier> _filtered() {
    final q = _search.text.trim().toLowerCase();
    return ds.snap.couriers.where((c) {
      if (_firm != null && c.companyId != _firm) return false;
      if (_status != null && c.status != _status) return false;
      if (q.isEmpty) return true;
      final hay = [c.customerName, c.trackingNo, c.shipName, c.shipAddress, c.billingAddress, c.invoiceNumbers, c.shipContact, c.shipPhone, '#${c.id}']
          .join(' ')
          .toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  void _open(int id) {
    if (widget.wide) {
      setState(() => _selected = id);
    } else {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CourierPage(ds: ds, courierId: id)));
    }
  }

  Future<void> _newCourier() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('New courier', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            OneCard(
              color: OneUi.soft(context),
              onTap: () => Navigator.pop(c, 'invoice'),
              child: const Row(children: [
                IconBubble(Icons.upload_file_rounded, size: 48),
                SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Upload invoice PDFs', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text('Firm, customer and address are read automatically. Pick several if the parcel has more than one invoice.'),
                  ]),
                ),
              ]),
            ),
            OneCard(
              color: OneUi.soft(context),
              onTap: () => Navigator.pop(c, 'none'),
              child: const Row(children: [
                IconBubble(Icons.edit_note_rounded, size: 48, color: OneUi.orange),
                SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('No invoice', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text('Enter the customer and address by hand.'),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    List<UploadFile> files = [];
    if (choice == 'invoice') {
      files = await pickPdfs();
      if (files.isEmpty || !mounted) return;
    }
    try {
      final id = await ds.createCourier();
      if (files.isNotEmpty) {
        final msgs = await ds.addInvoices(id, files);
        if (mounted && msgs.isNotEmpty) toast(context, msgs.join('\n'));
      }
      if (mounted) _open(id);
    } catch (_) {
      if (mounted) toast(context, 'PC not reachable. Same Wi-Fi?');
    }
  }

  Future<void> _export() async {
    final csv = await ds.exportCsv();
    final dir = await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
    final f = File('${dir.path}${Platform.pathSeparator}courier_register.csv');
    await f.writeAsString(csv);
    if (mounted) toast(context, 'Saved ${f.path}');
  }

  Future<void> _attach(ScanRec s) async {
    final open = ds.snap.couriers.where((c) => c.trackingNo.isEmpty).toList();
    final id = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .7),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Attach ${s.trackingNo} to...', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Flexible(
              child: open.isEmpty
                  ? const Padding(padding: EdgeInsets.all(24), child: Text('Every courier already has a tracking number.'))
                  : ListView(padding: const EdgeInsets.symmetric(horizontal: 16), shrinkWrap: true, children: [
                      for (final o in open)
                        OneCard(
                          color: OneUi.soft(context),
                          margin: const EdgeInsets.only(bottom: 8),
                          onTap: () => Navigator.pop(c, o.id),
                          child: Row(children: [
                            IconBubble(Icons.local_shipping_rounded, color: firmColor(o.companyId), size: 40),
                            const SizedBox(width: 12),
                            Expanded(child: Text('#${o.id}  ${o.customerName.isEmpty ? '(no customer)' : o.customerName}', style: const TextStyle(fontWeight: FontWeight.w600))),
                          ]),
                        ),
                    ]),
            ),
          ]),
        ),
      ),
    );
    if (id != null) {
      final err = await ds.assignScan(s.id, id);
      if (err != null && mounted) toast(context, err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _listPane();
    if (!widget.wide) return list;
    return Row(children: [
      SizedBox(width: 470, child: list),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 12, 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(OneUi.radius),
            child: Container(
              color: OneUi.canvas(context),
              child: _selected == null
                  ? const Center(child: EmptyState(Icons.touch_app_rounded, 'Select a courier', subtitle: 'Or press "New courier" to add one.'))
                  : CourierPage(key: ValueKey(_selected), ds: ds, courierId: _selected!, embedded: true),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _listPane() {
    return ListenableBuilder(
      listenable: ds,
      builder: (context, _) {
        final snap = ds.snap;
        final items = _filtered();
        final waiting = snap.waiting;
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _newCourier,
            icon: const Icon(Icons.add_rounded),
            label: const Text('New courier'),
          ),
          body: CustomScrollView(slivers: [
            OneAppBar('Couriers', actions: [
              if (ds.isHub) RoundIconButton(icon: Icons.download_rounded, tooltip: 'Export to Excel / CSV', onPressed: _export),
            ]),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (ds.error != null)
                    OneCard(
                      color: OneUi.red.withValues(alpha: .12),
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        Icon(Icons.wifi_off_rounded, color: OneUi.tone(context, OneUi.red)),
                        const SizedBox(width: 12),
                        Expanded(child: Text(ds.error!, style: const TextStyle(fontWeight: FontWeight.w600))),
                      ]),
                    ),
                  if (waiting != null)
                    OneCard(
                      color: OneUi.orange.withValues(alpha: .14),
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        Icon(Icons.qr_code_scanner_rounded, color: OneUi.tone(context, OneUi.orange)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Waiting for scan: ${waiting.customerName.isEmpty ? 'Courier #${waiting.id}' : waiting.customerName}',
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(snap.waitingCount > 1 ? '+${snap.waitingCount - 1} more waiting' : 'Scan the parcel with the Android app',
                                style: TextStyle(fontSize: 12.5, color: OneUi.muted(context))),
                          ]),
                        ),
                      ]),
                    ),
                  for (final s in snap.unassigned)
                    OneCard(
                      padding: const EdgeInsets.fromLTRB(16, 12, 10, 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          const IconBubble(Icons.inbox_rounded, color: OneUi.orange, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(s.trackingNo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontFamily: 'Consolas')),
                              Text('Scanned with no courier waiting', style: TextStyle(fontSize: 12, color: OneUi.muted(context))),
                            ]),
                          ),
                        ]),
                        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                          TextButton.icon(onPressed: () => ds.deleteScan(s.id), icon: const Icon(Icons.close_rounded), label: const Text('Discard')),
                          TextButton.icon(onPressed: () => _attach(s), icon: const Icon(Icons.link_rounded), label: const Text('Attach')),
                        ]),
                      ]),
                    ),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search customer, tracking, invoice',
                      fillColor: OneUi.card(context),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _search.clear())),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: OneUi.border(context))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: OneUi.border(context))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: const BorderSide(color: OneUi.blue, width: 1.6)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 44,
                    child: ListView(scrollDirection: Axis.horizontal, children: [
                      for (final f in kCompanies)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            avatar: CircleAvatar(radius: 6, backgroundColor: firmColor(f.id)),
                            label: Text(firmShort(f.id)),
                            selected: _firm == f.id,
                            onSelected: (v) => setState(() => _firm = v ? f.id : null),
                          ),
                        ),
                      for (final s in const [('awaiting_scan', 'Waiting', Icons.qr_code_scanner_rounded), ('dispatched', 'Dispatched', Icons.check_circle_outline_rounded), ('draft', 'Draft', Icons.edit_note_rounded)])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            avatar: Icon(s.$3, size: 18),
                            label: Text(s.$2),
                            selected: _status == s.$1,
                            onSelected: (v) => setState(() => _status = v ? s.$1 : null),
                          ),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  if (items.isEmpty)
                    EmptyState(Icons.local_shipping_outlined, snap.couriers.isEmpty ? 'No couriers yet' : 'Nothing matches',
                        subtitle: snap.couriers.isEmpty ? 'Press "New courier" and choose an invoice PDF.' : 'Try another search or filter.'),
                ]),
              ),
            ),
            // courier cards: as many columns as fit the window
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 520,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: 160 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3),
                ),
                delegate: SliverChildBuilderDelegate((context, i) => _tile(items[i]), childCount: items.length),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ]),
        );
      },
    );
  }

  Widget _tile(Courier c) {
    final selected = widget.wide && _selected == c.id;
    return OneCard(
      onTap: () => _open(c.id),
      margin: EdgeInsets.zero,
      color: selected ? OneUi.blue.withValues(alpha: .14) : null,
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Row(children: [
          Expanded(
            child: Text(c.customerName.isEmpty ? 'Courier #${c.id}' : c.customerName,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          StatusChip(c.status),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: firmColor(c.companyId).withValues(alpha: .16), borderRadius: BorderRadius.circular(99)),
            child: Text(firmShort(c.companyId), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: OneUi.tone(context, firmColor(c.companyId)))),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(c.invoices.isEmpty ? 'No invoice' : c.invoiceNumbers,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: OneUi.muted(context))),
          ),
          Text(c.createdAt.length >= 10 ? c.createdAt.substring(5, 10) : '', style: TextStyle(fontSize: 12, color: OneUi.muted(context))),
        ]),
        if (c.deliveryAddress.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(children: [
            Icon(Icons.location_on_outlined, size: 16, color: OneUi.muted(context)),
            const SizedBox(width: 4),
            Expanded(
              child: Text('${c.shipName.isNotEmpty && c.shipName != c.customerName ? '${c.shipName}, ' : ''}${c.deliveryAddress.replaceAll('\n', ' ')}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: OneUi.muted(context))),
            ),
          ]),
        ],
        if (c.trackingNo.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.pin_rounded, size: 17, color: OneUi.green),
            const SizedBox(width: 6),
            Text(c.trackingNo, style: const TextStyle(fontWeight: FontWeight.w800, fontFamily: 'Consolas', letterSpacing: .6)),
          ]),
        ],
      ]),
    );
  }
}
