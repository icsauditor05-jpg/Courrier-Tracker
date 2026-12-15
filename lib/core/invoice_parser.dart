import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

import 'models.dart';

/// Result of reading one tax-invoice PDF.
class ParsedInvoice {
  bool ok = false;
  String rawText = ''; // kept only when the invoice could not be fully read, to help diagnose
  String sellerGstin = '', sellerName = '';
  String buyerName = '', buyerAddress = '', buyerGstin = '';
  String invoiceNo = '', invoiceDate = '', soNo = '', poNo = '', description = '';
  double? subTotal, total;
}

final RegExp _gstinRe = RegExp(r'\b\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[0-9A-Z]\b');
final RegExp _rightColumn =
    RegExp(r'\s+(Invoice\s*(No|Date)|SO\s*No|Payment\s*Condition|PO\s*NO)\b.*$', caseSensitive: false);
final RegExp _rightColumnStart = RegExp(r'^(Invoice\s*(No|Date)|SO\s*No|Payment\s*Condition|PO\s*NO)\b', caseSensitive: false);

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

/// Reads an ICS / Infinity style GST tax invoice from the text the PDF engine extracted.
/// Works from the text only (no glyph positions): tight glyph boxes made letter-spacing unreliable.
/// Pure function so it can be tested without a PDF.
ParsedInvoice parseInvoiceText(String text) {
  final out = ParsedInvoice();
  final lines = text.replaceAll('\r', '').split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  final joined = lines.join('\n');

  // ---- seller: title line, then name, then address..., then the seller GSTIN
  var ti = lines.indexWhere((l) => l.toLowerCase() == 'tax invoice');
  if (ti >= 0 && ti + 1 < lines.length) out.sellerName = lines[ti + 1];
  final gi = lines.indexWhere((l) => _gstinRe.hasMatch(l));
  if (gi >= 0 && gi > ti) {
    out.sellerGstin = _gstinRe.firstMatch(lines[gi])!.group(0)!;

    // ---- customer block: between the seller GSTIN and the table header "Sr."
    var end = lines.length;
    for (var i = gi + 1; i < lines.length; i++) {
      if (RegExp(r'^Sr\.?\s', caseSensitive: false).hasMatch(lines[i])) {
        end = i;
        break;
      }
    }
    final blk = <String>[];
    for (final raw in lines.sublist(gi + 1, end)) {
      final l = raw.replaceFirst(_rightColumn, '').trim(); // drop invoice no/date text that shares the line
      if (l.isEmpty || _rightColumnStart.hasMatch(l)) continue;
      blk.add(l);
    }
    final ai = blk.indexWhere((l) => RegExp(r'^Address\s*:', caseSensitive: false).hasMatch(l));
    final names = ai > 0 ? blk.sublist(0, ai) : (blk.isNotEmpty ? [blk.first] : <String>[]);
    final rest = ai >= 0 ? blk.sublist(ai) : (blk.length > 1 ? blk.sublist(1) : <String>[]);
    out.buyerName = names.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    final addr = <String>[];
    for (final l in rest) {
      final g = _gstinRe.firstMatch(l);
      if (g != null) {
        out.buyerGstin = g.group(0)!;
        break;
      }
      if (RegExp(r'^PAN\s*NO', caseSensitive: false).hasMatch(l)) break;
      final a = l.replaceFirst(RegExp(r'^\s*Address\s*:\s*', caseSensitive: false), '');
      if (a.isNotEmpty) addr.add(a);
    }
    out.buyerAddress = addr.join('\n');
  }

  // ---- invoice details
  out.invoiceNo = _grab(joined, r'Invoice\s*No');
  out.invoiceDate = _isoDate(_grab(joined, r'Invoice\s*Date'));
  out.soNo = _grab(joined, r'SO\s*No');
  out.poNo = _grab(joined, r'PO\s*No');
  out.subTotal = _num(RegExp(r'Sub\s*Total\s+([\d,]+(?:\.\d+)?)', caseSensitive: false).firstMatch(joined)?.group(1));
  out.total = _num(RegExp(r'^Total\s+([\d,]+(?:\.\d+)?)\s*$', caseSensitive: false, multiLine: true).firstMatch(joined)?.group(1));
  final d = RegExp(r'^1\s+(.+?)\s+\d{4,8}\s+', multiLine: true).firstMatch(joined);
  if (d != null) out.description = d.group(1)!.trim();

  // ---- fallbacks when the text came out in an unexpected shape
  final compact = joined.replaceAll(RegExp(r'\s+'), '');
  if (!kCompanies.any((c) => c.gstin == out.sellerGstin)) {
    for (final c in kCompanies) {
      if (compact.toUpperCase().contains(c.gstin)) {
        out.sellerGstin = c.gstin;
        break;
      }
    }
  }
  if (out.invoiceNo.isEmpty) {
    final m = RegExp(r'Invoice(?:No|Number|#)\.?[:\-]?([A-Za-z0-9/\-_.]+?)(?=Invoice|Date|Address|Payment|GSTIN|Sr\.|Phone|$)', caseSensitive: false)
        .firstMatch(compact);
    if (m != null) out.invoiceNo = m.group(1)!.trim();
  }
  if (out.invoiceDate.isEmpty) {
    final m = RegExp(r'InvoiceDate\.?:?(\d{2}[-/]\d{2}[-/]\d{4})', caseSensitive: false).firstMatch(compact);
    if (m != null) out.invoiceDate = _isoDate(m.group(1)!);
  }

  out.ok = out.invoiceNo.isNotEmpty || out.sellerGstin.isNotEmpty;
  if (!out.ok || out.invoiceNo.isEmpty || out.buyerName.isEmpty || !kCompanies.any((c) => c.gstin == out.sellerGstin)) {
    out.rawText = text.length > 6000 ? text.substring(0, 6000) : text;
  }
  return out;
}

/// Opens the PDF and reads the invoice. Never throws; check [ParsedInvoice.ok].
Future<ParsedInvoice> parseInvoice(Uint8List bytes) async {
  PdfDocument? doc;
  try {
    doc = await PdfDocument.openData(bytes, sourceName: 'invoice.pdf');
    final sb = StringBuffer();
    for (final page in doc.pages) {
      final t = await page.loadStructuredText();
      sb.writeln(t.fullText);
    }
    return parseInvoiceText(sb.toString());
  } catch (e) {
    return ParsedInvoice();
  } finally {
    try {
      await doc?.dispose();
    } catch (_) {}
  }
}
