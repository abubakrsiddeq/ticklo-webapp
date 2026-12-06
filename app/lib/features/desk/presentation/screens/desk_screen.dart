import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/desk/data/desk_repository.dart';
import 'package:ticklo/features/desk/domain/sale_promo.dart';
import 'package:ticklo/features/desk/domain/stock_ticket.dart';
import 'package:ticklo/features/desk/presentation/sale_sheet.dart';
import 'package:ticklo/features/scanner/domain/scan_guard.dart';
import 'package:ticklo/features/scanner/domain/scan_view.dart';
import 'package:ticklo/features/scanner/presentation/scan_feedback.dart';
import 'package:ticklo/features/scanner/presentation/widgets/scan_result_overlay.dart';
import 'package:ticklo/features/scanner/presentation/widgets/scanner_camera.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// At the desk (SAL-03, D-086): amber SELLING band, scan a paper ticket, pick
/// how it was paid, hand it over. Nobody goes in from this screen.
class DeskScreen extends ConsumerStatefulWidget {
  const DeskScreen({super.key, required this.eventId});
  final String eventId;

  @override
  ConsumerState<DeskScreen> createState() => _DeskScreenState();
}

class _DeskScreenState extends ConsumerState<DeskScreen> {
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  final _guard = ScanGuard();
  final _feedback = ScanFeedback();
  final _serial = TextEditingController();
  String _method = 'cash';
  bool _busy = false;
  ScanView? _result;
  ResultTone _tone = ResultTone.sale;
  String? _extra;
  Timer? _resultTimer;
  final List<SellOutcome> _recent = [];

  @override
  void initState() {
    super.initState();
    unawaited(WakelockPlus.enable().catchError((Object _) {}));
  }

  @override
  void dispose() {
    _resultTimer?.cancel();
    _serial.dispose();
    unawaited(_camera.dispose());
    unawaited(_feedback.dispose());
    unawaited(WakelockPlus.disable().catchError((Object _) {}));
    super.dispose();
  }

  void _show(SellOutcome o) {
    unawaited(o.ok ? _feedback.success() : _feedback.failure());
    _resultTimer?.cancel();
    setState(() {
      _tone = o.ok ? ResultTone.sale : ResultTone.fail;
      _extra = [
        ?o.serial,
        if (o.pricePaisa != null && !o.comp) formatPkr(o.pricePaisa!),
        if (o.promoCode != null && o.discountPaisa != null) '${o.promoCode} · ${formatPkr(o.discountPaisa!)} off',
      ].join(' · ');
      _result = ScanView(
        ok: o.ok,
        title: o.title,
        name: o.ok ? (o.comp ? 'Free pass' : 'Sold') : null,
        ticketType: o.ticketType,
        subtitle: o.body,
      );
    });
    _resultTimer = Timer(const Duration(seconds: 2), _close);
  }

  void _close() {
    _resultTimer?.cancel();
    if (mounted) setState(() => _result = null);
    _guard.release();
  }

  Future<void> _onCode(String code) async {
    if (_busy || !_guard.tryStart(code)) return;
    final repository = ref.read(deskRepositoryProvider);
    List<SalePromo> promos;
    try {
      promos = await repository.promosForQr(eventId: widget.eventId, token: code);
    } on DeskFailure catch (e) {
      _guard.forget(code);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      return;
    } on Object {
      _guard.forget(code);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Could not load promo codes. Try again.')));
      }
      return;
    }
    if (!mounted) return;
    final choice = await showSaleSheet(context, method: _method, promos: promos);
    if (!mounted) return;
    if (choice == null) {
      // Cancelled: ready for the next QR at once. The same QR stays ignored
      // for a few seconds so the sheet does not pop up again while it is
      // still in front of the camera (D-119).
      _guard.release();
      return;
    }
    setState(() {
      _busy = true;
      _method = choice.method;
    });
    var showed = false;
    try {
      final o = await repository.sellByQr(
        token: code,
        method: choice.method,
        comp: choice.comp,
        promoId: choice.promoId,
        buyerName: choice.buyerName,
        buyerPhone: choice.buyerPhone,
      );
      if (o.ok) _recent.insert(0, o);
      ref.invalidate(stockProvider(widget.eventId));
      if (!mounted) return;
      _show(o); // closing the result releases the guard
      showed = true;
    } on DeskFailure catch (e) {
      _guard.forget(code);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } on Object {
      _guard.forget(code);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not sell. Try again.')));
      }
    } finally {
      // No result on screen (failed or left the screen): free the scanner.
      if (!showed) _guard.release();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sellSerial() async {
    final n = parseSerial(_serial.text);
    if (n == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Type the serial, e.g. QWL-0042.')));
      return;
    }
    final choice = await showSaleSheet(context, method: _method, serial: _serial.text.trim().toUpperCase());
    if (choice == null) return;
    setState(() => _busy = true);
    try {
      final count = await ref
          .read(deskRepositoryProvider)
          .sellBySerial(eventId: widget.eventId, from: n, method: choice.method, comp: choice.comp);
      ref.invalidate(stockProvider(widget.eventId));
      final typed = _serial.text.trim().toUpperCase();
      _serial.clear();
      _show(SellOutcome(result: count > 0 ? 'ok' : 'already_sold', serial: typed, comp: choice.comp));
    } on DeskFailure catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stock = ref.watch(stockProvider(widget.eventId)).value ?? const <StockTicket>[];
    final sold = stock.where((t) => t.saleStatus == 'sold').toList();
    final left = stock.where((t) => t.saleStatus == 'in_stock').length;
    final money = sold.fold(0, (a, t) => a + t.amountPaisa);
    return Theme(
      data: buildTheme(Brightness.dark),
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: TickloColors.scannerBackground,
            body: Column(
              children: [
                Container(
                  color: TickloColors.warning,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 12, 12),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => context.pop(),
                            icon: const Icon(Icons.arrow_back, color: Colors.white),
                          ),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.point_of_sale_rounded, color: Colors.white, size: 20),
                                    SizedBox(width: 6),
                                    Text(
                                      'SELLING · Desk',
                                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17),
                                    ),
                                  ],
                                ),
                                Text(
                                  'Nobody goes in from this screen. Sell paper tickets only.',
                                  style: TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Material(
                            color: Colors.white,
                            shape: const StadiumBorder(),
                            child: InkWell(
                              customBorder: const StadiumBorder(),
                              onTap: () => context.pushReplacement(AppRoutes.eventDay),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                child: Text(
                                  'Switch job',
                                  style: TextStyle(color: TickloColors.navy, fontWeight: FontWeight.w700, fontSize: 12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Row(
                    children: [
                      Text(
                        '${sold.length} sold · ${formatPkr(money, freeLabel: 'Rs 0')}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      const Icon(Icons.phonelink_lock_outlined, size: 15, color: TickloColors.greenLight),
                      const SizedBox(width: 4),
                      const Text('Screen stays awake', style: TextStyle(color: TickloColors.greenLight, fontSize: 12)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      ScannerCamera(
                        controller: _camera,
                        onCode: _onCode,
                        checking: _busy,
                        frameColor: const Color(0xFFFFD8A8),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: TickloColors.scannerPanel,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('QR damaged? Type paper serial', style: context.text.labelMedium),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _serial,
                                    textCapitalization: TextCapitalization.characters,
                                    style: monoStyle(size: 15, color: TickloColors.navy),
                                    decoration: const InputDecoration(
                                      hintText: 'e.g. QWL-0042',
                                      fillColor: Colors.white,
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: TickloColors.warning,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(70, 48),
                                  ),
                                  onPressed: _busy ? null : _sellSerial,
                                  child: const Text('Open'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        child: ListTile(
                          leading: const Icon(Icons.receipt_long_outlined, color: TickloColors.navy),
                          title: const Text(
                            'My sales & cash in hand',
                            style: TextStyle(color: TickloColors.navy, fontWeight: FontWeight.w700),
                          ),
                          trailing: Text('$left left', style: const TextStyle(color: TickloColors.navy)),
                          onTap: () => context.push(AppRoutes.mySales(widget.eventId)),
                        ),
                      ),
                      if (_recent.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Sold on this phone',
                                style: TextStyle(color: TickloColors.navy, fontWeight: FontWeight.w700),
                              ),
                              const Divider(color: TickloColors.outlineVariant),
                              for (final o in _recent.take(5))
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Text(
                                    [
                                      ?o.serial,
                                      ?o.ticketType,
                                      o.comp ? 'Free pass' : (o.pricePaisa == null ? '' : formatPkr(o.pricePaisa!)),
                                    ].where((x) => x.isNotEmpty).join(' · '),
                                    style: monoStyle(size: 13, color: TickloColors.navy),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_result != null)
            Material(
              type: MaterialType.transparency,
              child: Stack(
                children: [
                  ScanResultOverlay(
                    view: _result!,
                    onClose: _close,
                    tone: _tone,
                    badge: _tone == ResultTone.sale ? 'SOLD' : null,
                    extra: _extra?.isEmpty ?? true ? null : _extra,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
