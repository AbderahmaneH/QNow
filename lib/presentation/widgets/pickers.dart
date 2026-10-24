import 'package:flutter/material.dart';

import '../../core/clock.dart';
import '../../core/countries.dart';
import '../../core/l10n.dart';

/// Searchable list of every IANA timezone ("Africa/Algiers").
Future<String?> pickTimezone(BuildContext context, String current) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _TimezoneSheet(current: current),
  );
}

class _TimezoneSheet extends StatefulWidget {
  const _TimezoneSheet({required this.current});

  final String current;

  @override
  State<_TimezoneSheet> createState() => _TimezoneSheetState();
}

class _TimezoneSheetState extends State<_TimezoneSheet> {
  final _all = BusinessClock.allTimezones;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final matches = _all.where((z) => z.toLowerCase().contains(_query.toLowerCase())).toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                autofocus: true,
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.l10n.search),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: matches.length,
                itemBuilder: (context, i) => ListTile(
                  title: Text(matches[i].replaceAll('_', ' '), textDirection: TextDirection.ltr),
                  trailing: matches[i] == widget.current ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, matches[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CountryDropdown extends StatelessWidget {
  const CountryDropdown({super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<CountryInfo> onChanged;

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final known = countryByCode(value) != null;
    return DropdownButtonFormField<String>(
      initialValue: known ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: context.l10n.country),
      items: [
        for (final c in countries) DropdownMenuItem(value: c.code, child: Text(c.name(lang))),
      ],
      onChanged: (code) {
        final c = countryByCode(code);
        if (c != null) onChanged(c);
      },
    );
  }
}

class CurrencyDropdown extends StatelessWidget {
  const CurrencyDropdown({super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = {...currencies, value}.toList();
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(labelText: context.l10n.currency),
      items: [for (final c in options) DropdownMenuItem(value: c, child: Text(c))],
      onChanged: (v) => v == null ? null : onChanged(v),
    );
  }
}

class LanguageDropdown extends StatelessWidget {
  const LanguageDropdown({super.key, required this.label, required this.value, required this.onChanged, this.allowNone = false});

  static const names = {'en': 'English', 'fr': 'Français', 'ar': 'العربية'};

  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;

  /// Adds a "business default" option (null).
  final bool allowNone;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String?>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [
        if (allowNone) DropdownMenuItem(value: null, child: Text(context.l10n.businessDefault)),
        for (final e in names.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: onChanged,
    );
  }
}
