import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/models.dart';
import 'widgets.dart';

bool get _isPhone => Platform.isAndroid || Platform.isIOS;

Future<void> openExternal(BuildContext context, Uri uri) async {
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) toast(context, 'Could not open ${uri.scheme} link');
  } catch (_) {
    if (context.mounted) toast(context, 'Could not open ${uri.scheme} link');
  }
}

/// Phone: opens the dialler. PC: copies the number (a PC cannot call).
Future<void> callPhone(BuildContext context, String phone) async {
  final p = phone.replaceAll(RegExp(r'[^\d+]'), '');
  if (p.isEmpty) return;
  if (_isPhone) {
    await openExternal(context, Uri(scheme: 'tel', path: p));
  } else {
    await Clipboard.setData(ClipboardData(text: phone.trim()));
    if (context.mounted) toast(context, 'Number copied: ${phone.trim()}');
  }
}

Future<void> emailTo(BuildContext context, String email) async {
  final e = email.trim();
  if (e.isEmpty) return;
  await openExternal(context, Uri(scheme: 'mailto', path: e));
}

Future<void> openWebsite(BuildContext context, String url) async {
  var u = url.trim();
  if (u.isEmpty) return;
  if (!u.startsWith('http')) u = 'https://$u';
  await openExternal(context, Uri.parse(u));
}

/// Opens the courier company's tracking page. If the saved link contains {no}, the tracking number is put there;
/// otherwise the number is copied so it can be pasted into the site.
Future<void> openTracking(BuildContext context, Carrier c, String trackingNo) async {
  var u = c.trackingUrl.trim().isNotEmpty ? c.trackingUrl.trim() : c.website.trim();
  if (u.isEmpty) {
    toast(context, 'No tracking website saved for ${c.name}. Add it in the Carriers tab.');
    return;
  }
  if (!u.startsWith('http')) u = 'https://$u';
  if (u.contains('{no}')) {
    u = u.replaceAll('{no}', Uri.encodeComponent(trackingNo));
  } else if (trackingNo.isNotEmpty) {
    await Clipboard.setData(ClipboardData(text: trackingNo));
    if (context.mounted) toast(context, 'Tracking number copied - paste it on the site');
  }
  if (context.mounted) await openExternal(context, Uri.parse(u));
}
