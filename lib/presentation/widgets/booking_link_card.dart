import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_config.dart';
import '../../core/l10n.dart';
import '../../data/models/business.dart';
import 'feedback.dart';

String bookingLink(Business business) {
  final base = AppConfig.publicBookingUrl.replaceAll(RegExp(r'/+$'), '');
  return '$base/${business.slug}';
}

/// The business's public booking link, ready to copy or share.
class BookingLinkCard extends StatelessWidget {
  const BookingLinkCard({super.key, required this.business});

  final Business business;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final link = bookingLink(business);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.yourBookingLink, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            SelectableText(
              link,
              textDirection: TextDirection.ltr,
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy, size: 18),
                  label: Text(l10n.copy),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: link));
                    if (context.mounted) showSnack(context, l10n.linkCopied);
                  },
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  icon: const Icon(Icons.share, size: 18),
                  label: Text(l10n.share),
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(text: l10n.shareMessage(business.name, link)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
