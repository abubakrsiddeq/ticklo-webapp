import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/ambassadors_repository.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/domain/ambassador_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/ambassadors_screen.dart';
import 'package:ticklo/features/organize/presentation/widgets/ambassador_sheets.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';
import 'package:ticklo/features/organize/presentation/widgets/pkt_fields.dart';

/// AMB-06 Program settings (design 104): what ambassadors earn, the buyer
/// discount, when a ticket counts, the leaderboard, applications and up to 10
/// milestones. Saved with the website's saveReferralSettings.
class AmbassadorSettingsScreen extends StatelessWidget {
  const AmbassadorSettingsScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  Widget build(BuildContext context) => AmbassadorScaffold(
    society: society,
    event: event,
    title: 'Program settings',
    builder: (context, data, key) => _SettingsForm(key: ValueKey(data.event.id), data: data, eventKey: key),
  );
}

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({super.key, required this.data, required this.eventKey});
  final AmbassadorData data;
  final EventKey eventKey;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

String _valueInput(String type, int value) => switch (type) {
  'fixed' => rupeesInput(value),
  'percent' => '$value',
  _ => '',
};

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  late final ReferralSettings _s = widget.data.settings;
  late String _rewardType = _s.rewardType;
  late String _discountType = _s.discountType;
  late final _reward = TextEditingController(text: _valueInput(_s.rewardType, _s.rewardValue));
  late final _discount = TextEditingController(text: _valueInput(_s.discountType, _s.discountValue));
  late String _creditOn = _s.creditOn;
  late bool _leaderboard = _s.leaderboard;
  late bool _apps = _s.applicationsOpen;
  late List<ProgramMilestone> _milestones = [..._s.milestones]..sort((a, b) => a.tickets.compareTo(b.tickets));
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _reward.dispose();
    _discount.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String? _checkValue(String type, String raw) {
    if (type == 'none') return null;
    final v = raw.trim();
    if (type == 'percent') {
      final n = int.tryParse(v);
      return n == null || n < 1 || n > 100 ? 'Whole percent, 1 to 100' : null;
    }
    final n = double.tryParse(v);
    return n == null || n <= 0 ? 'Rupees' : null;
  }

  Future<void> _save() async {
    final e = <String, String>{
      'reward_value': ?_checkValue(_rewardType, _reward.text),
      'discount_value': ?_checkValue(_discountType, _discount.text),
    };
    setState(() {
      _errors = e;
      _error = e.isEmpty ? null : 'Please fix the highlighted fields.';
    });
    if (e.isNotEmpty) {
      unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut));
      return;
    }
    setState(() => _busy = true);
    try {
      await runAmbassadorAction(
        context,
        ref,
        widget.eventKey,
        'ambassadors.saveSettings',
        [widget.data.org.slug, widget.data.event.id, OrgActions.form],
        form: {
          'reward_type': _rewardType,
          'reward_value': _rewardType == 'none' ? '' : _reward.text.trim(),
          'discount_type': _discountType,
          'discount_value': _discountType == 'none' ? '' : _discount.text.trim(),
          'credit_on': _creditOn,
          if (_leaderboard) 'leaderboard': 'on',
          if (_apps) 'applications_open': 'on',
        },
        // Pairs by position, as the website reads them with form.getAll.
        repeated: [
          for (final m in _milestones) ('milestone_tickets', '${m.tickets}'),
          for (final m in _milestones) ('milestone_reward', m.reward),
        ],
        throwFailure: true,
      );
    } on ActionFailure catch (x) {
      setState(() {
        _error = x.message;
        _errors = x.fieldErrors;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editMilestone([int? index]) async {
    final m = await showFormSheet<ProgramMilestone>(
      context,
      _MilestoneSheet(initial: index == null ? null : _milestones[index]),
    );
    if (m == null) return;
    setState(() {
      final list = [..._milestones];
      if (index == null) {
        list.add(m);
      } else {
        list[index] = m;
      }
      _milestones = list..sort((a, b) => a.tickets.compareTo(b.tickets));
    });
  }

  Widget _section(String title, String sub, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: context.text.titleMedium),
          const SizedBox(height: 2),
          Text(sub, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final editable = widget.data.editable;
    return Column(
      children: [
        Expanded(
          child: AbsorbPointer(
            absorbing: !editable,
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                if (_error != null) ...[ErrorBox(message: _error!), const SizedBox(height: 14)],
                _section('Ambassador reward', 'Choose what ambassadors earn per counted ticket.', [
                  ChoiceRow<String>(
                    options: const [('none', 'None'), ('fixed', 'Rs / ticket'), ('percent', '% of money')],
                    value: _rewardType,
                    onChanged: (v) => setState(() => _rewardType = v),
                  ),
                  if (_rewardType != 'none') ...[
                    const SizedBox(height: 12),
                    LabeledField(
                      label: _rewardType == 'fixed' ? 'Reward per ticket (Rs)' : 'Percent of the money they bring',
                      controller: _reward,
                      hint: _rewardType == 'fixed' ? 'e.g. 100' : 'e.g. 10',
                      keyboard: const TextInputType.numberWithOptions(decimal: true),
                      error: _errors['reward_value'],
                    ),
                  ],
                ]),
                _section('Discount for buyers', 'Give students a reason to use an ambassador link.', [
                  ChoiceRow<String>(
                    options: const [('none', 'None'), ('fixed', 'Rs off'), ('percent', '% off')],
                    value: _discountType,
                    onChanged: (v) => setState(() => _discountType = v),
                  ),
                  if (_discountType != 'none') ...[
                    const SizedBox(height: 12),
                    LabeledField(
                      label: _discountType == 'fixed' ? 'Rupees off each ticket' : 'Percent off',
                      controller: _discount,
                      hint: _discountType == 'fixed' ? 'e.g. 100' : 'e.g. 10',
                      keyboard: const TextInputType.numberWithOptions(decimal: true),
                      error: _errors['discount_value'],
                    ),
                  ],
                ]),
                _section('When a ticket counts', 'This decides the numbers, the leaderboard and the reward.', [
                  for (final (value, title, sub) in const [
                    (
                      'approved',
                      'Payment approved',
                      'Counts as soon as you approve the payment or a paper ticket is sold',
                    ),
                    ('checked_in', 'Only when scanned at the gate', 'Best if rewards should follow real attendance'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TCard(
                        padding: const EdgeInsets.all(12),
                        onTap: () => setState(() => _creditOn = value),
                        borderColor: _creditOn == value ? context.colors.primary : null,
                        borderWidth: _creditOn == value ? 1.5 : 1,
                        child: Row(
                          children: [
                            Icon(
                              _creditOn == value ? Icons.radio_button_checked : Icons.radio_button_off,
                              color: _creditOn == value ? context.colors.primary : context.colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(title, style: context.text.titleSmall),
                                  Text(
                                    sub,
                                    style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ]),
                TCard(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: _leaderboard,
                        onChanged: (v) => setState(() => _leaderboard = v),
                        title: const Text('Leaderboard'),
                        subtitle: const Text('Ambassadors see the top 10 (short names) and their own rank'),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        value: _apps,
                        onChanged: (v) => setState(() => _apps = v),
                        title: const Text('Take applications'),
                        subtitle: const Text('Students can apply from the event page'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _section(
                  'Milestones',
                  '${_milestones.length} of ${ReferralSettings.maxMilestones} used. A bonus at a number of counted tickets.',
                  [
                    for (final (i, m) in _milestones.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TCard(
                          padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                          color: context.tokens.surfaceLow,
                          onTap: () => _editMilestone(i),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${m.tickets} tickets counted', style: context.text.titleSmall),
                                    Text(m.reward, style: context.text.bodySmall),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove',
                                icon: const Icon(Icons.close),
                                onPressed: () => setState(() => _milestones = [..._milestones]..removeAt(i)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (_errors['milestones'] != null)
                      Text(_errors['milestones']!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
                    if (_milestones.length < ReferralSettings.maxMilestones)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                          onPressed: () => _editMilestone(),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add'),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (editable)
          BottomActionBar(
            child: FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save settings')),
          ),
      ],
    );
  }
}

class _MilestoneSheet extends StatefulWidget {
  const _MilestoneSheet({this.initial});
  final ProgramMilestone? initial;

  @override
  State<_MilestoneSheet> createState() => _MilestoneSheetState();
}

class _MilestoneSheetState extends State<_MilestoneSheet> {
  late final _tickets = TextEditingController(text: widget.initial == null ? '' : '${widget.initial!.tickets}');
  late final _reward = TextEditingController(text: widget.initial?.reward ?? '');
  String? _ticketsError;
  String? _rewardError;

  @override
  void dispose() {
    _tickets.dispose();
    _reward.dispose();
    super.dispose();
  }

  void _done() {
    final n = int.tryParse(_tickets.text.trim());
    final r = _reward.text.trim();
    setState(() {
      _ticketsError = n == null || n < 1 || n > 999999 ? 'Enter the number of tickets' : null;
      _rewardError = r.isEmpty ? 'Write the reward' : null;
    });
    if (_ticketsError != null || _rewardError != null) return;
    Navigator.pop(context, (tickets: n!, reward: r.length > 80 ? r.substring(0, 80) : r));
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(widget.initial == null ? 'Add a milestone' : 'Edit milestone', style: context.text.titleLarge),
      const SizedBox(height: 12),
      LabeledField(
        label: 'Tickets counted',
        controller: _tickets,
        hint: 'e.g. 25',
        keyboard: TextInputType.number,
        error: _ticketsError,
      ),
      LabeledField(
        label: 'Reward',
        controller: _reward,
        hint: 'e.g. Rs 1,500 + free VIP pass',
        error: _rewardError,
      ),
      FilledButton(onPressed: _done, child: const Text('Done')),
    ],
  );
}
