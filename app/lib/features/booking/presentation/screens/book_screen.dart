import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/utils/validators.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/step_progress.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/booking/data/booking_repository.dart';
import 'package:ticklo/features/booking/domain/booking_cart.dart';
import 'package:ticklo/features/booking/domain/booking_event.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/booking_ticket_type.dart';
import 'package:ticklo/features/booking/domain/code_preview.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/booking/presentation/booking_providers.dart';
import 'package:ticklo/features/booking/presentation/widgets/code_sheet.dart';
import 'package:ticklo/features/booking/presentation/widgets/form_field_input.dart';
import 'package:ticklo/features/booking/presentation/widgets/quantity_stepper.dart';
import 'package:ticklo/features/events/domain/session_summary.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';
import 'package:url_launcher/url_launcher.dart';

/// Booking in three steps (D-105, D-111): choose tickets, details for each
/// ticket, review and hold. Prices here are a preview; Postgres decides.
class BookScreen extends ConsumerWidget {
  const BookScreen({super.key, required this.eventId, this.preselect});
  final String eventId;

  /// A ticket type to start with one of (session "Get ticket", waitlist offer).
  final String? preselect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final event = ref.watch(bookingEventProvider(eventId));
    final profile = ref.watch(buyerProfileProvider);
    return switch ((event, profile)) {
      (AsyncData(value: final e), AsyncData(value: final p)) when e != null => _Booking(
        event: e,
        profile: p,
        preselect: preselect,
      ),
      (AsyncData(value: null), _) => const Scaffold(
        appBar: TAppBar(title: 'Choose tickets'),
        body: MessageView(icon: Icons.search_off, title: 'Event not found'),
      ),
      (AsyncError(), _) || (_, AsyncError()) => Scaffold(
        appBar: const TAppBar(title: 'Choose tickets'),
        body: MessageView(
          icon: Icons.wifi_off_outlined,
          title: 'Could not load the tickets',
          body: 'Check your internet and try again.',
          action: FilledButton(
            onPressed: () => ref
              ..invalidate(bookingEventProvider(eventId))
              ..invalidate(buyerProfileProvider),
            child: const Text('Try again'),
          ),
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _Booking extends ConsumerStatefulWidget {
  const _Booking({required this.event, required this.profile, this.preselect});
  final BookingEvent event;
  final BuyerProfile? profile;
  final String? preselect;

  @override
  ConsumerState<_Booking> createState() => _BookingState();
}

class _BookingState extends ConsumerState<_Booking> {
  late BookingCart _cart = _start();
  late final _buyerName = TextEditingController(text: widget.profile?.fullName ?? '');
  late final _buyerPhone = TextEditingController(text: formatPhone(widget.profile?.phone));
  int _step = 0;
  int _slot = 0;
  CodePreview? _code;
  bool _booking = false;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  bool get _needsBuyer => widget.profile?.needsDetails ?? false;
  bool get _hasDetailsStep => _cart.asksDetails || _needsBuyer;
  int get _steps => _hasDetailsStep ? 3 : 2;

  BookingCart _start() {
    final cart = BookingCart(event: widget.event);
    final t = widget.event.ticketTypes.where((x) => x.id == widget.preselect).firstOrNull;
    return t != null && widget.event.canBuy(t, DateTime.now()) ? cart.change(t, 1) : cart;
  }

  @override
  void dispose() {
    _buyerName.dispose();
    _buyerPhone.dispose();
    super.dispose();
  }

  void _next() {
    setState(() => _error = null);
    if (_step == 0) {
      if (_cart.totalQuantity == 0) {
        setState(() => _error = 'Choose at least one ticket.');
        return;
      }
      setState(() {
        _step = _hasDetailsStep ? 1 : 2;
        _slot = 0;
      });
      return;
    }
    if (_step == 1) {
      final errs = <String, String>{..._cart.validate()};
      if (_needsBuyer) {
        final nameProblem = personNameProblem(_buyerName.text);
        if (nameProblem != null) errs['full_name'] = nameProblem;
        if (normalizePhone(_buyerPhone.text) == null) errs['phone'] = pkPhoneHint;
      }
      setState(() {
        _fieldErrors = errs;
        _error = errs.isEmpty ? null : 'Please fill in the highlighted details.';
      });
      if (errs.isNotEmpty) {
        final firstBad = _cart.slots.indexWhere((s) => errs.keys.any((k) => k.startsWith('${s.key}:')));
        if (firstBad >= 0) setState(() => _slot = firstBad);
        return;
      }
      setState(() => _step = 2);
      return;
    }
    unawaited(_book());
  }

  void _back() {
    if (_step == 0) {
      context.pop();
    } else {
      setState(() {
        _step = _step == 2 && !_hasDetailsStep ? 0 : _step - 1;
        _error = null;
      });
    }
  }

  Future<void> _book() async {
    setState(() {
      _booking = true;
      _error = null;
    });
    try {
      final order = await ref
          .read(bookingRepositoryProvider)
          .book(
            cart: _cart,
            buyer: _needsBuyer ? (fullName: _buyerName.text.trim(), phone: _buyerPhone.text.trim()) : null,
            code: _code?.code.isEmpty ?? true ? null : _code!.code,
            ref: ref.read(appPrefsProvider).referralFor(_cart.event.id),
          );
      if (!mounted) return;
      ref
        ..invalidate(myTicketsProvider)
        ..invalidate(buyerProfileProvider);
      context.pushReplacement(AppRoutes.order(order.orderId, existing: order.existing));
    } on BookingFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.websiteOutdated
            ? 'Booking in the app is not ready yet. Please book on the TickLO website.'
            : e.message;
        _fieldErrors = e.fieldErrors;
        if (e.fieldErrors.keys.any((k) => k == 'full_name' || k == 'phone') && _hasDetailsStep) _step = 1;
      });
    } finally {
      if (mounted) setState(() => _booking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final now = DateTime.now();
    final webOnly = e.webOnlyReason;
    if (webOnly != null || !e.onSale(now)) {
      return Scaffold(
        appBar: TAppBar(title: 'Choose tickets', subtitle: e.name),
        body: MessageView(
          icon: webOnly != null ? Icons.open_in_browser : Icons.event_busy_outlined,
          title: webOnly != null ? 'Book this event on the website' : 'Tickets are not on sale',
          body: webOnly != null
              ? 'The organizer asks for a file upload, which works on the website for now.'
              : e.closedReason(now),
          action: webOnly != null
              ? FilledButton.icon(
                  onPressed: () => launchUrl(Env.site(e.webPath), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open the TickLO website'),
                )
              : null,
        ),
      );
    }

    final visibleStep = _step == 0 ? 1 : (_step == 1 ? 2 : _steps);
    final titles = ['Choose tickets', 'Ticket details', 'Review and hold'];
    final total = _cart.totalPaisa(now);
    final discount = estimateDiscount(_code, totalPaisa: total, quantity: _cart.totalQuantity);
    final payable = total - discount;

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: TAppBar(
          title: titles[_step],
          subtitle: '${e.name} · Step $visibleStep of $_steps',
          center: true,
          onBack: _back,
          actions: [if (_step == 2 && payable == 0 && total == 0) const Pill('Free order', tone: PillTone.success)],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: StepProgress(step: visibleStep, total: _steps),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(animation),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(_step),
                  child: switch (_step) {
                    0 => _chooseStep(now),
                    1 => _detailsStep(),
                    _ => _reviewStep(now, total, discount),
                  },
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomActionBar(
          leading: _step == 0
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_cart.totalQuantity} ticket${_cart.totalQuantity == 1 ? '' : 's'}',
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                    Text(formatPkr(total, freeLabel: 'Free'), style: context.text.titleLarge),
                  ],
                )
              : null,
          child: FilledButton(
            onPressed: _booking ? null : _next,
            child: _booking
                ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(_step < 2 ? 'Continue' : (total == 0 ? 'Get free tickets' : 'Hold my tickets')),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- step 1

  Widget _chooseStep(DateTime now) {
    final e = widget.event;
    final clashes = _cart.clashes;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        if (clashes.isNotEmpty) ...[
          InfoBanner(
            tone: PillTone.warning,
            icon: Icons.warning_amber_rounded,
            title: 'Schedule clash',
            body: clashes
                .map(
                  (c) =>
                      '${c.$1.name} and ${c.$2.name} overlap on ${formatDay(c.$1.startsAt)} at ${formatTime(c.$2.startsAt)}.',
                )
                .join('\n'),
          ),
          const SizedBox(height: 12),
        ],
        Text(
          'Up to ${e.maxPerOrder} tickets per booking',
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        for (final t in e.ticketTypes) ...[_typeCard(t, now), const SizedBox(height: 10)],
        if (_error != null) ...[const SizedBox(height: 6), ErrorBox(message: _error!)],
      ],
    );
  }

  Widget _typeCard(BookingTicketType t, DateTime now) {
    final e = widget.event;
    final qty = _cart.quantityOf(t.id);
    final canBuy = e.canBuy(t, now);
    final early = t.isEarlyBird(now);
    final opens = e.sessionsOf(t);
    final state = e.saleState(t, now);
    final note = !canBuy
        ? (t.remaining <= 0
              ? 'Sold out'
              : state == SaleState.notStarted
              ? 'Sale opens ${formatDay(t.saleStartsAt!)}'
              : 'Sale closed')
        : [
            if (early) 'Early bird until ${formatDay(t.earlyUntil!).split(', ').last}',
            if (t.description?.trim().isNotEmpty == true && !early) t.description!.trim(),
          ].join(' · ');
    return TCard(
      color: canBuy ? null : context.tokens.surfaceLow,
      borderColor: qty > 0 ? context.colors.primary : null,
      borderWidth: qty > 0 ? 1.5 : 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(t.name, style: context.text.titleMedium)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(formatPkr(t.priceNow(now), freeLabel: 'Free'), style: context.text.titleMedium),
                  if (early)
                    Text(
                      formatPkr(t.pricePaisa),
                      style: context.text.bodySmall?.copyWith(
                        decoration: TextDecoration.lineThrough,
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (note.isNotEmpty)
            Text(
              note,
              style: context.text.bodySmall?.copyWith(
                fontSize: 13,
                color: early && canBuy ? context.colors.primary : context.colors.onSurfaceVariant,
              ),
            ),
          if (opens.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: context.tokens.surfaceLow, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      t.allSessions
                          ? 'Opens ${opens.length} festival session${opens.length == 1 ? '' : 's'}: ${opens.take(2).map((s) => s.name).join(', ')}${opens.length > 2 ? '…' : ''}'
                          : opens
                                .map((s) => '${kindEmoji(s.kind)} ${s.name} · ${formatShortDateTime(s.startsAt)}')
                                .join('\n'),
                      style: context.text.bodySmall,
                    ),
                  ),
                  if (canBuy && t.remaining <= 30) Pill('${t.remaining} left', tone: PillTone.warning, dense: true),
                ],
              ),
            ),
          ] else if (canBuy && t.remaining <= 30 || t.requiresStudentCard) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                if (canBuy && t.remaining <= 30) Pill('${t.remaining} left', tone: PillTone.warning, dense: true),
                if (t.requiresStudentCard) const Pill('Bring your student card', tone: PillTone.info, dense: true),
              ],
            ),
          ],
          if (canBuy) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text('Quantity', style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                const Spacer(),
                QuantityStepper(
                  value: qty,
                  label: t.name,
                  onMinus: qty > 0 ? () => setState(() => _cart = _cart.change(t, -1)) : null,
                  onPlus: _cart.change(t, 1).quantityOf(t.id) > qty
                      ? () => setState(() => _cart = _cart.change(t, 1))
                      : null,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- step 2

  Widget _detailsStep() {
    final slots = _cart.slots
        .where((s) => _cart.builtinsFor(s.type).isNotEmpty || _cart.formsFor(s.type).isNotEmpty)
        .toList();
    final index = slots.isEmpty ? 0 : _slot.clamp(0, slots.length - 1);
    final slot = slots.isEmpty ? null : slots[index];
    String holderName(TicketSlot s) {
      final n = (_cart.holders[s.key]?['name'] as String?)?.trim();
      return n == null || n.isEmpty ? s.type.name : n.split(' ').first;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        if (slots.length > 1) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < slots.length; i++) ...[
                  ChoiceChip(
                    label: Text('Ticket ${slots[i].number} · ${holderName(slots[i])}'),
                    selected: i == index,
                    showCheckmark: false,
                    avatar: _fieldErrors.keys.any((k) => k.startsWith('${slots[i].key}:'))
                        ? Icon(Icons.error, size: 16, color: context.colors.error)
                        : null,
                    onSelected: (_) => setState(() => _slot = i),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (_needsBuyer) ...[
          TCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Your contact details', style: context.text.titleMedium),
                const SizedBox(height: 12),
                const FieldLabel('Full name'),
                TextField(
                  controller: _buyerName,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  decoration: InputDecoration(errorText: _fieldErrors['full_name']),
                ),
                const SizedBox(height: 12),
                const FieldLabel('Mobile number (+92)'),
                TextField(
                  controller: _buyerPhone,
                  keyboardType: TextInputType.phone,
                  style: monoStyle(size: 15, color: context.colors.onSurface),
                  autofillHints: const [AutofillHints.telephoneNumber],
                  decoration: InputDecoration(hintText: '0300 1234567', errorText: _fieldErrors['phone']),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        if (slot != null) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  slots.length > 1 ? 'Ticket ${slot.number}: ${slot.type.name}' : 'Attendee form',
                  style: context.text.headlineSmall,
                ),
              ),
              if (index > 0)
                TextButton(
                  onPressed: () => setState(() => _cart = _copyFrom(slots.first, slot)),
                  child: const Text('Same as ticket 1'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final f in _cart.builtinsFor(slot.type)) ...[
            FormFieldInput(
              key: ValueKey('${slot.key}:${f.id}'),
              field: f,
              value: _cart.holders[slot.key]?[f.id],
              error: _fieldErrors['${slot.key}:${f.id}'],
              onChanged: (v) => setState(() => _cart = _cart.setAnswer(slot.key, f.id, v)),
            ),
            const SizedBox(height: 14),
          ],
          for (final form in _cart.formsFor(slot.type)) ...[
            if (form.key != 'event') ...[
              const SizedBox(height: 6),
              Text(form.name, style: context.text.titleMedium?.copyWith(color: context.colors.primary)),
              const SizedBox(height: 10),
            ],
            for (final f in form.fields)
              if (_shown(f, _cart.answersFor(slot.key, form.key))) ...[
                FormFieldInput(
                  key: ValueKey('${slot.key}:${form.key}:${f.id}'),
                  field: f,
                  value: _cart.answersFor(slot.key, form.key)[f.id],
                  error: _fieldErrors[form.key == 'event' ? '${slot.key}:${f.id}' : '${slot.key}:${form.key}:${f.id}'],
                  onChanged: (v) => setState(() => _cart = _cart.setFormAnswer(slot.key, form.key, f.id, v)),
                ),
                const SizedBox(height: 14),
              ],
          ],
          if (slots.length > 1 && index < slots.length - 1)
            OutlinedButton(
              onPressed: () => setState(() => _slot = index + 1),
              child: Text('Next: Ticket ${slots[index + 1].number}'),
            ),
        ],
        if (_error != null) ...[const SizedBox(height: 12), ErrorBox(message: _error!)],
      ],
    );
  }

  bool _shown(FormFieldDef f, Map<String, Object> answers) {
    if (f.showIfField == null) return true;
    final v = answers[f.showIfField];
    return v is List ? v.contains(f.showIfEquals) : v == f.showIfEquals;
  }

  /// "Same as ticket 1": copies everything except the person's own details.
  BookingCart _copyFrom(TicketSlot from, TicketSlot to) {
    var cart = _cart;
    const personal = {'name', 'phone', 'email', 'roll_no'};
    for (final entry in (_cart.holders[from.key] ?? const <String, Object>{}).entries) {
      if (!personal.contains(entry.key)) cart = cart.setAnswer(to.key, entry.key, entry.value);
    }
    for (final form in _cart.formsFor(to.type)) {
      for (final entry in _cart.answersFor(from.key, form.key).entries) {
        cart = cart.setFormAnswer(to.key, form.key, entry.key, entry.value);
      }
    }
    return cart;
  }

  // ---------------------------------------------------------------- step 3

  Widget _reviewStep(DateTime now, int total, int discount) {
    final e = widget.event;
    final holders = [
      for (final s in _cart.slots)
        if ((_cart.holders[s.key]?['name'] as String?)?.trim().isNotEmpty == true)
          _cart.holders[s.key]!['name']! as String,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(e.name, style: context.text.titleMedium)),
                  Text(
                    '${_cart.totalQuantity} ticket${_cart.totalQuantity == 1 ? '' : 's'}',
                    style: context.text.labelMedium?.copyWith(color: context.colors.primary),
                  ),
                ],
              ),
              Text(e.societyName, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
              const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
              for (final t in e.ticketTypes)
                if (_cart.quantityOf(t.id) > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text('${_cart.quantityOf(t.id)} × ${t.name}', style: context.text.bodyMedium)),
                        Text(formatPkr(t.priceNow(now) * _cart.quantityOf(t.id), freeLabel: 'Free')),
                      ],
                    ),
                  ),
              if (holders.isNotEmpty)
                Text(
                  'Holders: ${holders.join(', ')}',
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (total > 0)
          TCard(
            onTap: () async {
              final picked = await showCodeSheet(context, eventId: e.id, current: _code);
              if (picked != null) setState(() => _code = picked.code.isEmpty ? null : picked);
            },
            child: Row(
              children: [
                Icon(Icons.local_offer_outlined, color: context.colors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _code == null ? 'Add a promo or ambassador code' : '${_code!.code} · ${discountLine(_code!)}',
                    style: context.text.titleSmall,
                  ),
                ),
                Icon(_code == null ? Icons.add : Icons.edit_outlined, size: 20),
              ],
            ),
          ),
        const SizedBox(height: 12),
        TCard(
          child: Column(
            children: [
              _line('Subtotal', formatPkr(total, freeLabel: 'Free')),
              if (_code != null) ...[
                const SizedBox(height: 6),
                _line(
                  discount > 0 ? 'Code ${_code!.code} (${discountLine(_code!)})' : 'Code ${_code!.code}',
                  discount > 0 ? '- ${formatPkr(discount)}' : 'Needs ${_code!.minTickets}+ tickets',
                  color: discount > 0 ? context.colors.primary : context.colors.onSurfaceVariant,
                ),
              ],
              const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
              _line('Total', formatPkr(total - discount, freeLabel: 'Free'), big: true),
              if (_code != null && discount > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'TickLO confirms the final amount on the next screen.',
                    style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (total > 0)
          const InfoBanner(
            icon: Icons.timer_outlined,
            title: 'We hold your tickets for 60 minutes while you pay',
            body: "On the next screen, transfer directly to the society's bank or wallet and upload your receipt.",
          )
        else
          const InfoBanner(
            tone: PillTone.success,
            icon: Icons.celebration_outlined,
            title: 'These tickets are free',
            body: 'They are ready the moment you confirm.',
          ),
        if (_cart.needsStudentCard) ...[
          const SizedBox(height: 10),
          const InfoBanner(
            tone: PillTone.warning,
            icon: Icons.badge_outlined,
            title: 'Student card required',
            body: 'Upload a photo with your payment and show the card at the gate.',
          ),
        ],
        if (_error != null) ...[const SizedBox(height: 12), ErrorBox(message: _error!)],
      ],
    );
  }

  Widget _line(String label, String value, {bool big = false, Color? color}) => Row(
    children: [
      Expanded(
        child: Text(label, style: (big ? context.text.titleLarge : context.text.bodyMedium)?.copyWith(color: color)),
      ),
      Text(value, style: (big ? context.text.titleLarge : context.text.titleSmall)?.copyWith(color: color)),
    ],
  );
}
