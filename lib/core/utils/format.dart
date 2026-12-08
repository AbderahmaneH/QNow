import 'package:flutter/widgets.dart';

import '../l10n/l10n.dart';

/// Wraps [s] in a Unicode first-strong isolate, so a Latin place name next to
/// an Arabic unit ("Bab Ezzouar · 390 م") keeps its order in right-to-left text.
String isolate(String s) => s.isEmpty ? s : '\u2068$s\u2069';

/// Joins parts with " · ", each isolated for mixed-direction text.
String joinDot(Iterable<String?> parts) =>
    parts.whereType<String>().where((p) => p.trim().isNotEmpty).map(isolate).join(' · ');

/// "650 m" / "2.4 km"
String formatDistance(BuildContext context, double? km) {
  if (km == null) return '';
  if (km < 1) return context.t('distance_m', {'n': (km * 1000 / 10).round() * 10});
  final value = km < 10 ? km.toStringAsFixed(1) : km.round().toString();
  return context.t('distance_km', {'n': value});
}

/// "~6 min" / "~1 h 20"
String formatMinutes(BuildContext context, int minutes) {
  if (minutes <= 0) return context.t('wait_none');
  if (minutes < 60) return context.t('wait_min', {'n': minutes});
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? context.t('wait_h', {'h': h}) : context.t('wait_h_min', {'h': h, 'm': m.toString().padLeft(2, '0')});
}

/// "just now" / "5 min ago" / "2 h ago" / "3 d ago"
String formatAgo(BuildContext context, DateTime time) {
  final d = DateTime.now().difference(time);
  if (d.inMinutes < 1) return context.t('ago_now');
  if (d.inHours < 1) return context.t('ago_min', {'n': d.inMinutes});
  if (d.inDays < 1) return context.t('ago_h', {'n': d.inHours});
  return context.t('ago_d', {'n': d.inDays});
}
