import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import 'theme.dart';
import 'widgets.dart';

double _dialogWidth(BuildContext c) => math.max(240.0, math.min(520.0, MediaQuery.of(c).size.width - 96));

/// Add or edit a courier company. Returns the saved id, or null when cancelled.
Future<int?> showCarrierDialog(BuildContext context, DataSource ds, {Carrier? carrier}) async {
  final name = TextEditingController(text: carrier?.name ?? '');
  final contact = TextEditingController(text: carrier?.contactName ?? '');
  final phone = TextEditingController(text: carrier?.phone ?? '');
  final email = TextEditingController(text: carrier?.email ?? '');
  final website = TextEditingController(text: carrier?.website ?? '');
  final track = TextEditingController(text: carrier?.trackingUrl ?? '');
  final notes = TextEditingController(text: carrier?.notes ?? '');
  int? result;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(carrier == null ? 'Add courier company' : 'Edit courier company'),
      content: SizedBox(
        width: _dialogWidth(context),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 4),
            OneField('Courier company name', name, icon: Icons.local_shipping_rounded, caps: TextCapitalization.words),
            OneField('Contact person', contact, icon: Icons.person_rounded, caps: TextCapitalization.words),
            OneField('Contact number', phone, icon: Icons.call_rounded, keyboard: TextInputType.phone),
            OneField('Email', email, icon: Icons.email_rounded, keyboard: TextInputType.emailAddress),
            OneField('Website', website, icon: Icons.language_rounded, keyboard: TextInputType.url),
            OneField('Tracking page link', track, icon: Icons.travel_explore_rounded, keyboard: TextInputType.url),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              child: Text('Tip: if the tracking link has a place for the number, write {no} there, e.g. https://example.com/track?awb={no}. The app then opens the page with the number filled in.',
                  style: TextStyle(fontSize: 12.5, color: OneUi.muted(context))),
            ),
            OneField('Notes (optional)', notes, icon: Icons.sticky_note_2_outlined, maxLines: 2),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
      ],
    ),
  );
  if (ok == true && name.text.trim().isNotEmpty) {
    result = await ds.saveCarrier(Carrier(
      id: carrier?.id ?? 0,
      name: name.text,
      contactName: contact.text.trim(),
      phone: phone.text.trim(),
      email: email.text.trim(),
      website: website.text.trim(),
      trackingUrl: track.text.trim(),
      notes: notes.text.trim(),
    ));
  }
  for (final t in [name, contact, phone, email, website, track, notes]) {
    t.dispose();
  }
  return result;
}

/// Add or edit a contact person of a customer company.
Future<void> showContactDialog(BuildContext context, DataSource ds, int customerId, {ContactPerson? contact}) async {
  final name = TextEditingController(text: contact?.name ?? '');
  final role = TextEditingController(text: contact?.role ?? '');
  final phone = TextEditingController(text: contact?.phone ?? '');
  final email = TextEditingController(text: contact?.email ?? '');
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(contact == null ? 'Add contact person' : 'Edit contact person'),
      content: SizedBox(
        width: _dialogWidth(context),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 4),
            OneField('Name', name, icon: Icons.person_rounded, caps: TextCapitalization.words),
            OneField('Designation (optional)', role, icon: Icons.badge_outlined, caps: TextCapitalization.words),
            OneField('Contact number', phone, icon: Icons.call_rounded, keyboard: TextInputType.phone),
            OneField('Email', email, icon: Icons.email_rounded, keyboard: TextInputType.emailAddress),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
      ],
    ),
  );
  if (ok == true && name.text.trim().isNotEmpty) {
    await ds.saveContact(
        customerId, ContactPerson(id: contact?.id ?? 0, name: name.text, role: role.text.trim(), phone: phone.text.trim(), email: email.text.trim()));
  }
  for (final t in [name, role, phone, email]) {
    t.dispose();
  }
}

/// One row of a contact person with call / email / edit / delete actions. Used on several screens.
class ContactRow extends StatelessWidget {
  final ContactPerson c;
  final void Function(ContactPerson) onCall;
  final void Function(ContactPerson) onEmail;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const ContactRow({super.key, required this.c, required this.onCall, required this.onEmail, this.onEdit, this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(color: OneUi.soft(context), borderRadius: BorderRadius.circular(OneUi.radiusSmall)),
      child: Row(children: [
        const IconBubble(Icons.person_rounded, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (c.role.isNotEmpty) Text(c.role, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: OneUi.muted(context))),
            if (c.phone.isNotEmpty) Text(c.phone, style: TextStyle(fontSize: 13, color: OneUi.muted(context))),
            if (c.email.isNotEmpty) Text(c.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: OneUi.muted(context))),
          ]),
        ),
        Wrap(children: [
          if (c.phone.isNotEmpty) IconButton(tooltip: 'Call / copy number', visualDensity: VisualDensity.compact, icon: const Icon(Icons.call_rounded), onPressed: () => onCall(c)),
          if (c.email.isNotEmpty) IconButton(tooltip: 'Email', visualDensity: VisualDensity.compact, icon: const Icon(Icons.email_rounded), onPressed: () => onEmail(c)),
          if (onEdit != null) IconButton(tooltip: 'Edit', visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_rounded), onPressed: onEdit),
          if (onDelete != null) IconButton(tooltip: 'Delete', visualDensity: VisualDensity.compact, icon: Icon(Icons.delete_outline_rounded, color: OneUi.red), onPressed: onDelete),
        ]),
      ]),
    );
  }
}
