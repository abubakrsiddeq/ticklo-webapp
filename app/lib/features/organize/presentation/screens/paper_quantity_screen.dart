import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/print_repository.dart';
import 'package:ticklo/features/organize/domain/print_logic.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

/// PRT-02 "How many" (design 100) for a batch with the same design as an
/// earlier batch of the ticket: quantity, serial prefix and name, then
/// print.createBatch. The server checks the design and the places left.
class PaperQuantityScreen extends ConsumerStatefulWidget {
  const PaperQuantityScreen({
    super.key,
    required this.society,
    required this.event,
    required this.ticketTypeId,
    required this.sourceBatchId,
  });
  final String society;
  final String event;
  final String ticketTypeId;
  final String sourceBatchId;

  @override
  ConsumerState<PaperQuantityScreen> createState() => _PaperQuantityScreenState();
}

class _PaperQuantityScreenState extends ConsumerState<PaperQuantityScreen> {
  static const _presets = [50, 100, 200, 500];
  int? _preset = 100;
  final _custom = TextEditingController();
  final _prefix = TextEditingController();
  final _label = TextEditingController();
  bool _prefilled = false;
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  EventKey get _key => (society: widget.society, event: widget.event);

  @override
  void dispose() {
    _custom.dispose();
    _prefix.dispose();
    _label.dispose();
    super.dispose();
  }

  int? get _quantity => _preset ?? int.tryParse(_custom.text.trim());

  Future<void> _create(PaperData data, PaperType type, PrintBatch source) async {
    final q = _quantity;
    final prefix = _prefix.text.trim().toUpperCase();
    final max = type.remaining < maxBatchQuantity ? type.remaining : maxBatchQuantity;
    final e = <String, String>{
      if (q == null || q < 1) 'quantity': 'At least 1 ticket',
      if (q != null && q > max) 'quantity': 'At most $max tickets for this batch',
      if (!isValidPrefix(prefix)) 'prefix': '1 to 6 letters or numbers, e.g. QWL',
      if (_label.text.trim().length > 80) 'label': 'Up to 80 characters',
    };
    setState(() {
      _errors = e;
      _error = null;
    });
    if (e.isNotEmpty) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      final design = await ref.read(printRepositoryProvider).designOf(source.id);
      if (design == null) throw const ActionFailure('The design of that batch could not be read.');
      final res = await ref.read(orgActionsProvider).run('print.createBatch', [
        data.org.slug,
        {
          'eventId': data.event.id,
          'ticketTypeId': type.id,
          'quantity': q,
          'prefix': prefix,
          'label': _label.text.trim(),
          'design': design,
        },
      ]);
      final id = (res.data as Map?)?['batchId'] as String?;
      ref
        ..invalidate(paperDataProvider(_key))
        ..invalidate(eventHubProvider(_key));
      messenger.showSnackBar(SnackBar(content: Text('$q tickets created. Download the PDF to print them.')));
      if (!mounted) return;
      Navigator.of(context).pop();
      if (id != null) unawaited(router.push<void>(AppRoutes.orgEvent(widget.society, widget.event, 'print/$id')));
    } on ActionFailure catch (x) {
      setState(() {
        _error = x.message;
        _errors = x.fieldErrors;
      });
    } on Object catch (x) {
      setState(() => _error = actionError(x));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(paperDataProvider(_key));
    final data = async.value;
    final type = data?.types.where((t) => t.id == widget.ticketTypeId).firstOrNull;
    final source = data?.batches.where((b) => b.id == widget.sourceBatchId).firstOrNull;
    if (data == null || type == null || source == null) {
      return Scaffold(
        appBar: const TAppBar(title: 'How many', center: true),
        body: async.hasError || (data != null)
            ? MessageView(
                icon: Icons.error_outline,
                title: 'Could not load',
                body: async.hasError ? actionError(async.error!) : 'That ticket or batch is gone.',
              )
            : const SingleChildScrollView(
                padding: EdgeInsets.all(20),
                physics: NeverScrollableScrollPhysics(),
                child: SkeletonList(tall: true),
              ),
      );
    }
    if (!_prefilled) {
      _prefilled = true;
      _prefix.text = source.prefix;
    }
    final q = _quantity;
    final prefix = _prefix.text.trim().toUpperCase();
    final first = data.nextSerial;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Scaffold(
      appBar: TAppBar(title: 'How many', subtitle: type.name, center: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          TCard(
            child: Row(
              children: [
                Icon(Icons.confirmation_number_outlined, color: context.colors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${type.name} · ${formatPkr(type.pricePaisa, freeLabel: 'Free')}', style: context.text.titleSmall),
                      Text(
                        'Same design as Batch ${data.numberOf(source)} · ${type.remaining} can still print',
                        style: muted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Number of tickets to print', style: context.text.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final n in _presets)
                ChoiceChip(
                  label: Text('$n'),
                  selected: _preset == n,
                  onSelected: n <= type.remaining
                      ? (_) => setState(() {
                          _preset = n;
                          _custom.clear();
                        })
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 12),
          LabeledField(
            label: 'Or type a number',
            controller: _custom,
            hint: 'e.g. 150',
            keyboard: TextInputType.number,
            formatters: [FilteringTextInputFormatter.digitsOnly],
            error: _errors['quantity'],
            onChanged: (v) => setState(() => _preset = v.trim().isEmpty ? 100 : null),
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              initiallyExpanded: _errors.containsKey('prefix') || _errors.containsKey('label'),
              title: Text('More options (serial prefix & batch name)', style: context.text.titleSmall),
              children: [
                LabeledField(
                  label: 'Serial prefix',
                  controller: _prefix,
                  mono: true,
                  hint: 'QWL',
                  capitalization: TextCapitalization.characters,
                  helper: 'Printed before each number, e.g. ${prefix.isEmpty ? 'QWL' : prefix}-0001.',
                  error: _errors['prefix'],
                  onChanged: (_) => setState(() {}),
                ),
                LabeledField(
                  label: 'Batch name (optional)',
                  controller: _label,
                  hint: 'e.g. For hostel sellers',
                  error: _errors['label'],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (q != null && q > 0 && isValidPrefix(prefix))
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: context.tokens.surfaceLow, borderRadius: BorderRadius.circular(14)),
              child: Text(
                'Creates $q ${type.name} tickets numbered ${serialLabel(prefix, first)} to '
                '${serialLabel(prefix, first + q - 1)} with unique QR codes.',
                style: context.text.bodyMedium,
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : () => _create(data, type, source),
            child: Text(_busy ? 'Creating...' : 'Create batch'),
          ),
          const SizedBox(height: 10),
          Text(
            'Next: download the print-ready PDF (A4 or A3 sheets with cut marks, or press pages with 3 mm bleed) from the batch page.',
            style: muted,
          ),
        ],
      ),
    );
  }
}
