import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

/// Result of reading one tax-invoice PDF.
class ParsedInvoice {
  bool ok = false;
  String sellerGstin = '', sellerName = '';
  String buyerName = '', buyerAddress = '', buyerGstin = '';
  String invoiceNo = '', invoiceDate = '', soNo = '', poNo = '', description = '';
  double? subTotal, total;
}

final RegExp _gstinRe = RegExp(r'\b\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[0-9A-Z]\b');

class _Ch {
  final String c;
  final double left, right, h, size; // h = vertical position, larger = higher on the page
  _Ch(this.c, this.left, this.right, this.h, this.size);
}

class _Line {
  final double h;
  final List<_Ch> chars;
  final String text;
  _Line(this.h, this.chars, this.text);
  String get compact => chars.map((e) => e.c).join();
}

/// Rebuild reading-order text lines from character positions (same idea as a human reading the page).
List<_Line> _linesOf(List<_Ch> chars) {
  final sorted = [...chars]..sort((a, b) => b.h.compareTo(a.h));
  final groups = <List<_Ch>>[];
  final means = <double>[];
  for (final ch in sorted) {
    if (groups.isNotEmpty && (means.last - ch.h).abs() <= (ch.size <= 0 ? 4 : ch.size * 0.5)) {
      final g = groups.last;
      g.add(ch);
      means[means.length - 1] = (means.last * (g.length - 1) + ch.h) / g.length;
    } else {
      groups.add([ch]);
      means.add(ch.h);
    }
  }
  final out = <_Line>[];
  for (var gi = 0; gi < groups.length; gi++) {
    final g = groups[gi]..sort((a, b) => a.left.compareTo(b.left));
    final sb = StringBuffer();
    _Ch? prev;
    for (final ch in g) {
      if (prev != null && ch.left - prev.right > 0.18 * (ch.size <= 0 ? 8 : ch.size)) sb.write(' ');
      sb.write(ch.c);
      prev = ch;
    }
    out.add(_Line(means[gi], g, sb.toString()));
  }
  return out;
}

double? _num(String? s) => s == null ? null : double.tryParse(s.replaceAll(',', '').trim());

String _isoDate(String s) {
  final m = RegExp(r'(\d{2})[-/](\d{2})[-/](\d{4})').firstMatch(s);
  if (m == null) return '';
  return '${m.group(3)}-${m.group(2)}-${m.group(1)}';
}

String _grab(String text, String label) {
  final m = RegExp('$label\\s*\\.?\\s*:\\s*([^\\n]+?)\\s*(?:\\n|\$)', caseSensitive: false).firstMatch(text);
  return m == null ? '' : m.group(1)!.trim();
}

/// Reads an ICS / Infinity style GST tax invoice. Never throws; check [ParsedInvoice.ok].
Future<ParsedInvoice> parseInvoice(Uint8List bytes) async {
  final out = ParsedInvoice();
  PdfDocument? doc;
  try {
    doc = await PdfDocument.openData(bytes, sourceName: 'invoice.pdf');
    if (doc.pages.isEmpty) return out;

    final pageTexts = <String>[];
    final firstChars = <_Ch>[];
    for (var p = 0; p < doc.pages.length; p++) {
      final t = await doc.pages[p].loadStructuredText();
      final full = t.fullText;
      pageTexts.add(full);
      if (p == 0 && t.charRects.length == full.length) {
        // y axis direction is detected from the page itself: "Tax Invoice" title sits above "Declaration".
        double? yTitle, yDecl;
        final iT = full.indexOf('Tax Invoice');
        final iD = full.indexOf('Declaration');
        if (iT >= 0) yTitle = (t.charRects[iT].top + t.charRects[iT].bottom) / 2;
        if (iD >= 0) yDecl = (t.charRects[iD].top + t.charRects[iD].bottom) / 2;
        final up = (yTitle == null || yDecl == null) ? true : yTitle > yDecl;
        for (var i = 0; i < full.length; i++) {
          final c = full[i];
          if (c.trim().isEmpty) continue;
          final r = t.charRects[i];
          final yc = (r.top + r.bottom) / 2;
          final size = (r.top - r.bottom).abs();
          final l = r.left < r.right ? r.left : r.right;
          final rr = r.left < r.right ? r.right : r.left;
          firstChars.add(_Ch(c, l, rr, up ? yc : -yc, size));
        }
      }
    }

    List<String> lines;
    List<_Line> geo = [];
    if (firstChars.isNotEmpty) {
      geo = _linesOf(firstChars);
      lines = geo.map((e) => e.text).toList();
    } else {
      lines = pageTexts.first.replaceAll('\r', '').split('\n');
    }
    final allText = [
      lines.join('\n'),
      for (var p = 1; p < pageTexts.length; p++) pageTexts[p],
    ].join('\n');

    // GSTINs: first is the seller
    final gstins = <String>[];
    for (final m in _gstinRe.allMatches(allText)) {
      final g = m.group(0)!;
      if (!gstins.contains(g)) gstins.add(g);
    }
    if (gstins.isNotEmpty) out.sellerGstin = gstins.first;

    // seller name: line after the "Tax Invoice" title
    for (var i = 0; i < lines.length - 1; i++) {
      if (lines[i].trim().toLowerCase() == 'tax invoice') {
        out.sellerName = lines[i + 1].trim();
        break;
      }
    }

    // customer block
    List<String> block = [];
    if (geo.isNotEmpty) {
      final gIdx = geo.indexWhere((l) => l.text.toUpperCase().contains('GSTIN'));
      final srIdx = geo.indexWhere((l) => l.text.trimLeft().startsWith('Sr.'));
      final invIdx = geo.indexWhere((l) => RegExp(r'Invoice\s*No\.?\s*:', caseSensitive: false).hasMatch(l.text));
      if (gIdx >= 0 && srIdx > gIdx && invIdx >= 0) {
        final inv = geo[invIdx];
        final k = inv.compact.toLowerCase().indexOf('invoiceno');
        final limit = (k >= 0 ? inv.chars[k].left : inv.chars.first.left) - 4;
        final top = geo[gIdx].h - 2;
        final bottom = geo[srIdx].h + 2;
        final region = firstChars.where((c) => c.h < top && c.h > bottom && (c.left + c.right) / 2 < limit).toList();
        block = _linesOf(region).map((e) => e.text.trim()).where((e) => e.isNotEmpty).toList();
      }
    }
    if (block.isEmpty) {
      // fallback: lines between the first and second GSTIN lines
      final idx = <int>[];
      for (var i = 0; i < lines.length; i++) {
        if (_gstinRe.hasMatch(lines[i])) idx.add(i);
      }
      if (idx.length >= 2) block = lines.sublist(idx[0] + 1, idx[1] + 1).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    }
    if (block.isNotEmpty) {
      var name = block.first;
      final addr = <String>[];
      for (final l in block.skip(1)) {
        final g = _gstinRe.firstMatch(l);
        if (g != null) {
          out.buyerGstin = g.group(0)!;
          continue;
        }
        addr.add(l.replaceFirst(RegExp(r'^\s*Address\s*:\s*', caseSensitive: false), ''));
      }
      if (RegExp(r'^\s*Address\s*:', caseSensitive: false).hasMatch(name)) {
        addr.insert(0, name.replaceFirst(RegExp(r'^\s*Address\s*:\s*', caseSensitive: false), ''));
        name = '';
      }
      out.buyerName = name;
      out.buyerAddress = addr.where((e) => e.isNotEmpty).join('\n');
    }
    if (out.buyerGstin.isEmpty && gstins.length > 1) out.buyerGstin = gstins[1];

    out.invoiceNo = _grab(allText, r'Invoice\s*No');
    out.invoiceDate = _isoDate(_grab(allText, r'Invoice\s*Date'));
    out.soNo = _grab(allText, r'SO\s*No');
    out.poNo = _grab(allText, r'PO\s*No');
    out.subTotal = _num(RegExp(r'Sub\s*Total\s+([\d,]+(?:\.\d+)?)', caseSensitive: false).firstMatch(allText)?.group(1));
    out.total = _num(RegExp(r'^\s*Total\s+([\d,]+(?:\.\d+)?)\s*$', caseSensitive: false, multiLine: true).firstMatch(allText)?.group(1));
    final d = RegExp(r'^\s*1\s+(.+?)\s+\d{4,8}\s+', multiLine: true).firstMatch(allText);
    if (d != null) out.description = d.group(1)!.trim();

    out.ok = out.invoiceNo.isNotEmpty || out.sellerGstin.isNotEmpty;
  } catch (_) {
    // unreadable / not an invoice: caller shows "fill by hand"
  } finally {
    try {
      await doc?.dispose();
    } catch (_) {}
  }
  return out;
}
