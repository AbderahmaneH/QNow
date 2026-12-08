import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models/models.dart';
import '../errors.dart';
import '../l10n/l10n.dart';
import '../theme/colors.dart';
import '../theme/theme.dart';
import '../theme/typography.dart';

// ---------------------------------------------------------------------------
// Surfaces
// ---------------------------------------------------------------------------

class QCard extends StatelessWidget {
  const QCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap, this.color});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(QRadius.card);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? QColors.surface,
        borderRadius: radius,
        border: Border.all(color: QColors.line),
        boxShadow: const [BoxShadow(color: Color(0x0A1F2326), blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Small spaced-out mono caption: "WAITING LIST".
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final upper = context.lang == 'ar' ? text : text.toUpperCase();
    return Row(
      children: [
        Expanded(child: Text(upper, style: QText.label)),
        ?trailing,
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------------------

enum QButtonVariant { primary, secondary, ghost, danger }

class QButton extends StatelessWidget {
  const QButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.variant = QButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.expand = true,
    this.height = 54,
  });

  const QButton.secondary(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
    this.height = 54,
  }) : variant = QButtonVariant.secondary;

  final String label;
  final VoidCallback? onPressed;
  final QButtonVariant variant;
  final IconData? icon;
  final bool loading;
  final bool expand;
  final double height;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (variant) {
      QButtonVariant.primary => (QColors.ink, QColors.onInk, Colors.transparent),
      QButtonVariant.secondary => (QColors.surface, QColors.ink, QColors.lineStrong),
      QButtonVariant.ghost => (Colors.transparent, QColors.ink, Colors.transparent),
      QButtonVariant.danger => (QColors.dangerBg, QColors.danger, Colors.transparent),
    };
    final enabled = onPressed != null && !loading;
    final child = loading
        ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: fg))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 19, color: fg), const SizedBox(width: 8)],
              Flexible(
                child: Text(
                  label,
                  style: QText.button.copyWith(color: fg),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: onPressed == null ? 0.45 : 1,
      child: SizedBox(
        width: expand ? double.infinity : null,
        height: height,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(QRadius.button),
            side: BorderSide(color: border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(QRadius.button),
            onTap: enabled
                ? () {
                    HapticFeedback.selectionClick();
                    onPressed!();
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact row action: dark "Serve", light "Next".
class PillButton extends StatelessWidget {
  const PillButton(this.label, {super.key, required this.onTap, this.dark = true, this.loading = false});
  final String label;
  final VoidCallback? onTap;
  final bool dark;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? QColors.onInk : QColors.ink;
    return Material(
      color: dark ? QColors.ink : QColors.track,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: loading || onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                onTap!();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: loading
              ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
              : Text(label, style: QText.button.copyWith(fontSize: 13.5, color: fg)),
        ),
      ),
    );
  }
}

/// The square logo button in the top corner (opens the account page).
class LogoButton extends StatelessWidget {
  const LogoButton({super.key, required this.onTap, this.badge = 0});
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: context.t('account'),
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: QColors.ink,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 4))],
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset('assets/images/qnow_logo.png', fit: BoxFit.cover),
            ),
            if (badge > 0)
              PositionedDirectional(
                top: -4,
                end: -4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  height: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: QColors.teal,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: QColors.canvas, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    badge > 9 ? '9+' : '$badge',
                    style: QText.caption.copyWith(color: QColors.onInk, fontWeight: FontWeight.w700, fontSize: 10.5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bits of information
// ---------------------------------------------------------------------------

/// "● Active"
class StatusPill extends StatelessWidget {
  const StatusPill(
    this.label, {
    super.key,
    this.background = QColors.activeBg,
    this.foreground = QColors.activeFg,
    this.dot = true,
  });

  const StatusPill.paused(this.label, {super.key})
    : background = QColors.pausedBg,
      foreground = QColors.pausedFg,
      dot = true;

  const StatusPill.called(this.label, {super.key})
    : background = QColors.calledBg,
      foreground = QColors.calledFg,
      dot = true;

  final String label;
  final Color background;
  final Color foreground;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(QRadius.pill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: foreground, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: QText.caption.copyWith(color: foreground, fontWeight: FontWeight.w600, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

/// "7 / waiting" tile.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label, this.highlight = false});
  final String value;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: highlight ? QColors.tealSoft : QColors.surfaceMuted,
        borderRadius: BorderRadius.circular(QRadius.tile),
        border: Border.all(color: highlight ? const Color(0xFFCDEDE8) : QColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: QText.number.copyWith(color: highlight ? QColors.tealDeep : QColors.ink)),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: QText.caption.copyWith(color: QColors.inkSoft),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar(this.category, {super.key, this.size = 40});
  final BusinessCategory category;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: category.palette.background, shape: BoxShape.circle),
      child: Icon(category.icon, size: size * 0.48, color: category.palette.foreground),
    );
  }
}

/// Numbered circle in the waiting list; the head of the line is teal.
class PlaceBadge extends StatelessWidget {
  const PlaceBadge(this.number, {super.key, this.highlight = false});
  final int number;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: highlight ? QColors.teal : QColors.surface,
        shape: BoxShape.circle,
        border: highlight ? null : Border.all(color: QColors.line, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        '$number',
        style: QText.bodyStrong.copyWith(fontSize: 14, color: highlight ? QColors.onInk : QColors.ink),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Navigation
// ---------------------------------------------------------------------------

/// The segmented control: "Available Queues | Joined Queues".
class PillTabs extends StatelessWidget {
  const PillTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.badges = const {},
  });
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final Map<int, int> badges;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: QColors.track, borderRadius: BorderRadius.circular(15)),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth / labels.length;
          return Stack(
            children: [
              AnimatedPositionedDirectional(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                start: w * index,
                top: 0,
                bottom: 0,
                width: w,
                child: Container(
                  decoration: BoxDecoration(
                    color: QColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2))],
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: Semantics(
                        selected: i == index,
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (i != index) HapticFeedback.selectionClick();
                            onChanged(i);
                          },
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 200),
                                    style: QText.bodyStrong.copyWith(
                                      fontSize: 14,
                                      color: i == index ? QColors.ink : QColors.inkSoft,
                                      fontWeight: i == index ? FontWeight.w600 : FontWeight.w500,
                                    ),
                                    child: Text(labels[i], overflow: TextOverflow.ellipsis),
                                  ),
                                ),
                                if ((badges[i] ?? 0) > 0) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: QColors.teal,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${badges[i]}',
                                      style: QText.caption.copyWith(
                                        color: QColors.onInk,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Screen title row: serif title on the start side, logo button on the end.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.onLogo, this.badge = 0, this.leading});
  final String title;
  final String? subtitle;
  final VoidCallback? onLogo;
  final int badge;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: QText.display, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: QText.secondary, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ],
            ),
          ),
          if (onLogo != null) LogoButton(onTap: onLogo!, badge: badge),
        ],
      ),
    );
  }
}

/// "QNow." with the italic teal "Now".
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 64});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'Q',
              style: QText.displayLarge.copyWith(fontSize: size, letterSpacing: -size * 0.03),
            ),
            TextSpan(
              text: 'Now.',
              style: TextStyle(
                fontFamily: QFonts.displayItalic,
                fontStyle: FontStyle.italic,
                fontSize: size,
                height: 1.1,
                color: QColors.teal,
                letterSpacing: -size * 0.03,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Français · English · العربية" card with the Arabic "طابوري" signature.
class LanguageStrip extends StatelessWidget {
  const LanguageStrip({super.key, required this.current, required this.onSelected});
  final String current;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return QCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final (i, code) in const ['fr', 'en', 'ar'].indexed) ...[
                  if (i > 0) Text('  ·  ', style: QText.secondary.copyWith(color: QColors.muted)),
                  GestureDetector(
                    onTap: () => onSelected(code),
                    child: Text(
                      L10n.languageNames[code]!,
                      style: QText.secondary.copyWith(
                        color: code == current ? QColors.ink : QColors.inkSoft,
                        fontWeight: code == current ? FontWeight.w600 : FontWeight.w400,
                        decoration: code == current ? TextDecoration.underline : null,
                        decorationColor: QColors.teal,
                        decorationThickness: 2,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            'طابوري',
            textDirection: TextDirection.rtl,
            style: QText.title.copyWith(fontFamily: QFonts.arabic, fontWeight: FontWeight.w500, fontSize: 20),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(color: QColors.surface, shape: BoxShape.circle),
            child: Icon(icon, size: 28, color: QColors.inkSoft),
          ),
          const SizedBox(height: 16),
          Text(title, style: QText.title, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, style: QText.secondary, textAlign: TextAlign.center),
          ],
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Inputs
// ---------------------------------------------------------------------------

/// Text field whose validator returns l10n keys.
class QTextField extends StatelessWidget {
  const QTextField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.obscure = false,
    this.autofillHints,
    this.prefixIcon,
    this.suffix,
    this.maxLines = 1,
    this.hint,
    this.onSubmitted,
    this.enabled = true,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final bool obscure;
  final Iterable<String>? autofillHints;
  final IconData? prefixIcon;
  final Widget? suffix;
  final int maxLines;
  final String? hint;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      obscureText: obscure,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      maxLines: maxLines,
      onFieldSubmitted: onSubmitted,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      style: QText.body,
      validator: validator == null
          ? null
          : (v) {
              final key = validator!(v);
              return key == null ? null : context.t(key);
            },
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20, color: QColors.inkSoft),
        suffixIcon: suffix,
      ),
    );
  }
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.newPassword = false,
    this.onSubmitted,
    this.textInputAction = TextInputAction.next,
  });
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final bool newPassword;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction textInputAction;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return QTextField(
      controller: widget.controller,
      label: widget.label,
      validator: widget.validator,
      obscure: _hidden,
      prefixIcon: Icons.lock_outline_rounded,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      autofillHints: [widget.newPassword ? AutofillHints.newPassword : AutofillHints.password],
      suffix: IconButton(
        tooltip: context.t(_hidden ? 'show_password' : 'hide_password'),
        icon: Icon(
          _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          size: 20,
          color: QColors.inkSoft,
        ),
        onPressed: () => setState(() => _hidden = !_hidden),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Feedback
// ---------------------------------------------------------------------------

void showToast(BuildContext context, String message, {IconData icon = Icons.check_circle_rounded, bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: error ? QColors.danger : QColors.ink,
        duration: Duration(milliseconds: error ? 4200 : 2600),
        content: Row(
          children: [
            Icon(error ? Icons.error_outline_rounded : icon, color: QColors.onInk, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

void showError(BuildContext context, Object error) {
  final e = AppException.from(error);
  showToast(context, context.t(e.l10nKey), error: true);
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      actions: [
        Row(
          children: [
            Expanded(child: QButton.secondary(ctx.t('cancel'), height: 48, onPressed: () => Navigator.pop(ctx, false))),
            const SizedBox(width: 10),
            Expanded(
              child: QButton(
                confirmLabel,
                height: 48,
                variant: destructive ? QButtonVariant.danger : QButtonVariant.primary,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return ok ?? false;
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.4)));
}
