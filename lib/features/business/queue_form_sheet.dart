import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/models.dart';

class QueueFormResult {
  const QueueFormResult(this.name, this.description, this.maxSize, this.minutes);
  final String name;
  final String? description;
  final int maxSize;
  final int minutes;
}

/// Create or edit a queue. Returns a [QueueFormResult] or null.
Future<QueueFormResult?> showQueueForm(BuildContext context, {ServiceQueue? queue}) {
  return showModalBottomSheet<QueueFormResult>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _QueueForm(queue: queue),
  );
}

class _QueueForm extends StatefulWidget {
  const _QueueForm({this.queue});
  final ServiceQueue? queue;

  @override
  State<_QueueForm> createState() => _QueueFormState();
}

class _QueueFormState extends State<_QueueForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.queue?.name);
  late final _description = TextEditingController(text: widget.queue?.description);
  late final _max = TextEditingController(text: '${widget.queue?.maxSize ?? 50}');
  late final _minutes = TextEditingController(text: '${widget.queue?.avgServiceMinutes ?? 5}');

  @override
  void dispose() {
    for (final c in [_name, _description, _max, _minutes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      QueueFormResult(
        _name.text.trim(),
        _description.text.trim(),
        int.parse(_max.text.trim()),
        int.parse(_minutes.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.t(widget.queue == null ? 'new_queue' : 'edit_queue'), style: QText.title),
                const SizedBox(height: 4),
                Text(context.t('queue_form_hint'), style: QText.secondary),
                const SizedBox(height: 18),
                QTextField(
                  controller: _name,
                  label: context.t('queue_name'),
                  hint: context.t('queue_name_hint'),
                  textCapitalization: TextCapitalization.sentences,
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (t.isEmpty) return 'v_required';
                    if (t.length < 2) return 'v_name_short';
                    if (t.length > 60) return 'v_too_long';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                QTextField(
                  controller: _description,
                  label: context.t('queue_description_optional'),
                  textCapitalization: TextCapitalization.sentences,
                  validator: (v) => (v ?? '').trim().length > 200 ? 'v_too_long' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: QTextField(
                        controller: _max,
                        label: context.t('max_people'),
                        keyboardType: TextInputType.number,
                        inputFormatters: digits,
                        validator: (v) => Validators.intInRange(v, 1, 500),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: QTextField(
                        controller: _minutes,
                        label: context.t('minutes_per_person'),
                        keyboardType: TextInputType.number,
                        inputFormatters: digits,
                        validator: (v) => Validators.intInRange(v, 1, 240),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(context.t('minutes_hint'), style: QText.caption),
                const SizedBox(height: 18),
                QButton(context.t(widget.queue == null ? 'create_queue' : 'save'), onPressed: _save),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
