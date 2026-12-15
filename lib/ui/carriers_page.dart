import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import 'actions.dart';
import 'forms.dart';
import 'theme.dart';
import 'widgets.dart';

/// Directory of courier companies: who to call, email, and where to track a parcel.
class CarriersPage extends StatelessWidget {
  final DataSource ds;
  const CarriersPage({super.key, required this.ds});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ds,
      builder: (context, _) {
        final carriers = [...ds.snap.carriers]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showCarrierDialog(context, ds),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add courier company'),
          ),
          body: CustomScrollView(slivers: [
            const OneAppBar('Courier companies'),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
              sliver: SliverToBoxAdapter(
                child: LayoutBuilder(builder: (context, box) {
                  if (carriers.isEmpty) {
                    return const EmptyState(Icons.support_agent_rounded, 'No courier companies yet',
                        subtitle: 'Add the courier companies you use, with their contact number, email and tracking website.');
                  }
                  return masonry([for (final c in carriers) _card(context, c)], columnsFor(box.maxWidth, minCard: 420));
                }),
              ),
            ),
          ]),
        );
      },
    );
  }

  Widget _card(BuildContext context, Carrier c) {
    final used = ds.snap.couriers.where((x) => x.carrierId == c.id).length;
    Widget line(IconData icon, String text, {VoidCallback? onTap, String? tip, IconData? action}) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Icon(icon, size: 20, color: OneUi.muted(context)),
            const SizedBox(width: 10),
            Expanded(child: SelectableText(text, style: const TextStyle(fontSize: 14.5))),
            if (onTap != null) IconButton(tooltip: tip, visualDensity: VisualDensity.compact, icon: Icon(action ?? Icons.open_in_new_rounded), onPressed: onTap),
          ]),
        );
    return OneCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconBubble(Icons.local_shipping_rounded, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800)),
              Text(used == 0 ? 'Not used yet' : '$used courier${used == 1 ? '' : 's'} sent', style: TextStyle(fontSize: 12.5, color: OneUi.muted(context))),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        if (c.contactName.isNotEmpty) line(Icons.person_rounded, c.contactName),
        if (c.phone.isNotEmpty) line(Icons.call_rounded, c.phone, onTap: () => callPhone(context, c.phone), tip: 'Call / copy number', action: Icons.call_rounded),
        if (c.email.isNotEmpty) line(Icons.email_rounded, c.email, onTap: () => emailTo(context, c.email), tip: 'Email', action: Icons.send_rounded),
        if (c.website.isNotEmpty) line(Icons.language_rounded, c.website, onTap: () => openWebsite(context, c.website), tip: 'Open website'),
        if (c.trackingUrl.isNotEmpty) line(Icons.travel_explore_rounded, c.trackingUrl, onTap: () => openTracking(context, c, ''), tip: 'Open tracking page'),
        if (c.notes.isNotEmpty) line(Icons.sticky_note_2_outlined, c.notes),
        if (c.contactName.isEmpty && c.phone.isEmpty && c.email.isEmpty && c.website.isEmpty && c.trackingUrl.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('No contact details yet. Press Edit to add them.', style: TextStyle(color: OneUi.muted(context))),
          ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: OneUi.tone(context, OneUi.red)),
            onPressed: () async {
              if (await confirm(context, 'Delete ${c.name}?', used == 0 ? 'It will be removed from this list.' : 'Couriers already sent keep the name, but lose the link to these details.', yes: 'Delete')) {
                await ds.deleteCarrier(c.id);
              }
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Delete'),
          ),
          FilledButton.tonalIcon(onPressed: () => showCarrierDialog(context, ds, carrier: c), icon: const Icon(Icons.edit_rounded), label: const Text('Edit')),
        ]),
      ]),
    );
  }
}
