import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ticklo/core/utils/validators.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/features/booking/data/booking_repository.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/checkout_order.dart';

const _maxBytes = 5 * 1024 * 1024; // PAY-04, same limit as the website

/// PAY-04 / PAY-05: payment screenshot (and student card) upload. The app checks
/// the obvious things for quick messages; the website checks everything again,
/// including the real file type, and computes the duplicate-check hash.
class ProofForm extends ConsumerStatefulWidget {
  const ProofForm({super.key, required this.order, required this.onSent});
  final CheckoutOrder order;

  /// After a successful upload, with whether it looks like a duplicate.
  final ValueChanged<bool> onSent;

  @override
  ConsumerState<ProofForm> createState() => _ProofFormState();
}

class _ProofFormState extends ConsumerState<ProofForm> {
  final _transaction = TextEditingController();
  final _sender = TextEditingController();
  final _picker = ImagePicker();
  String? _accountId;
  XFile? _screenshot;
  XFile? _card;
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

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

  Future<XFile?> _pick(ImageSource source) async {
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
    setState(() => _busy = true);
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
      if (mounted) widget.onSent(duplicate);
    } on BookingFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _errors = e.fieldErrors;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_o.isPaid) ...[
          if (_o.accounts.length > 1) ...[
            DropdownButtonFormField<String>(
              initialValue: _accountId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Account you sent money to',
                errorText: _errors['payment_account_id'],
              ),
              items: [
                for (final a in _o.accounts)
                  DropdownMenuItem(
                    value: a.id,
                    child: Text('${a.label} – ${a.accountNumber}', overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _accountId = v),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _transaction,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: 'Transaction ID',
              helperText: 'From your bank or wallet app (TID / reference)',
              errorText: _errors['transaction_id'],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _sender,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Paid from (account holder name)',
              errorText: _errors['sender_name'],
            ),
          ),
          const SizedBox(height: 16),
          _PhotoPicker(
            title: 'Payment screenshot',
            file: _screenshot,
            error: _errors['screenshot'],
            onPick: () async {
              final f = await _pick(ImageSource.gallery);
              if (f != null) setState(() => _screenshot = f);
            },
          ),
        ],
        if (_o.requiresStudentCard) ...[
          const SizedBox(height: 12),
          _PhotoPicker(
            title: 'Student card photo',
            file: _card,
            error: _errors['student_card'],
            onPick: () async {
              final source = await showModalBottomSheet<ImageSource>(
                context: context,
                builder: (context) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.photo_camera_outlined),
                        title: const Text('Take a photo'),
                        onTap: () => Navigator.pop(context, ImageSource.camera),
                      ),
                      ListTile(
                        leading: const Icon(Icons.photo_library_outlined),
                        title: const Text('Choose from photos'),
                        onTap: () => Navigator.pop(context, ImageSource.gallery),
                      ),
                    ],
                  ),
                ),
              );
              if (source == null) return;
              final f = await _pick(source);
              if (f != null) setState(() => _card = f);
            },
          ),
        ],
        if (_error != null) ...[const SizedBox(height: 12), ErrorBox(message: _error!)],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
              : Text(_o.isPaid ? 'Send payment screenshot' : 'Send student card'),
        ),
        const SizedBox(height: 8),
        Text(
          'The organizer checks your payment and approves it. Your tickets then appear in My tickets.',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({required this.title, required this.file, required this.error, required this.onPick});
  final String title;
  final XFile? file;
  final String? error;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final picked = file != null;
    final color = error != null ? theme.colorScheme.error : theme.colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            side: BorderSide(color: color),
          ),
          onPressed: onPick,
          icon: Icon(picked ? Icons.check_circle_outline : Icons.add_photo_alternate_outlined),
          label: Text(picked ? '$title added (tap to change)' : 'Add ${title.toLowerCase()}'),
        ),
        if (error != null) ...[
          const SizedBox(height: 4),
          Text(error!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
        ],
      ],
    );
  }
}
