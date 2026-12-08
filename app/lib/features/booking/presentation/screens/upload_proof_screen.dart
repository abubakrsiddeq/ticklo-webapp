import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/validators.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/permission_primer.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/booking/data/booking_repository.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/checkout_order.dart';
import 'package:ticklo/features/booking/presentation/booking_providers.dart';
import 'package:ticklo/features/booking/presentation/widgets/hold_timer.dart';
import 'package:ticklo/features/booking/presentation/widgets/upload_tile.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';

const _maxBytes = 5 * 1024 * 1024; // PAY-04, same limit as the website

/// PAY-04 / PAY-05: payment screenshot (and student card) upload. The app checks
/// the obvious things for quick messages; the website checks everything again,
/// including the real file type, and computes the duplicate-check hash.
class UploadProofScreen extends ConsumerWidget {
  const UploadProofScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(checkoutOrderProvider(orderId));
    return switch (order) {
      AsyncData(:final value) when value != null => _UploadForm(order: value),
      AsyncData() => const Scaffold(
        appBar: TAppBar(title: 'Upload payment proof'),
        body: MessageView(icon: Icons.block, title: 'Order not found'),
      ),
      AsyncError() => Scaffold(
        appBar: const TAppBar(title: 'Upload payment proof'),
        body: MessageView(
          icon: Icons.wifi_off_rounded,
          title: 'No internet',
          action: FilledButton(
            onPressed: () => ref.invalidate(checkoutOrderProvider(orderId)),
            child: const Text('Try again'),
          ),
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

enum _Phase { form, uploading, failed }

class _UploadForm extends ConsumerStatefulWidget {
  const _UploadForm({required this.order});
  final CheckoutOrder order;

  @override
  ConsumerState<_UploadForm> createState() => _UploadFormState();
}

class _UploadFormState extends ConsumerState<_UploadForm> {
  final _transaction = TextEditingController();
  final _sender = TextEditingController();
  final _picker = ImagePicker();
  String? _accountId;
  XFile? _screenshot;
  XFile? _card;
  Map<String, String> _errors = const {};
  String? _error;
  _Phase _phase = _Phase.form;

  CheckoutOrder get _o => widget.order;

  @override
  void initState() {
    super.initState();
    if (_o.accounts.length == 1) _accountId = _o.accounts.first.id;
  }

  @override
  void dispose() {
    _transaction.dispose();
    _sender.dispose();
    super.dispose();
  }

  Future<XFile?> _pick() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from photos'),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return null;
    // D-142: the first time, say why before the phone asks.
    if (!await askPrimer(context, source == ImageSource.camera ? PrimerKind.camera : PrimerKind.photos)) return null;
    try {
      // Re-encoded as JPEG at a sensible size: always under 5 MB and a type the server accepts.
      final file = await _picker.pickImage(source: source, imageQuality: 85, maxWidth: 2000, maxHeight: 2000);
      if (file == null) return null;
      if (await file.length() > _maxBytes) {
        setState(() => _error = 'The photo must be 5 MB or smaller.');
        return null;
      }
      return file;
    } on Object {
      setState(() => _error = 'Could not open your photos. Allow TickLO to use photos in Settings.');
      return null;
    }
  }

  Map<String, String> _check() {
    final e = <String, String>{};
    if (_o.isPaid) {
      final t = _transaction.text.trim();
      if (t.length < 4) {
        e['transaction_id'] = 'Enter the transaction ID from your bank app.';
      } else if (t.length > 60 || !RegExp(r'^[A-Za-z0-9][A-Za-z0-9 #/._-]*$').hasMatch(t)) {
        e['transaction_id'] = 'Use the letters and digits from your bank app';
      }
      final s = _sender.text.trim();
      if (s.length < 2 ||
          !RegExp(r'\p{L}', unicode: true).hasMatch(s) ||
          RegExp(r'[<>{}]').hasMatch(s) ||
          hasControlChars(s)) {
        e['sender_name'] = 'Enter the name of the account you paid from.';
      }
      if (_o.accounts.length > 1 && _accountId == null) {
        e['payment_account_id'] = 'Choose the account you sent money to.';
      }
      if (_screenshot == null) e['screenshot'] = 'Payment screenshot is required.';
    }
    if (_o.requiresStudentCard && _card == null) e['student_card'] = 'Student card photo is required.';
    return e;
  }

  Future<void> _submit() async {
    final errs = _check();
    setState(() {
      _errors = errs;
      _error = errs.isEmpty ? null : 'Please fix the highlighted fields.';
    });
    if (errs.isNotEmpty) return;
    setState(() => _phase = _Phase.uploading);
    try {
      final duplicate = await ref
          .read(bookingRepositoryProvider)
          .submitProof(
            orderId: _o.id,
            transactionId: _transaction.text,
            senderName: _sender.text,
            paymentAccountId: _accountId,
            screenshot: _screenshot,
            studentCard: _card,
          );
      if (!mounted) return;
      ref
        ..invalidate(checkoutOrderProvider(_o.id))
        ..invalidate(myTicketsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            duplicate
                ? 'Sent. This screenshot looks like one used before, so the society will check it carefully.'
                : 'Sent. The society will check your payment.',
          ),
        ),
      );
      context.pop();
    } on BookingFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = e.fieldErrors.isEmpty ? _Phase.failed : _Phase.form;
        _error = e.websiteOutdated ? 'Uploading in the app is not ready yet. Use the TickLO website.' : e.message;
        _errors = e.fieldErrors;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hold = _o.holdExpiresAt;
    return Scaffold(
      appBar: TAppBar(
        title: 'Upload payment proof',
        center: true,
        subtitleColor: context.colors.primary,
        subtitle: hold != null && _o.status == 'awaiting_payment' ? null : formatPkr(_o.totalPaisa),
        actions: const [],
      ),
      body: switch (_phase) {
        _Phase.uploading => _status(
          icon: Icons.cloud_upload_outlined,
          title: 'Uploading your receipt',
          body: 'Keep this screen open for a few seconds.',
          busy: true,
        ),
        _Phase.failed => _status(
          icon: Icons.cloud_off_outlined,
          title: 'Upload failed',
          body: '${_error ?? 'Check your internet.'} Everything you filled in is still here.',
          danger: true,
        ),
        _Phase.form => ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            if (hold != null && _o.status == 'awaiting_payment')
              Center(
                child: Ticking(
                  until: hold,
                  builder: (context, left) => Text(
                    'Hold: ${mmss(left)} left · ${formatPkr(_o.totalPaisa)}',
                    style: context.text.labelMedium?.copyWith(
                      color: left.inMinutes < 10 ? context.tokens.warning : context.colors.primary,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            if (_o.isPaid) ...[
              const FieldLabel('Transfer screenshot'),
              UploadTile(
                file: _screenshot,
                icon: Icons.receipt_long_outlined,
                emptyText: 'Add your payment screenshot',
                error: _errors['screenshot'],
                onPick: () async {
                  final f = await _pick();
                  if (f != null) setState(() => _screenshot = f);
                },
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Accepts jpg, png, or webp up to 5 MB',
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: 18),
              if (_o.accounts.length > 1) ...[
                const FieldLabel('Which account did you pay into?'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in _o.accounts)
                      ChoiceChip(
                        label: Text(a.label),
                        selected: _accountId == a.id,
                        showCheckmark: false,
                        selectedColor: context.colors.primary,
                        labelStyle: context.text.labelMedium?.copyWith(
                          color: _accountId == a.id ? context.colors.onPrimary : context.colors.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (_) => setState(() => _accountId = a.id),
                      ),
                  ],
                ),
                if (_errors['payment_account_id'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _errors['payment_account_id']!,
                      style: context.text.bodySmall?.copyWith(color: context.colors.error),
                    ),
                  ),
                const SizedBox(height: 18),
              ],
              const FieldLabel('Transaction ID (TID)'),
              TextField(
                controller: _transaction,
                textCapitalization: TextCapitalization.characters,
                style: monoStyle(size: 15, color: context.colors.onSurface),
                decoration: InputDecoration(
                  hintText: 'From your bank or wallet app',
                  errorText: _errors['transaction_id'],
                ),
              ),
              const SizedBox(height: 18),
              const FieldLabel('Paid from (sender name)'),
              TextField(
                controller: _sender,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: 'Name on the account you paid from',
                  errorText: _errors['sender_name'],
                ),
              ),
              const SizedBox(height: 18),
            ],
            if (_o.requiresStudentCard) ...[
              const FieldLabel('Student card photo (required for this ticket)'),
              UploadTile(
                file: _card,
                icon: Icons.badge_outlined,
                emptyText: 'Add a photo of your student card',
                error: _errors['student_card'],
                onPick: () async {
                  final f = await _pick();
                  if (f != null) setState(() => _card = f);
                },
              ),
            ],
            if (_error != null) ...[const SizedBox(height: 14), ErrorBox(message: _error!)],
          ],
        ),
      },
      bottomNavigationBar: _phase == _Phase.uploading
          ? null
          : BottomActionBar(
              child: FilledButton(
                onPressed: _submit,
                child: Text(_phase == _Phase.failed ? 'Try again' : 'Submit payment proof'),
              ),
            ),
    );
  }

  Widget _status({
    required IconData icon,
    required String title,
    required String body,
    bool busy = false,
    bool danger = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: danger ? context.tokens.dangerContainer : context.tokens.successContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: danger ? context.tokens.danger : context.colors.onSurface),
            ),
            const SizedBox(height: 18),
            Text(title, style: context.text.headlineSmall),
            const SizedBox(height: 14),
            if (busy) const LinearProgressIndicator(minHeight: 8, borderRadius: BorderRadius.all(Radius.circular(99))),
            const SizedBox(height: 10),
            Text(
              body,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
