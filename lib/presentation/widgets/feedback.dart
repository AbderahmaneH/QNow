import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/common_widgets.dart';
import '../../core/errors.dart';
import '../../core/l10n.dart';

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? AppColors.error : null,
      behavior: SnackBarBehavior.floating,
    ));
}

void showError(BuildContext context, Object error) => showSnack(context, describeError(error, context.l10n), error: true);

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? body,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.keep)),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: AppColors.error) : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Loading / error / content for a page body.
class AsyncBody extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.child,
    this.hasData = false,
  });

  final bool loading;
  final Object? error;
  final VoidCallback onRetry;
  final Widget child;

  /// When data is already shown, a reload keeps it on screen.
  final bool hasData;

  @override
  Widget build(BuildContext context) {
    if (error != null && !hasData) {
      return AppStates.errorState(message: describeError(error!, context.l10n), onRetry: onRetry, context: context);
    }
    if (loading && !hasData) {
      return AppStates.loadingState(message: context.l10n.loading, context: context);
    }
    return child;
  }
}

/// A titled group of settings or details.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.children, this.padding});

  final String? title;
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: padding ?? const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 4),
                child: Text(title!, style: Theme.of(context).textTheme.titleSmall),
              ),
            ...children,
          ],
        ),
      ),
    );
  }
}
