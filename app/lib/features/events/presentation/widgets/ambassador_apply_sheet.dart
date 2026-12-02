import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/events/domain/ambassador_info.dart';

/// AMB-11 "Become an ambassador": what you get, a short message, apply.
Future<bool?> showAmbassadorApplySheet(BuildContext context, {required String eventId, required AmbassadorInfo info}) =>
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ApplySheet(eventId: eventId, info: info),
    );

class _ApplySheet extends ConsumerStatefulWidget {
  const _ApplySheet({required this.eventId, required this.info});
  final String eventId;
  final AmbassadorInfo info;

  @override
  ConsumerState<_ApplySheet> createState() => _ApplySheetState();
}

class _ApplySheetState extends ConsumerState<_ApplySheet> {
  final _message = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final text = _message.text.trim();
      await ref.read(eventPageRepositoryProvider).applyAmbassador(widget.eventId, text.isEmpty ? null : text);
      if (mounted) Navigator.pop(context, true);
    } on Object catch (e) {
      setState(() => _error = friendlyDbError(e, fallback: 'Could not send your application. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final perks = [
      ?widget.info.rewardLine,
      'Get your own link and code to share on WhatsApp',
      'See your rank and every ticket you bring, live',
    ];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Become an ambassador', style: context.text.headlineSmall),
            const SizedBox(height: 6),
            Text(
              'Bring your friends to this event. The society checks your application.',
              style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            for (final p in perks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_rounded, size: 18, color: context.colors.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(p, style: context.text.bodyMedium)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            const FieldLabel('Why you? (optional)'),
            TextField(
              controller: _message,
              maxLength: 500,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'e.g. I run my batch WhatsApp group of 200 students'),
            ),
            if (_error != null) ...[const SizedBox(height: 8), ErrorBox(message: _error!)],
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : _apply,
              child: _busy
                  ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Text('Apply'),
            ),
          ],
        ),
      ),
    );
  }
}
