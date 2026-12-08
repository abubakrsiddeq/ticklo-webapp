import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/booking/domain/payment_account.dart';
import 'package:ticklo/features/organize/data/event_setup_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/data/society_repository.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

/// ORG-02 Payment accounts (design 111): where students send money. Only the
/// owner adds, edits or turns accounts off (the website checks it again).
/// TickLO never holds the money and charges no fee.
class PaymentAccountsScreen extends ConsumerStatefulWidget {
  const PaymentAccountsScreen({super.key, required this.society});
  final String society;

  @override
  ConsumerState<PaymentAccountsScreen> createState() => _PaymentAccountsScreenState();
}

class _PaymentAccountsScreenState extends ConsumerState<PaymentAccountsScreen> {
  final Set<String> _busy = {};

  void _refresh(String orgId) {
    ref.invalidate(orgAllAccountsProvider(widget.society));
    ref.invalidate(orgAccountsProvider(orgId));
  }

  Future<void> _setActive(String slug, String orgId, OrgAccountRow a, bool active) async {
    setState(() => _busy.add(a.account.id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await ref.read(orgActionsProvider).run('accounts.setActive', [slug, a.account.id, active]);
      messenger.showSnackBar(
        SnackBar(content: Text(res.message ?? (active ? 'Students see this account again.' : 'Account turned off.'))),
      );
      _refresh(orgId);
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(actionError(e))));
    } finally {
      if (mounted) setState(() => _busy.remove(a.account.id));
    }
  }

  Future<void> _edit(String slug, String orgId, [PaymentAccount? account]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AccountSheet(slug: slug, account: account),
    );
    if (saved == true) _refresh(orgId);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(orgAllAccountsProvider(widget.society));
    final data = async.value;
    if (data == null) {
      return Scaffold(
        appBar: const TAppBar(title: 'Payment accounts', center: true),
        body: async.hasError
            ? MessageView(
                icon: async.error is OrgNotAllowed ? Icons.lock_outline : Icons.error_outline,
                title: async.error is OrgNotAllowed ? 'Not allowed' : 'Could not load the accounts',
                body: async.error is OrgNotAllowed
                    ? 'Only the society Owner and Members can open this.'
                    : actionError(async.error!),
              )
            : const SingleChildScrollView(
                padding: EdgeInsets.all(20),
                physics: NeverScrollableScrollPhysics(),
                child: SkeletonList(tall: true),
              ),
      );
    }
    final org = data.org;
    final canEdit = org.isOwner && !org.isSuspended;
    return Scaffold(
      appBar: TAppBar(
        title: 'Payment accounts',
        subtitle: org.name,
        center: true,
        actions: [
          if (canEdit)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: () => _edit(org.slug, org.id),
                icon: const Icon(Icons.add),
                label: const Text('Add'),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _refresh(org.id);
          await ref.read(orgAllAccountsProvider(widget.society).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            if (org.isSuspended)
              const InfoBanner(
                tone: PillTone.danger,
                icon: Icons.lock_outline,
                title: 'Locked while suspended',
                body: 'Payment accounts cannot be changed until TickLO restores the society.',
              )
            else
              InfoBanner(
                icon: Icons.lock_outline,
                title: org.isOwner
                    ? 'Only the Owner can add, edit or turn off payment accounts.'
                    : 'Only the society Owner can add, edit or turn off payment accounts.',
                body:
                    'Students send money straight to these accounts. TickLO never holds your money and charges no fee. '
                    'Each event chooses which accounts it shows.',
                trailing: const Pill('Owner only', tone: PillTone.brand, dense: true),
              ),
            const SizedBox(height: 14),
            if (data.accounts.isEmpty)
              TCard(
                child: Column(
                  children: [
                    Icon(Icons.account_balance_outlined, size: 36, color: context.colors.onSurfaceVariant),
                    const SizedBox(height: 8),
                    Text('No accounts yet', style: context.text.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'Add a bank account, JazzCash or Easypaisa so students can pay for paid tickets.',
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                    if (canEdit) ...[
                      const SizedBox(height: 12),
                      FilledButton(onPressed: () => _edit(org.slug, org.id), child: const Text('Add an account')),
                    ],
                  ],
                ),
              ),
            for (final a in data.accounts) ...[
              _AccountCard(
                row: a,
                canEdit: canEdit,
                busy: _busy.contains(a.account.id),
                onEdit: () => _edit(org.slug, org.id, a.account),
                onActive: (v) => _setActive(org.slug, org.id, a, v),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

IconData accountIcon(String kind) => switch (kind) {
  'bank' => Icons.account_balance_outlined,
  'jazzcash' => Icons.smartphone_outlined,
  _ => Icons.account_balance_wallet_outlined,
};

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.row,
    required this.canEdit,
    required this.busy,
    required this.onEdit,
    required this.onActive,
  });
  final OrgAccountRow row;
  final bool canEdit;
  final bool busy;
  final VoidCallback onEdit;
  final ValueChanged<bool> onActive;

  @override
  Widget build(BuildContext context) {
    final a = row.account;
    final number = a.isBank && (a.iban?.isNotEmpty ?? false) ? a.iban! : a.accountNumber;
    final muted = context.colors.onSurfaceVariant;
    return Opacity(
      opacity: row.active ? 1 : 0.6,
      child: TCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: context.tokens.surfaceLow, borderRadius: BorderRadius.circular(12)),
              child: Icon(accountIcon(a.kind), color: context.colors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.label, style: context.text.titleSmall),
                  Text(
                    row.active ? a.accountTitle : '${a.accountTitle} · Turned off',
                    style: context.text.bodySmall?.copyWith(color: muted),
                  ),
                  const SizedBox(height: 4),
                  Text(number, style: monoStyle(size: 13, color: muted)),
                  if (a.isBank && (a.iban?.isNotEmpty ?? false))
                    Text(a.accountNumber, style: monoStyle(size: 12, color: muted)),
                  if (canEdit) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(minimumSize: const Size(0, 34), padding: EdgeInsets.zero),
                        onPressed: busy ? null : onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Edit'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (canEdit)
              Switch(value: row.active, onChanged: busy ? null : onActive)
            else if (!row.active)
              const Pill('Off', dense: true),
          ],
        ),
      ),
    );
  }
}

/// Add or edit an account (accounts.save): the same fields and checks as the
/// website's form; the server checks them again.
class AccountSheet extends ConsumerStatefulWidget {
  const AccountSheet({super.key, required this.slug, this.account});
  final String slug;
  final PaymentAccount? account;

  @override
  ConsumerState<AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends ConsumerState<AccountSheet> {
  late String _kind = widget.account?.kind ?? 'bank';
  late final _bank = TextEditingController(text: widget.account?.bankName ?? '');
  late final _title = TextEditingController(text: widget.account?.accountTitle ?? '');
  late final _number = TextEditingController(text: widget.account?.accountNumber ?? '');
  late final _iban = TextEditingController(text: widget.account?.iban ?? '');
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_bank, _title, _number, _iban]) {
      c.dispose();
    }
    super.dispose();
  }

  /// paymentAccountSchema in web/lib/validation/payments.ts.
  Map<String, String> _check() {
    final e = <String, String>{};
    final bank = _bank.text.trim();
    if (_kind == 'bank' && bank.length < 2) e['bank_name'] = 'Enter the bank name';
    if (_kind == 'wallet' && bank.length < 2) e['bank_name'] = 'Enter the wallet name';
    final title = _title.text.trim();
    if (title.length < 2 || title.length > 120) e['account_title'] = 'Enter the account title';
    final number = _number.text.trim();
    if (number.length < 4) {
      e['account_number'] = 'Enter the account or wallet number';
    } else if (number.length > 40) {
      e['account_number'] = 'Too long';
    } else if (!RegExp(r'^[0-9A-Za-z\- ]+$').hasMatch(number)) {
      e['account_number'] = 'Use only letters, digits, spaces and dashes';
    }
    final iban = _iban.text.replaceAll(RegExp(r'\s'), '').toUpperCase();
    if (_kind == 'bank' && iban.isNotEmpty && !RegExp(r'^PK\d{2}[A-Z]{4}[0-9A-Z]{16}$').hasMatch(iban)) {
      e['iban'] = 'Enter a valid Pakistani IBAN (PK…)';
    }
    return e;
  }

  Future<void> _save() async {
    final e = _check();
    setState(() {
      _errors = e;
      _error = null;
    });
    if (e.isNotEmpty) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await ref.read(orgActionsProvider).run('accounts.save', [
        widget.slug,
        widget.account?.id,
        {
          'kind': _kind,
          'bank_name': _kind == 'bank' || _kind == 'wallet' ? _bank.text.trim() : '',
          'account_title': _title.text.trim(),
          'account_number': _number.text.trim(),
          'iban': _kind == 'bank' ? _iban.text.replaceAll(RegExp(r'\s'), '').toUpperCase() : '',
        },
      ]);
      messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Account saved.')));
      navigator.pop(true);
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
    final numberLabel = switch (_kind) {
      'bank' => 'Account number',
      'wallet' => 'Wallet / mobile number',
      _ => 'Mobile number',
    };
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.account == null ? 'Add an account' : 'Edit account', style: context.text.titleLarge),
              const SizedBox(height: 12),
              if (_error != null) ...[
                Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
                const SizedBox(height: 10),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (k, label) in const [
                    ('bank', 'Bank'),
                    ('jazzcash', 'JazzCash'),
                    ('easypaisa', 'Easypaisa'),
                    ('wallet', 'Other wallet'),
                  ])
                    ChoiceChip(label: Text(label), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)),
                ],
              ),
              const SizedBox(height: 14),
              if (_kind == 'bank')
                LabeledField(
                  label: 'Bank name *',
                  controller: _bank,
                  hint: 'e.g. Meezan Bank',
                  error: _errors['bank_name'],
                  capitalization: TextCapitalization.words,
                )
              else if (_kind == 'wallet')
                LabeledField(
                  label: 'Wallet name *',
                  controller: _bank,
                  hint: 'e.g. NayaPay, SadaPay, UPaisa',
                  error: _errors['bank_name'],
                  capitalization: TextCapitalization.words,
                ),
              LabeledField(
                label: 'Account title *',
                controller: _title,
                hint: 'The name on the account',
                error: _errors['account_title'],
                capitalization: TextCapitalization.words,
              ),
              LabeledField(
                label: '$numberLabel *',
                controller: _number,
                hint: _kind == 'bank' ? '0123 4567 8901' : '0300 1234567',
                keyboard: _kind == 'jazzcash' || _kind == 'easypaisa' ? TextInputType.phone : TextInputType.text,
                error: _errors['account_number'],
                mono: true,
              ),
              if (_kind == 'bank')
                LabeledField(
                  label: 'IBAN (optional)',
                  controller: _iban,
                  hint: 'PK36MEZN0002110105678901',
                  error: _errors['iban'],
                  mono: true,
                  capitalization: TextCapitalization.characters,
                ),
              FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save account')),
            ],
          ),
        ),
      ),
    );
  }
}
