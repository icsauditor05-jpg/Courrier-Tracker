import 'package:flutter/material.dart';

import '../core/models.dart';
import 'theme.dart';

/// Big rounded white card, the basic One UI building block.
class OneCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsets margin;
  const OneCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
    this.color,
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  @override
  Widget build(BuildContext context) {
    final dark = OneUi.dark(context);
    return Padding(
      padding: margin,
      child: Material(
        color: color ?? OneUi.card(context),
        elevation: dark ? 0 : 1.5,
        shadowColor: Colors.black.withValues(alpha: .12),
        surfaceTintColor: Colors.transparent,
        // a thin outline keeps white cards visible on the light grey page
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OneUi.radius),
          side: BorderSide(color: dark ? Colors.transparent : OneUi.border(context)),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? Padding(padding: padding, child: child) : InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// Small grey heading above a card group.
class SectionLabel extends StatelessWidget {
  final String text;
  final IconData? icon;
  const SectionLabel(this.text, {super.key, this.icon});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
        child: Row(children: [
          if (icon != null) ...[Icon(icon, size: 18, color: OneUi.muted(context)), const SizedBox(width: 8)],
          Text(text, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: OneUi.muted(context), letterSpacing: .2)),
        ]),
      );
}

/// Round icon in a soft circle, used inside cards.
class IconBubble extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final double size;
  const IconBubble(this.icon, {super.key, this.color, this.size = 44});
  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.withValues(alpha: .16), shape: BoxShape.circle),
      child: Icon(icon, color: OneUi.tone(context, c), size: size * .5),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  const RoundIconButton({super.key, required this.icon, required this.tooltip, this.onPressed, this.color});
  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, color: color),
        style: IconButton.styleFrom(backgroundColor: OneUi.soft(context)),
      );
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    late final String label;
    late final IconData icon;
    late final Color color;
    switch (status) {
      case 'awaiting_scan':
        label = 'Waiting for scan';
        icon = Icons.qr_code_scanner_rounded;
        color = OneUi.orange;
        break;
      case 'dispatched':
        label = 'Dispatched';
        icon = Icons.check_circle_rounded;
        color = OneUi.green;
        break;
      default:
        label = 'Draft';
        icon = Icons.edit_note_rounded;
        color = OneUi.muted(context);
    }
    final fg = OneUi.tone(context, color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: .18), borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: fg),
        const SizedBox(width: 5),
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fg))),
      ]),
    );
  }
}

/// Text field with optional leading icon.
class OneField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final IconData? icon;
  final int maxLines;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onEditingComplete;
  final TextCapitalization caps;
  const OneField(this.label, this.controller,
      {super.key, this.icon, this.maxLines = 1, this.keyboard, this.onChanged, this.onEditingComplete, this.caps = TextCapitalization.none});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          minLines: maxLines > 1 ? maxLines : 1,
          maxLines: maxLines,
          keyboardType: maxLines > 1 ? TextInputType.multiline : keyboard,
          textCapitalization: caps,
          onChanged: onChanged,
          onEditingComplete: onEditingComplete,
          decoration: InputDecoration(labelText: label, prefixIcon: icon == null ? null : Icon(icon, size: 22)),
        ),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  const EmptyState(this.icon, this.title, {super.key, this.subtitle});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 56, color: OneUi.muted(context).withValues(alpha: .6)),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!, textAlign: TextAlign.center, style: TextStyle(color: OneUi.muted(context))),
          ],
        ]),
      );
}

void toast(BuildContext context, String msg) {
  final m = ScaffoldMessenger.maybeOf(context);
  m?.hideCurrentSnackBar();
  m?.showSnackBar(SnackBar(content: Text(msg)));
}

Future<bool> confirm(BuildContext context, String title, String body, {String yes = 'Delete', IconData icon = Icons.delete_rounded}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: Icon(icon, color: OneUi.red, size: 32),
      title: Text(title, textAlign: TextAlign.center),
      content: Text(body, textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: OneUi.red), onPressed: () => Navigator.pop(c, true), child: Text(yes)),
      ],
    ),
  );
  return r ?? false;
}

String firmName(int? id) {
  for (final c in kCompanies) {
    if (c.id == id) return c.name;
  }
  return '';
}

/// Short badge text for a firm, e.g. "ICS", "ICS LLP", "Infinity (New)".
String firmShort(int? id) {
  switch (id) {
    case 1:
      return 'ICS';
    case 2:
      return 'Infinity New';
    case 3:
      return 'Infinity Old';
    case 4:
      return 'ICS LLP';
  }
  return '-';
}

Color firmColor(int? id) {
  switch (id) {
    case 1:
      return const Color(0xFF3E91FF);
    case 2:
      return const Color(0xFF8B5CF6);
    case 3:
      return const Color(0xFFF59E0B);
    case 4:
      return const Color(0xFF14B8A6);
  }
  return const Color(0xFF9CA3AF);
}

String money(double? v) {
  if (v == null) return '';
  final s = v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2);
  final parts = s.split('.');
  var ip = parts[0];
  // Indian digit grouping: 12,34,567
  if (ip.length > 3) {
    final last3 = ip.substring(ip.length - 3);
    var rest = ip.substring(0, ip.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    ip = '${groups.join(',')},$last3';
  }
  return '₹ $ip${parts.length > 1 ? '.${parts[1]}' : ''}';
}

// ---------------------------------------------------------------------------- responsive helpers

/// Page title bar. Big collapsing title on a phone held upright, compact bar everywhere else
/// (PC, tablets, landscape) so the space goes to content instead of an empty header.
class OneAppBar extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  const OneAppBar(this.title, {super.key, this.actions = const []});
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final phoneUpright = size.width < 700 && size.height >= 650;
    if (phoneUpright) return SliverAppBar.large(title: Text(title), actions: [...actions, const SizedBox(width: 8)]);
    return SliverAppBar(pinned: true, toolbarHeight: 60, title: Text(title), actions: [...actions, const SizedBox(width: 8)]);
  }
}

/// How many columns of cards fit: one on a phone, more on wide windows.
int columnsFor(double width, {double minCard = 400, int max = 4}) => (width / minCard).floor().clamp(1, max);

/// Lays cards of different heights out in [cols] columns (reading order goes down each column).
Widget masonry(List<Widget> items, int cols, {double gap = 12}) {
  if (cols <= 1 || items.length <= 1) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items);
  final columns = List.generate(cols, (_) => <Widget>[]);
  for (var i = 0; i < items.length; i++) {
    columns[i % cols].add(items[i]);
  }
  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    for (var c = 0; c < cols; c++) ...[
      if (c > 0) SizedBox(width: gap),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: columns[c])),
    ],
  ]);
}
