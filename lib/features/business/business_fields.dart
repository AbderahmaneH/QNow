import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/models.dart';
import '../location/map_picker_page.dart';

/// Business name, category, phone and location. Writes into [draft] as the user types.
class BusinessFields extends StatefulWidget {
  const BusinessFields({super.key, required this.draft});
  final BusinessDraft draft;

  @override
  State<BusinessFields> createState() => _BusinessFieldsState();
}

class _BusinessFieldsState extends State<BusinessFields> {
  late final _name = TextEditingController(text: widget.draft.name);
  late final _phone = TextEditingController(text: widget.draft.phone ?? '');
  late final _address = TextEditingController(text: widget.draft.address ?? '');
  late final _area = TextEditingController(text: widget.draft.area ?? '');
  late final _city = TextEditingController(text: widget.draft.city ?? '');
  late final _wilaya = TextEditingController(text: widget.draft.wilaya ?? '');
  late final _landmark = TextEditingController(text: widget.draft.landmark ?? '');

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    _name.addListener(() => d.name = _name.text);
    _phone.addListener(() => d.phone = _phone.text);
    _address.addListener(() => d.address = _address.text);
    _area.addListener(() => d.area = _area.text);
    _city.addListener(() => d.city = _city.text);
    _wilaya.addListener(() => d.wilaya = _wilaya.text);
    _landmark.addListener(() => d.landmark = _landmark.text);
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _area, _city, _wilaya, _landmark]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => MapPickerPage(initialLat: widget.draft.latitude, initialLng: widget.draft.longitude),
      ),
    );
    if (picked == null) return;
    setState(() {
      widget.draft
        ..latitude = picked.lat
        ..longitude = picked.lng;
      final a = picked.address;
      if (a != null) {
        if (a.address != null) _address.text = a.address!;
        if (a.area != null) _area.text = a.area!;
        if (a.city != null) _city.text = a.city!;
        if (a.wilaya != null) _wilaya.text = a.wilaya!;
        widget.draft.postalCode = a.postalCode;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QTextField(
          controller: _name,
          label: context.t('business_name'),
          prefixIcon: Icons.storefront_outlined,
          validator: Validators.name,
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 18),
        Text(context.t('category'), style: QText.secondary),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in BusinessCategory.values)
              _CategoryChip(category: c, selected: d.category == c, onTap: () => setState(() => d.category = c)),
          ],
        ),
        const SizedBox(height: 18),
        QTextField(
          controller: _phone,
          label: context.t('business_phone_optional'),
          prefixIcon: Icons.call_outlined,
          keyboardType: TextInputType.phone,
          validator: (v) => Validators.phone(v),
        ),
        const SizedBox(height: 22),
        SectionLabel(context.t('location')),
        const SizedBox(height: 10),
        _LocationCard(hasLocation: d.latitude != null, onTap: _pick),
        const SizedBox(height: 14),
        QTextField(controller: _address, label: context.t('street_address'), prefixIcon: Icons.signpost_outlined),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: QTextField(controller: _area, label: context.t('area')),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: QTextField(controller: _city, label: context.t('city')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: QTextField(controller: _wilaya, label: context.t('wilaya')),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: QTextField(controller: _landmark, label: context.t('landmark')),
            ),
          ],
        ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category, required this.selected, required this.onTap});
  final BusinessCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? QColors.ink : QColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? QColors.ink : QColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(8, 7, 12, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(category.icon, size: 17, color: selected ? QColors.onInk : category.palette.foreground),
              const SizedBox(width: 6),
              Text(
                context.t(category.l10nKey),
                style: QText.secondary.copyWith(
                  color: selected ? QColors.onInk : QColors.ink,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.hasLocation, required this.onTap});
  final bool hasLocation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return QCard(
      color: hasLocation ? QColors.tealSoft : QColors.surface,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: hasLocation ? QColors.teal : QColors.track,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              hasLocation ? Icons.check_rounded : Icons.map_outlined,
              color: hasLocation ? QColors.onInk : QColors.ink,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t(hasLocation ? 'location_set' : 'location_set_cta'), style: QText.bodyStrong),
                Text(context.t(hasLocation ? 'location_change' : 'location_why'), style: QText.secondary),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: QColors.inkSoft),
        ],
      ),
    );
  }
}
