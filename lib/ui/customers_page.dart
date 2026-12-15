import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import 'actions.dart';
import 'forms.dart';
import 'theme.dart';
import 'widgets.dart';

/// Customers (created automatically from invoices) with their contact persons and saved delivery addresses.
class CustomersPage extends StatefulWidget {
  final DataSource ds;
  const CustomersPage({super.key, required this.ds});
  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ds = widget.ds;
    return ListenableBuilder(
      listenable: ds,
      builder: (context, _) {
        final q = _search.text.trim().toLowerCase();
        final rows = ds.snap.customers.where((c) => q.isEmpty || '${c.name} ${c.gstin} ${c.contacts.map((e) => e.name).join(' ')}'.toLowerCase().contains(q)).toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return CustomScrollView(slivers: [
          const OneAppBar('Customers'),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            sliver: SliverToBoxAdapter(
              child: LayoutBuilder(builder: (context, box) {
                return Column(children: [
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search customer, GSTIN or contact',
                      fillColor: OneUi.card(context),
                      prefixIcon: const Icon(Icons.search_rounded),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: OneUi.border(context))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: OneUi.border(context))),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (rows.isEmpty)
                    const EmptyState(Icons.people_outline_rounded, 'No customers yet', subtitle: 'They are added automatically from your invoices.')
                  else
                    masonry([for (final c in rows) _customer(context, c)], columnsFor(box.maxWidth, minCard: 440)),
                ]);
              }),
            ),
          ),
        ]);
      },
    );
  }

  Widget _customer(BuildContext context, Customer c) {
    final ds = widget.ds;
    return OneCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconBubble(Icons.business_rounded),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              if (c.gstin.isNotEmpty) Text(c.gstin, style: TextStyle(fontFamily: 'Consolas', color: OneUi.muted(context))),
            ]),
          ),
        ]),
        if (c.billingAddress.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.home_work_outlined, size: 18, color: OneUi.muted(context)),
            const SizedBox(width: 8),
            Expanded(child: Text(c.billingAddress, style: TextStyle(color: OneUi.muted(context)))),
          ]),
        ],
        const SizedBox(height: 14),
        Row(children: [
          Icon(Icons.contacts_rounded, size: 18, color: OneUi.muted(context)),
          const SizedBox(width: 8),
          Expanded(child: Text('CONTACT PERSONS', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: OneUi.muted(context)))),
          TextButton.icon(onPressed: () => showContactDialog(context, ds, c.id), icon: const Icon(Icons.person_add_alt_1_rounded), label: const Text('Add')),
        ]),
        if (c.contacts.isEmpty)
          Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('No contact person saved.', style: TextStyle(fontSize: 12.5, color: OneUi.muted(context))))
        else
          for (final p in c.contacts)
            ContactRow(
              c: p,
              onCall: (x) => callPhone(context, x.phone),
              onEmail: (x) => emailTo(context, x.email),
              onEdit: () => showContactDialog(context, ds, c.id, contact: p),
              onDelete: () async {
                if (await confirm(context, 'Remove ${p.name}?', 'This contact person will be deleted.', yes: 'Remove')) {
                  await ds.deleteContact(c.id, p.id);
                }
              },
            ),
        const SizedBox(height: 6),
        Row(children: [
          Icon(Icons.bookmark_rounded, size: 18, color: OneUi.muted(context)),
          const SizedBox(width: 8),
          Text('DELIVERY ADDRESSES', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: OneUi.muted(context))),
        ]),
        const SizedBox(height: 6),
        if (c.addresses.isEmpty)
          Text('No saved delivery address: parcels go to the billing address.', style: TextStyle(fontSize: 12.5, color: OneUi.muted(context)))
        else
          for (final a in c.addresses)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
              decoration: BoxDecoration(color: OneUi.soft(context), borderRadius: BorderRadius.circular(OneUi.radiusSmall)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.bookmark_rounded, size: 20, color: OneUi.blue)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (a.name.isNotEmpty) Text(a.name),
                    if (a.contact.isNotEmpty || a.phone.isNotEmpty) Text('${a.contact} ${a.phone}'.trim(), style: TextStyle(color: OneUi.muted(context))),
                    Text(a.address, style: TextStyle(color: OneUi.muted(context))),
                  ]),
                ),
                IconButton(
                  tooltip: 'Remove saved address',
                  icon: Icon(Icons.delete_outline_rounded, color: OneUi.red),
                  onPressed: () async {
                    if (await confirm(context, 'Remove this address?', '"${a.label}" will no longer be offered for ${c.name}.', yes: 'Remove')) {
                      await ds.deleteAddress(a.id);
                    }
                  },
                ),
              ]),
            ),
      ]),
    );
  }
}
