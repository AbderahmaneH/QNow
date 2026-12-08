import 'package:flutter/material.dart';

import '../../core/theme/colors.dart';

enum BusinessCategory {
  pharmacy('pharmacy', Icons.medication_rounded, CategoryPalette(Color(0xFFFDE9EC), Color(0xFFDC4F69))),
  postOffice('post_office', Icons.mail_rounded, CategoryPalette(Color(0xFFEEEBF8), Color(0xFF6656C2))),
  bank('bank', Icons.account_balance_rounded, CategoryPalette(Color(0xFFE6F0FB), Color(0xFF3A6FC0))),
  clinic('clinic', Icons.local_hospital_rounded, CategoryPalette(Color(0xFFE4F6F3), Color(0xFF1F8A80))),
  barber('barber', Icons.content_cut_rounded, CategoryPalette(Color(0xFFFDF0E2), Color(0xFFC27427))),
  government('government', Icons.gavel_rounded, CategoryPalette(Color(0xFFECEFF3), Color(0xFF4A5A6A))),
  telecom('telecom', Icons.cell_tower_rounded, CategoryPalette(Color(0xFFE6F4FA), Color(0xFF2B86B5))),
  restaurant('restaurant', Icons.restaurant_rounded, CategoryPalette(Color(0xFFFDEDE4), Color(0xFFD0612C))),
  retail('retail', Icons.shopping_bag_rounded, CategoryPalette(Color(0xFFF3ECFA), Color(0xFF8A57C2))),
  other('other', Icons.storefront_rounded, CategoryPalette(Color(0xFFEFF1F2), Color(0xFF5E646A)));

  const BusinessCategory(this.dbValue, this.icon, this.palette);

  final String dbValue;
  final IconData icon;
  final CategoryPalette palette;

  String get l10nKey => 'cat_$dbValue';

  static BusinessCategory parse(Object? value) =>
      values.firstWhere((c) => c.dbValue == value, orElse: () => BusinessCategory.other);
}
