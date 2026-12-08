import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

/// Runs a website admin action (D-133 bridge; each checks is_admin itself),
/// shows its message and reloads [refresh].
Future<bool> runAdminAction(
  BuildContext context,
  WidgetRef ref,
  String name,
  List<Object?> args, {
  List<ProviderOrFamily> refresh = const [],
  bool throwFailure = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final res = await ref.read(orgActionsProvider).run(name, args);
    if (res.message != null) messenger.showSnackBar(SnackBar(content: Text(res.message!)));
    for (final p in refresh) {
      ref.invalidate(p);
    }
    return true;
  } on ActionFailure catch (e) {
    if (throwFailure) rethrow;
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  } on Object catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(actionError(e))));
    return false;
  }
}

Future<bool> adminConfirm(
  BuildContext context, {
  required String title,
  required String body,
  required String yes,
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
          TextButton(
            style: danger ? TextButton.styleFrom(foregroundColor: ctx.tokens.danger) : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ==
    true;

Future<T?> showAdminSheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (ctx) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
    child: SafeArea(
      child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), child: child),
    ),
  ),
);

/// What a reason sheet sends: the reason, the checkbox and the typed word.
typedef ReasonInput = ({String reason, bool checked, String confirm});

/// The website's ReasonDialog: a reason (kept in the audit log, often emailed),
/// an optional checkbox and an optional word to type (DELETE or a name).
class ReasonSheet extends ConsumerStatefulWidget {
  const ReasonSheet({
    super.key,
    required this.title,
    required this.body,
    required this.submitLabel,
    required this.onSubmit,
    this.reasonLabel = 'Reason',
    this.hint,
    this.placeholder,
    this.checkboxLabel,
    this.confirmWord,
    this.confirmLabel,
    this.destructive = false,
    this.minReason = 3,
  });

  final String title;
  final String body;
  final String submitLabel;

  /// Runs the action; throws [ActionFailure] to show the website's error.
  final Future<void> Function(ReasonInput v) onSubmit;
  final String reasonLabel;
  final String? hint;
  final String? placeholder;
  final String? checkboxLabel;
  final String? confirmWord;
  final String? confirmLabel;
  final bool destructive;
  final int minReason;

  @override
  ConsumerState<ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends ConsumerState<ReasonSheet> {
  final _reason = TextEditingController();
  final _confirm = TextEditingController();
  bool _checked = false;
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _confirmed {
    final w = widget.confirmWord;
    if (w == null) return true;
    final typed = _confirm.text.trim();
    return w == 'DELETE' ? typed.toUpperCase() == w : typed == w.trim();
  }

  Future<void> _submit() async {
    final r = _reason.text.trim();
    setState(() {
      _errors = {
        if (r.length < widget.minReason) 'reason': 'Give a reason',
        if (r.length > 1000) 'reason': 'Keep it under 1000 characters',
        if (!_confirmed) 'confirm': widget.confirmWord == 'DELETE' ? 'Type DELETE' : 'Type the name exactly',
      };
      _error = null;
    });
    if (_errors.isNotEmpty) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      await widget.onSubmit((reason: r, checked: _checked, confirm: _confirm.text.trim()));
      nav.pop(true);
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
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: context.text.titleLarge),
        const SizedBox(height: 6),
        Text(widget.body, style: context.text.bodyMedium),
        const SizedBox(height: 14),
        if (_error != null) ...[
          Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          const SizedBox(height: 8),
        ],
        LabeledField(
          label: widget.reasonLabel,
          controller: _reason,
          hint: widget.placeholder,
          helper: widget.hint ?? 'Saved in the audit log.',
          maxLines: 3,
          error: _errors['reason'],
          capitalization: TextCapitalization.sentences,
        ),
        if (widget.checkboxLabel != null)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _checked,
            onChanged: (v) => setState(() => _checked = v ?? false),
            title: Text(widget.checkboxLabel!, style: context.text.bodyMedium),
          ),
        if (widget.confirmWord != null) ...[
          Text(widget.confirmLabel ?? 'Type ${widget.confirmWord} to confirm', style: muted),
          const SizedBox(height: 6),
          TextField(
            controller: _confirm,
            decoration: InputDecoration(hintText: widget.confirmWord, errorText: _errors['confirm']),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
        ],
        FilledButton(
          style: widget.destructive ? FilledButton.styleFrom(backgroundColor: context.tokens.danger) : null,
          onPressed: _busy || !_confirmed ? null : _submit,
          child: Text(_busy ? 'Working...' : widget.submitLabel),
        ),
      ],
    );
  }
}

/// Opens a [ReasonSheet] that runs [action] with the admin bridge.
Future<bool> askReason(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required String body,
  required String submitLabel,
  required String action,
  required List<Object?> Function(ReasonInput v) args,
  List<ProviderOrFamily> refresh = const [],
  String reasonLabel = 'Reason',
  String? hint,
  String? placeholder,
  String? checkboxLabel,
  String? confirmWord,
  String? confirmLabel,
  bool destructive = false,
}) async =>
    await showAdminSheet<bool>(
      context,
      ReasonSheet(
        title: title,
        body: body,
        submitLabel: submitLabel,
        reasonLabel: reasonLabel,
        hint: hint,
        placeholder: placeholder,
        checkboxLabel: checkboxLabel,
        confirmWord: confirmWord,
        confirmLabel: confirmLabel,
        destructive: destructive,
        onSubmit: (v) async {
          await runAdminAction(context, ref, action, args(v), refresh: refresh, throwFailure: true);
        },
      ),
    ) ==
    true;

/// Shows [builder] only to TickLO admins (profiles.is_admin). The website
/// checks again on every action; this only hides the screens.
class AdminGate extends ConsumerWidget {
  const AdminGate({super.key, required this.title, required this.builder});
  final String title;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    if (profile.value?.isAdmin == true) return builder(context);
    return Scaffold(
      appBar: TAppBar(title: title, center: true),
      body: profile.isLoading
          ? const SingleChildScrollView(
              padding: EdgeInsets.all(20),
              physics: NeverScrollableScrollPhysics(),
              child: SkeletonList(tall: true),
            )
          : MessageView(
              icon: Icons.admin_panel_settings_outlined,
              title: 'TickLO team only',
              body: profile.value == null
                  ? 'Log in with a TickLO admin account to open this.'
                  : 'This part of TickLO is for the TickLO team.',
              action: profile.value == null
                  ? FilledButton(onPressed: () => context.push(AppRoutes.login), child: const Text('Log in'))
                  : null,
            ),
    );
  }
}

/// Loading, error and pull to refresh around one admin read.
class AdminBody<T> extends StatelessWidget {
  const AdminBody({super.key, required this.value, required this.onRefresh, required this.builder});
  final AsyncValue<T> value;
  final Future<void> Function() onRefresh;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) {
    final v = value;
    if (v.hasValue) return RefreshIndicator(onRefresh: onRefresh, child: builder(v.requireValue));
    if (v.hasError) {
      return MessageView(
        icon: Icons.error_outline,
        title: 'Could not load',
        body: actionError(v.error!),
        action: OutlinedButton(onPressed: onRefresh, child: const Text('Try again')),
      );
    }
    return const SingleChildScrollView(
      padding: EdgeInsets.all(20),
      physics: NeverScrollableScrollPhysics(),
      child: SkeletonList(tall: true),
    );
  }
}

/// The admin sections (design 114's tab row).
const adminSections = <(String, String, IconData)>[
  ('', 'Home', Icons.space_dashboard_outlined),
  ('approvals', 'Approvals', Icons.fact_check_outlined),
  ('orders', 'Orders', Icons.receipt_long_outlined),
  ('fraud', 'Fraud', Icons.gpp_maybe_outlined),
  ('directory', 'Directory', Icons.people_alt_outlined),
  ('more', 'More', Icons.more_horiz),
];

/// Small heading with an optional count.
class AdminSection extends StatelessWidget {
  const AdminSection(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Row(
      children: [
        Expanded(child: Text(title, style: context.text.titleMedium)),
        ?trailing,
      ],
    ),
  );
}

/// "label: value" line for details.
class InfoLine extends StatelessWidget {
  const InfoLine(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 104,
          child: Text(label, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        ),
        Expanded(child: Text(value, style: context.text.bodyMedium)),
      ],
    ),
  );
}
