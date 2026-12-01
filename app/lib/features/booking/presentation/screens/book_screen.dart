import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/utils/validators.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/features/booking/data/booking_repository.dart';
import 'package:ticklo/features/booking/domain/booking_cart.dart';
import 'package:ticklo/features/booking/domain/booking_event.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/booking_ticket_type.dart';
import 'package:ticklo/features/booking/domain/code_preview.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';
import 'package:ticklo/features/booking/presentation/booking_providers.dart';
import 'package:ticklo/features/booking/presentation/widgets/form_field_input.dart';
import 'package:ticklo/features/booking/presentation/widgets/quantity_stepper.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';
import 'package:url_launcher/url_launcher.dart';

/// PAY-01: choose tickets and book (D-105). The price shown is a preview; the
/// server computes the real total, discounts included, and holds the tickets
/// for 60 minutes. Events the app cannot book (festivals, file uploads) are
/// sent to the website.
class BookScreen extends ConsumerWidget {
  const BookScreen({super.key, required this.eventId});
  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final event = ref.watch(bookingEventProvider(eventId));
    final profile = ref.watch(buyerProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Book tickets')),
      body: switch ((event, profile)) {
        (AsyncData(value: final e), AsyncData(value: final p)) when e != null => _Booking(
          event: e,
          needsBuyer: p?.needsDetails ?? false,
          profile: p,
        ),
        (AsyncData(value: null), _) => const MessageView(icon: Icons.search_off, title: 'Event not found'),
        (AsyncError(), _) || (_, AsyncError()) => MessageView(
          icon: Icons.wifi_off_outlined,
          title: 'Could not load the tickets',
          body: 'Check your internet and try again.',
          action: OutlinedButton(
            onPressed: () {
              ref
                ..invalidate(bookingEventProvider(eventId))
                ..invalidate(buyerProfileProvider);
            },
            child: const Text('Try again'),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Booking extends ConsumerStatefulWidget {
  const _Booking({required this.event, required this.needsBuyer, required this.profile});
  final BookingEvent event;
  final bool needsBuyer;
  final BuyerProfile? profile;

  @override
  ConsumerState<_Booking> createState() => _BookingState();
}

class _BookingState extends ConsumerState<_Booking> {
  late BookingCart _cart = BookingCart(event: widget.event);
  late final _buyerName = TextEditingController(text: widget.profile?.fullName ?? '');
  late final _buyerPhone = TextEditingController(text: formatPhone(widget.profile?.phone));
  final _code = TextEditingController();
  CodePreview? _applied;
  bool _checkingCode = false;
  bool _booking = false;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  @override
  void dispose() {
    _buyerName.dispose();
    _buyerPhone.dispose();
    _code.dispose();
    super.dispose();
  }

  void _openWebsite() => unawaited(launchUrl(Env.site(widget.event.webPath), mode: LaunchMode.externalApplication));

  Future<void> _applyCode() async {
    final value = _code.text.trim();
    if (value.isEmpty) return;
    setState(() {
      _checkingCode = true;
      _fieldErrors = {..._fieldErrors}..remove('code');
    });
    try {
      final preview = await ref.read(bookingRepositoryProvider).checkCode(widget.event.id, value);
      if (mounted) setState(() => _applied = preview);
    } on BookingFailure catch (e) {
      if (mounted) setState(() => _fieldErrors = {..._fieldErrors, 'code': e.message});
    } finally {
      if (mounted) setState(() => _checkingCode = false);
    }
  }

  Future<void> _book() async {
    if (_cart.totalQuantity == 0) {
      setState(() => _error = 'Choose at least one ticket.');
      return;
    }
    final errs = <String, String>{..._cart.validate()};
    if (widget.needsBuyer) {
      final nameProblem = personNameProblem(_buyerName.text);
      if (nameProblem != null) errs['full_name'] = nameProblem;
      if (normalizePhone(_buyerPhone.text) == null) errs['phone'] = pkPhoneHint;
    }
    setState(() {
      _fieldErrors = errs;
      _error = errs.isEmpty ? null : 'Please fill in the highlighted details.';
    });
    if (errs.isNotEmpty) return;

    setState(() => _booking = true);
    try {
      final order = await ref
          .read(bookingRepositoryProvider)
          .book(
            cart: _cart,
            buyer: widget.needsBuyer ? (fullName: _buyerName.text.trim(), phone: _buyerPhone.text.trim()) : null,
            code: _applied?.code,
          );
      if (!mounted) return;
      ref
        ..invalidate(myTicketsProvider)
        ..invalidate(buyerProfileProvider);
      context.pushReplacement(AppRoutes.order(order.orderId, existing: order.existing));
    } on BookingFailure catch (e) {
      if (!mounted) return;
      if (e.websiteOutdated) {
        setState(() => _error = 'Booking in the app is not ready yet. Please book on the TickLO website.');
        return;
      }
      setState(() {
        _error = e.message;
        _fieldErrors = e.fieldErrors;
      });
    } finally {
      if (mounted) setState(() => _booking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = widget.event;
    final now = DateTime.now();
    final muted = theme.colorScheme.onSurfaceVariant;

    // Not bookable in the app: explain and offer the website.
    final webOnly = e.webOnlyReason;
    if (webOnly != null || !e.onSale(now)) {
      return MessageView(
        icon: webOnly != null ? Icons.open_in_browser : Icons.event_busy_outlined,
        title: webOnly != null ? 'Book this event on the website' : 'Tickets are not on sale',
        body: switch (webOnly) {
          WebOnlyReason.festival => 'This festival has sessions to choose from. Booking it in the app is coming soon.',
          WebOnlyReason.fileUpload => 'The organizer asks for a file upload, which works on the website for now.',
          null => e.closedReason(now),
        },
        action: webOnly != null
            ? FilledButton.icon(
                onPressed: _openWebsite,
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open the TickLO website'),
              )
            : null,
      );
    }

    final total = _cart.totalPaisa(now);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(e.name, style: theme.textTheme.headlineSmall),
              Text(
                '${e.societyName} · ${formatEventRange(e.startsAt, e.endsAt)}',
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
              const SizedBox(height: 16),
              Text('Tickets', style: theme.textTheme.titleLarge),
              Text('Up to ${e.maxPerOrder} per booking', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
              const SizedBox(height: 8),
              for (final t in e.ticketTypes) ...[_typeTile(t, now), const SizedBox(height: 10)],
              if (_cart.asksDetails && _cart.totalQuantity > 0) ...[
                const SizedBox(height: 8),
                Text('Details for each ticket', style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                for (final s in _cart.slots) _slotCard(s),
              ],
              if (widget.needsBuyer) ...[
                const SizedBox(height: 8),
                Text('Your details', style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                TextField(
                  controller: _buyerName,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  decoration: InputDecoration(labelText: 'Full name', errorText: _fieldErrors['full_name']),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _buyerPhone,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  decoration: InputDecoration(
                    labelText: 'Mobile number',
                    hintText: '0300 1234567',
                    errorText: _fieldErrors['phone'],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _codeSection(theme),
              if (_cart.needsStudentCard) ...[
                const SizedBox(height: 12),
                const _Note(
                  icon: Icons.badge_outlined,
                  text: 'Student card required: upload a photo with your payment and show it at the gate.',
                ),
              ],
              if (_error != null) ...[const SizedBox(height: 12), ErrorBox(message: _error!)],
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _cart.totalQuantity == 0 ? 'No tickets yet' : formatPkr(total, freeLabel: 'Free'),
                        style: theme.textTheme.titleLarge,
                      ),
                      Text(
                        _applied != null ? 'Discount shown at payment' : '${_cart.totalQuantity} ticket(s)',
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 160,
                  child: FilledButton(
                    onPressed: _booking || _cart.totalQuantity == 0 ? null : _book,
                    child: _booking
                        ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : const Text('Book'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _typeTile(BookingTicketType t, DateTime now) {
    final theme = Theme.of(context);
    final e = widget.event;
    final state = t.saleState(now, eventStartsAt: e.startsAt);
    final canBuy = t.canBuy(now, eventStartsAt: e.startsAt);
    final n = _cart.quantityOf(t.id);
    final muted = theme.colorScheme.onSurfaceVariant;
    final availability = t.remaining <= 0
        ? 'Sold out'
        : state == SaleState.notStarted && t.saleStartsAt != null
        ? 'Sale starts ${formatShortDateTime(t.saleStartsAt!)}'
        : state == SaleState.ended
        ? 'Sale ended'
        : t.remaining <= 20
        ? 'Only ${t.remaining} left'
        : '${t.remaining} available';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.name, style: theme.textTheme.titleMedium),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: formatPkr(t.priceNow(now), freeLabel: 'Free'),
                          style: theme.textTheme.titleSmall,
                        ),
                        if (t.isEarlyBird(now)) ...[
                          const TextSpan(text: '  '),
                          TextSpan(
                            text: formatPkr(t.pricePaisa),
                            style: theme.textTheme.bodySmall?.copyWith(
                              decoration: TextDecoration.lineThrough,
                              color: muted,
                            ),
                          ),
                          TextSpan(
                            text: '  Early bird until ${formatShortDateTime(t.earlyUntil!)}',
                            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (t.description?.trim().isNotEmpty == true)
                    Text(t.description!.trim(), style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                  if (t.requiresStudentCard)
                    Text(
                      'Student card required',
                      style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFF8A5A00)),
                    ),
                  Text(availability, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                ],
              ),
            ),
            if (canBuy)
              QuantityStepper(
                value: n,
                label: t.name,
                onMinus: n == 0 ? null : () => setState(() => _cart = _cart.change(t, -1)),
                onPlus: _cart.change(t, 1).quantityOf(t.id) == n
                    ? null
                    : () => setState(() => _cart = _cart.change(t, 1)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _slotCard(TicketSlot s) {
    final theme = Theme.of(context);
    final answers = _cart.holders[s.key] ?? const {};
    final fields = [..._cart.builtinFields, ..._cart.customFields];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Ticket ${s.number} · ${s.type.name}', style: theme.textTheme.titleSmall),
            const SizedBox(height: 10),
            for (final f in fields)
              if (isShown(f, answers))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FormFieldInput(
                    key: ValueKey('${s.key}:${f.id}'),
                    field: f,
                    value: answers[f.id],
                    error: _fieldErrors['${s.key}:${f.id}'],
                    onChanged: (v) => setState(() => _cart = _cart.setAnswer(s.key, f.id, v)),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _codeSection(ThemeData theme) {
    if (_applied != null) {
      return Row(
        children: [
          Icon(Icons.local_offer_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(_applied!.label)),
          IconButton(
            tooltip: 'Remove code',
            icon: const Icon(Icons.close),
            onPressed: () => setState(() {
              _applied = null;
              _code.clear();
            }),
          ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: 'Promo or ambassador code (optional)',
              errorText: _fieldErrors['code'],
            ),
            onSubmitted: (_) => _applyCode(),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 96,
          child: OutlinedButton(
            onPressed: _checkingCode ? null : _applyCode,
            child: _checkingCode
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Apply'),
          ),
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFF8A5A00);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
