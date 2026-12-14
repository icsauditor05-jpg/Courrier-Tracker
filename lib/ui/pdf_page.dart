import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../core/api.dart';
import 'widgets.dart';

/// Shows an invoice PDF (works on the PC and on the phone; the phone downloads it from the PC).
class PdfPage extends StatelessWidget {
  final DataSource ds;
  final int invoiceId;
  final String title;
  const PdfPage({super.key, required this.ds, required this.invoiceId, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: FutureBuilder<Uint8List>(
        future: ds.invoicePdf(invoiceId),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: EmptyState(Icons.error_outline_rounded, 'Could not open the invoice', subtitle: 'The PC may be off or not on the same Wi-Fi.'));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return PdfViewer.data(snap.data!, sourceName: 'invoice-$invoiceId.pdf');
        },
      ),
    );
  }
}
