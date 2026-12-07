import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';
import 'package:ticklo/features/booking/presentation/widgets/form_field_input.dart';
import 'package:ticklo/features/organize/domain/form_builder_logic.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

typedef _Scope = String; // 'member' or 'team'

/// ORG-04 / FES-15 form builder (design 84): the details asked on each ticket,
/// or a competition's questions per participant and per team. Returns the
/// edited form; the screen that opened it saves it with the rest.
class FormBuilderScreen extends StatefulWidget {
  const FormBuilderScreen({
    super.key,
    required this.title,
    required this.initial,
    required this.ticketMode,
    this.locked = false,
    this.solo = false,
    this.sources = const [],
  });

  final String title;
  final EditableForm initial;

  /// A ticket form (one list) rather than a competition form (participant + team).
  final bool ticketMode;

  /// Tickets are booked or teams registered: optional fields can be added, and
  /// fields renamed or hidden, but not deleted, retyped or made required.
  final bool locked;

  /// A competition of one person: the team questions are "asked once".
  final bool solo;

  /// Other competitions whose form can be copied.
  final List<({String label, EditableForm form})> sources;

  @override
  State<FormBuilderScreen> createState() => _FormBuilderScreenState();
}

class _FormBuilderScreenState extends State<FormBuilderScreen> {
  late EditableForm _form = widget.initial;
  late final Map<String, FormFieldDef> _saved = {
    for (final f in [...widget.initial.member, ...widget.initial.team]) f.id: f,
  };
  _Scope _addTo = 'member';
  String? _error;
  bool _changed = false;

  bool get _ticket => widget.ticketMode;
  int get _total => _form.member.length + _form.team.length;

  List<FormFieldDef> _list(_Scope s) => s == 'team' ? _form.team : _form.member;

  void _set(_Scope s, List<FormFieldDef> list) => setState(() {
    _form = s == 'team' ? _form.copyWith(team: list) : _form.copyWith(member: list);
    _changed = true;
    _error = null;
  });

  String _scopeLabel(_Scope s) => s == 'team' ? (widget.solo ? 'Asked once' : 'Per team') : 'Per participant';

  void _add(String type) {
    if (_total >= maxFields) {
      setState(() => _error = 'A form can have at most $maxFields fields.');
      return;
    }
    final scope = _ticket ? 'member' : _addTo;
    final f = FormFieldDef(
      id: newFieldId(),
      type: type,
      label: '',
      required: false,
      hidden: false,
      options: type == 'select' || type == 'multi' ? const ['Option 1'] : const [],
    );
    _set(scope, [..._list(scope), f]);
    _edit(scope, f.id, isNew: true);
  }

  void _addBack(FormFieldDef f) => _set('member', [..._form.member, f]);

  /// Built-in details the organizer deleted, to add back.
  List<FormFieldDef> get _missingBuiltins {
    final have = {for (final f in [..._form.member, ..._form.team]) f.id};
    final all = _ticket ? defaultTicketFields() : defaultMemberFields;
    return [
      for (final f in all)
        if (f.builtin && !have.contains(f.id)) f,
    ];
  }

  Future<void> _edit(_Scope scope, String id, {bool isNew = false}) async {
    var currentId = id;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) {
        final list = _list(scope);
        final i = list.indexWhere((f) => f.id == currentId);
        if (i < 0) return const SizedBox.shrink();
        final saved = widget.locked ? _saved[id] : null;
        return _FieldSheet(
          field: list[i],
          earlier: list.take(i).toList(),
          isName: !_ticket && scope == 'member' && id == 'name',
          existing: saved != null,
          canRequire: !widget.locked || (saved != null && saved.required && !saved.hidden),
          locked: widget.locked,
          canMoveUp: i > 0,
          canMoveDown: i < list.length - 1,
          onChanged: (next) {
            _set(scope, [
              for (final f in _list(scope)) f.id == currentId ? next : f,
            ]);
            currentId = next.id;
          },
          onMove: (d) {
            final l = _list(scope);
            _set(scope, moveField(l, l.indexWhere((f) => f.id == currentId), d));
          },
          onDelete: () => _set(scope, removeField(_list(scope), currentId)),
        );
      },
    );
    // A new question closed without a label is dropped.
    final f = _list(scope).where((x) => x.id == currentId).firstOrNull;
    if (isNew && f != null && f.label.trim().isEmpty) _set(scope, removeField(_list(scope), currentId));
  }

  Future<void> _templates() async {
    final picked = await showModalBottomSheet<EditableForm>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            Text('Start from a template', style: ctx.text.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'This replaces the questions below.',
              style: ctx.text.bodySmall?.copyWith(color: ctx.colors.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            if (_ticket)
              for (final (_, label, build) in ticketTemplates)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: Text(label),
                  onTap: () => Navigator.pop(ctx, EditableForm(member: build())),
                )
            else
              for (final (_, label, build) in formTemplates)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: Text(label),
                  onTap: () => Navigator.pop(ctx, build()),
                ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    setState(() {
      _form = picked;
      _changed = true;
      _error = null;
    });
  }

  Future<void> _copyFrom() async {
    final picked = await showModalBottomSheet<EditableForm>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            Text('Copy the form of', style: ctx.text.headlineSmall),
            const SizedBox(height: 8),
            for (final s in widget.sources)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.content_copy_outlined),
                title: Text(s.label),
                subtitle: Text('${s.form.member.length + s.form.team.length} questions'),
                onTap: () => Navigator.pop(ctx, copyForm(s.form)),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    setState(() {
      _form = picked;
      _changed = true;
      _error = null;
    });
  }

  void _preview() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _PreviewSheet(form: _form, ticket: _ticket, solo: widget.solo),
  );

  void _save() {
    final cleaned = EditableForm(
      member: [for (final f in _form.member) _cleanOptions(f)],
      team: [for (final f in _form.team) _cleanOptions(f)],
    );
    final problem = checkForm(cleaned, ticket: _ticket);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.of(context).pop(cleaned);
  }

  FormFieldDef _cleanOptions(FormFieldDef f) => f.type == 'select' || f.type == 'multi'
      ? f.copyWith(label: f.label.trim(), options: [for (final o in f.options) if (o.trim().isNotEmpty) o.trim()])
      : f.copyWith(label: f.label.trim());

  Future<bool> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('The questions you changed are not saved yet.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep editing')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Discard')),
        ],
      ),
    );
    return ok ?? false;
  }

  Widget _section(_Scope scope, String title, String hint) {
    final list = _list(scope);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.titleMedium),
        const SizedBox(height: 2),
        Text(hint, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: 10),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'No questions yet.',
              style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
            ),
          ),
        for (final f in list)
          _FieldCard(
            field: f,
            scope: _ticket ? null : _scopeLabel(scope),
            team: scope == 'team',
            condition: f.showIfField == null
                ? null
                : list.where((x) => x.id == f.showIfField).firstOrNull?.label,
            onTap: () => _edit(scope, f.id),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final missing = _missingBuiltins;
    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmDiscard()) nav.pop();
      },
      child: Scaffold(
        appBar: TAppBar(
          title: widget.title,
          center: true,
          actions: [
            FilledButton.tonal(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: _preview,
              child: const Text('Preview'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            if (!widget.locked)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: context.tokens.night,
                      foregroundColor: context.tokens.onNight,
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: _templates,
                    icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                    label: const Text('Use template'),
                  ),
                  if (widget.sources.isNotEmpty)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                      onPressed: _copyFrom,
                      icon: const Icon(Icons.content_copy_outlined, size: 18),
                      label: Text(_ticket ? 'Copy from another event' : 'Copy from a competition'),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            InfoBanner(
              tone: PillTone.warning,
              icon: widget.locked ? Icons.lock_outline : Icons.lock_open_outlined,
              title: widget.locked
                  ? (_ticket ? 'Tickets are sold' : 'People have registered')
                  : (_ticket ? 'Locks once someone books' : 'Locks once someone registers'),
              body: widget.locked
                  ? 'You can add optional questions, rename and hide questions, but not delete them, change their type or make them required.'
                  : null,
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[ErrorBox(message: _error!), const SizedBox(height: 12)],
            if (_ticket)
              _section(
                'member',
                'Asked for every ticket holder',
                'Built-in details stay hidden until you turn them on. Add your own questions too.',
              )
            else ...[
              _section(
                'member',
                widget.solo ? 'Asked from the participant' : 'Asked for every participant',
                'Name is always asked. Mobile, university, email and roll no come built in.',
              ),
              _section(
                'team',
                widget.solo ? 'Extra questions (asked once)' : 'Asked once per team',
                widget.solo ? 'e.g. how they heard about it.' : "e.g. project idea, GitHub link, coach's name.",
              ),
            ],
            _AddCard(
              scopes: _ticket ? null : [('member', 'Per participant'), ('team', _scopeLabel('team'))],
              scope: _addTo,
              onScope: (s) => setState(() => _addTo = s),
              onAdd: _add,
              missing: missing,
              onAddBack: _addBack,
            ),
            const SizedBox(height: 10),
            Text(
              '$_total/$maxFields questions',
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
          ],
        ),
        bottomNavigationBar: BottomActionBar(
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _save,
            child: const Text('Save form'),
          ),
        ),
      ),
    );
  }
}

/// One question as a card: scope, type, Required / Optional / Hidden, label, condition.
class _FieldCard extends StatelessWidget {
  const _FieldCard({
    required this.field,
    required this.scope,
    required this.team,
    required this.condition,
    required this.onTap,
  });

  final FormFieldDef field;
  final String? scope;
  final bool team;
  final String? condition;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = field;
    final t = context.tokens;
    final level = levelOf(f);
    final cond = f.showIfField == null
        ? null
        : 'Show only if: ${condition ?? 'an earlier question'} = ${switch (f.showIfEquals) {
            'yes' => 'Yes',
            'no' => 'No',
            final v => v ?? '',
          }}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: f.hidden ? t.surfaceLow : t.card,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: f.hidden ? context.colors.outlineVariant : t.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (scope != null) Pill(scope!, tone: team ? PillTone.info : PillTone.success, dense: true),
                          Pill(fieldTypeLabel(f.type).split(' (').first, dense: true),
                          if (f.builtin) const Pill('Built in', tone: PillTone.outline, dense: true),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      switch (level) {
                        'required' => 'Required',
                        'optional' => 'Optional',
                        _ => 'Hidden',
                      },
                      style: context.text.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: level == 'required' ? context.colors.primary : context.colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  f.label.isEmpty ? 'Untitled question' : f.label,
                  style: context.text.titleMedium?.copyWith(
                    color: f.hidden || f.label.isEmpty ? context.colors.onSurfaceVariant : null,
                  ),
                ),
                if (cond != null) ...[
                  const SizedBox(height: 4),
                  Text(cond, style: context.text.bodySmall?.copyWith(color: context.colors.primary)),
                ],
                if (looksSensitive(f.label, f.type)) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.shield_outlined, size: 14, color: t.warning),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Sensitive detail. Only ask if you really need it.',
                          style: context.text.bodySmall?.copyWith(color: t.warning),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "+ Add a question" with a chip for each type (and built-ins to add back).
class _AddCard extends StatelessWidget {
  const _AddCard({
    required this.scopes,
    required this.scope,
    required this.onScope,
    required this.onAdd,
    required this.missing,
    required this.onAddBack,
  });

  final List<(String, String)>? scopes;
  final String scope;
  final ValueChanged<String> onScope;
  final ValueChanged<String> onAdd;
  final List<FormFieldDef> missing;
  final ValueChanged<FormFieldDef> onAddBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('+ Add a question', style: context.text.titleSmall),
          if (scopes case final s?) ...[
            const SizedBox(height: 10),
            ChoiceRow<String>(options: s, value: scope, onChanged: onScope),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (type, label) in fieldTypes)
                ActionChip(
                  label: Text(label.split(' (').first),
                  onPressed: () => onAdd(type),
                ),
            ],
          ),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Add back', style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in missing)
                  ActionChip(
                    avatar: const Icon(Icons.undo, size: 16),
                    label: Text(f.label),
                    onPressed: () => onAddBack(f),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Edit one question. Every change is applied at once.
class _FieldSheet extends StatefulWidget {
  const _FieldSheet({
    required this.field,
    required this.earlier,
    required this.isName,
    required this.existing,
    required this.canRequire,
    required this.locked,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onChanged,
    required this.onMove,
    required this.onDelete,
  });

  final FormFieldDef field;
  final List<FormFieldDef> earlier;

  /// A competition always asks the full name.
  final bool isName;

  /// Saved before people registered (locked forms keep its type).
  final bool existing;
  final bool canRequire;
  final bool locked;
  final bool canMoveUp;
  final bool canMoveDown;
  final ValueChanged<FormFieldDef> onChanged;
  final ValueChanged<int> onMove;
  final VoidCallback onDelete;

  @override
  State<_FieldSheet> createState() => _FieldSheetState();
}

class _FieldSheetState extends State<_FieldSheet> {
  late FormFieldDef _f = widget.field;
  late final _label = TextEditingController(text: _f.label);
  late final _help = TextEditingController(text: _f.help ?? '');
  late final _options = TextEditingController(text: _f.options.join('\n'));
  late final _min = TextEditingController(text: _f.min?.toString() ?? '');
  late final _max = TextEditingController(text: _f.max?.toString() ?? '');

  @override
  void dispose() {
    for (final c in [_label, _help, _options, _min, _max]) {
      c.dispose();
    }
    super.dispose();
  }

  void _change(FormFieldDef next) {
    setState(() => _f = next);
    widget.onChanged(next);
  }

  void _type(String type) {
    final next = withType(_f, type, locked: widget.locked);
    _options.text = next.options.join('\n');
    _change(next);
  }

  @override
  Widget build(BuildContext context) {
    final f = _f;
    final sources = f.builtin ? const <FormFieldDef>[] : choiceSources(widget.earlier);
    final target = sources.where((x) => x.id == f.showIfField).firstOrNull;
    final hasRange = f.type == 'number' || f.type == 'short_text' || f.type == 'long_text';
    final isNumber = f.type == 'number';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Text(f.builtin ? 'Built-in detail' : 'Question', style: context.text.headlineSmall),
          const SizedBox(height: 14),
          LabeledField(
            label: 'Question',
            controller: _label,
            hint: 'e.g. GitHub link',
            capitalization: TextCapitalization.sentences,
            formatters: [LengthLimitingTextInputFormatter(120)],
            onChanged: (v) => _change(f.copyWith(label: v)),
          ),
          const _Label('Type'),
          DropdownButtonFormField<String>(
            initialValue: f.type,
            isExpanded: true,
            items: [for (final (k, label) in fieldTypes) DropdownMenuItem(value: k, child: Text(label))],
            onChanged: f.id == 'name' || widget.existing ? null : (v) => v == null ? null : _type(v),
          ),
          if (widget.existing)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'The type cannot change once people have answered.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 14),
          const _Label('Asked as'),
          ChoiceRow<String>(
            options: [
              if (widget.canRequire || widget.isName || levelOf(f) == 'required') ('required', 'Required'),
              if (!widget.isName) ('optional', 'Optional'),
              if (!widget.isName) ('off', 'Hidden'),
            ],
            value: levelOf(f),
            onChanged: (v) => _change(withLevel(f, v)),
          ),
          if (!widget.canRequire && !widget.isName)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'New questions stay optional once people have answered.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 14),
          LabeledField(
            label: 'Help text (optional)',
            controller: _help,
            hint: 'A short hint under the question',
            formatters: [LengthLimitingTextInputFormatter(300)],
            onChanged: (v) => _change(f.copyWith(help: v)),
          ),
          if (f.type == 'select' || f.type == 'multi')
            LabeledField(
              label: 'Options, one per line',
              controller: _options,
              maxLines: 5,
              hint: 'Option 1\nOption 2',
              onChanged: (v) => _change(
                f.copyWith(options: [for (final o in v.split('\n').take(20)) o.length > 100 ? o.substring(0, 100) : o]),
              ),
            ),
          if (hasRange)
            Row(
              children: [
                Expanded(
                  child: LabeledField(
                    label: isNumber ? 'Smallest' : 'Fewest letters',
                    controller: _min,
                    keyboard: TextInputType.number,
                    formatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (v) => _change(int.tryParse(v) == null ? f.copyWith(clearMin: true) : f.copyWith(min: int.parse(v))),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LabeledField(
                    label: isNumber ? 'Largest' : 'Most letters',
                    controller: _max,
                    keyboard: TextInputType.number,
                    formatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (v) => _change(int.tryParse(v) == null ? f.copyWith(clearMax: true) : f.copyWith(max: int.parse(v))),
                  ),
                ),
              ],
            ),
          if (sources.isNotEmpty) ...[
            const _Label('Show this question'),
            DropdownButtonFormField<String>(
              initialValue: target?.id ?? '',
              isExpanded: true,
              items: [
                const DropdownMenuItem(value: '', child: Text('Always')),
                for (final s in sources)
                  DropdownMenuItem(
                    value: s.id,
                    child: Text('Only if "${s.label.isEmpty ? 'untitled' : s.label}" is…', overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => _change(
                v == null || v.isEmpty ? f.copyWith(clearShowIf: true) : f.copyWith(showIfField: v, showIfEquals: ''),
              ),
            ),
            if (target != null) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: ValueKey(target.id),
                initialValue: conditionAnswers(target).contains(f.showIfEquals) ? f.showIfEquals : null,
                isExpanded: true,
                hint: const Text('Choose the answer'),
                items: [
                  for (final o in conditionAnswers(target))
                    DropdownMenuItem(
                      value: o,
                      child: Text(switch (o) {
                        'yes' => 'Yes',
                        'no' => 'No',
                        _ => o,
                      }),
                    ),
                ],
                onChanged: (v) => _change(f.copyWith(showIfEquals: v ?? '')),
              ),
            ],
            const SizedBox(height: 14),
          ],
          if (looksSensitive(f.label, f.type))
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: InfoBanner(
                tone: PillTone.warning,
                icon: Icons.shield_outlined,
                title: 'Sensitive detail',
                body: 'Only ask if you really need it. Only your team sees the answers.',
              ),
            ),
          Row(
            children: [
              IconButton.outlined(
                tooltip: 'Move up',
                onPressed: widget.canMoveUp
                    ? () {
                        widget.onMove(-1);
                        Navigator.pop(context);
                      }
                    : null,
                icon: const Icon(Icons.arrow_upward),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Move down',
                onPressed: widget.canMoveDown
                    ? () {
                        widget.onMove(1);
                        Navigator.pop(context);
                      }
                    : null,
                icon: const Icon(Icons.arrow_downward),
              ),
              const Spacer(),
              if (!widget.isName && !widget.existing)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: context.colors.error),
                  onPressed: () {
                    widget.onDelete();
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: context.text.titleSmall),
  );
}

/// The form as a buyer or team leader sees it.
class _PreviewSheet extends StatefulWidget {
  const _PreviewSheet({required this.form, required this.ticket, required this.solo});
  final EditableForm form;
  final bool ticket;
  final bool solo;

  @override
  State<_PreviewSheet> createState() => _PreviewSheetState();
}

class _PreviewSheetState extends State<_PreviewSheet> {
  final Answers _member = {};
  final Answers _team = {};

  List<Widget> _fields(List<FormFieldDef> fields, Answers answers) => [
    for (final f in fields)
      if (isShown(f, answers))
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: f.type == 'file'
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(f.required ? f.label : '${f.label} (optional)', style: context.text.titleSmall),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.upload_file_outlined),
                      label: const Text('Choose a PDF or image'),
                    ),
                  ],
                )
              : FormFieldInput(
                  field: f,
                  value: answers[f.id],
                  error: null,
                  onChanged: (v) => setState(() => v == null ? answers.remove(f.id) : answers[f.id] = v),
                ),
        ),
  ];

  @override
  Widget build(BuildContext context) {
    final member = _fields(widget.form.member, _member);
    final team = widget.ticket ? const <Widget>[] : _fields(widget.form.team, _team);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text('Preview', style: context.text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            widget.ticket ? 'What the buyer fills in for each ticket.' : 'What each team fills in.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          if (member.isEmpty && team.isEmpty)
            Text(
              widget.ticket ? 'Nothing is asked. The buyer only pays.' : 'Nothing is asked yet.',
              style: context.text.bodyMedium,
            ),
          if (member.isNotEmpty) ...[
            if (!widget.ticket)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(widget.solo ? 'About you' : 'Each participant', style: context.text.titleMedium),
              ),
            ...member,
          ],
          if (team.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10, top: 4),
              child: Text(widget.solo ? 'A few more details' : 'About your team', style: context.text.titleMedium),
            ),
            ...team,
          ],
        ],
      ),
    );
  }
}
