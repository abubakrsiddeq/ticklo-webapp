import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/scanner/data/scanner_repository.dart';
import 'package:ticklo/features/scanner/domain/recent_entry.dart';
import 'package:ticklo/features/scanner/domain/scan_counts.dart';
import 'package:ticklo/features/scanner/domain/scan_guard.dart';
import 'package:ticklo/features/scanner/domain/scan_result.dart';
import 'package:ticklo/features/scanner/domain/scan_view.dart';
import 'package:ticklo/features/scanner/domain/scanner_failure.dart';
import 'package:ticklo/features/scanner/presentation/scan_feedback.dart';
import 'package:ticklo/features/scanner/presentation/scanner_providers.dart';
import 'package:ticklo/features/scanner/presentation/widgets/find_by_name_sheet.dart';
import 'package:ticklo/features/scanner/presentation/widgets/gate_sale_picker.dart';
import 'package:ticklo/features/scanner/presentation/widgets/just_let_in_list.dart';
import 'package:ticklo/features/scanner/presentation/widgets/scan_result_overlay.dart';
import 'package:ticklo/features/scanner/presentation/widgets/scanner_camera.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// The gate scanner (SCN-02..SCN-10), online only (D-104): every QR is sent
/// to the server, which checks the signature and lets each ticket in once.
/// The phone never decides on its own.
class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key, required this.eventId, this.sessionId});
  final String eventId;

  /// null = main gate, else a festival session (D-044).
  final String? sessionId;

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  static const _resultTime = Duration(seconds: 2); // SCN-07
  static const _countPoll = Duration(seconds: 15);

  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  final _guard = ScanGuard();
  final _feedback = ScanFeedback();

  ScanView? _result;
  Timer? _resultTimer;
  bool _checking = false;
  bool _offline = false;
  ScanCounts? _counts;
  List<RecentEntry> _recent = const [];
  String? _undoingId;
  String? _gateSale; // D-042, null = off
  Timer? _countTimer;
  Timer? _clock;
  RealtimeChannel? _channel;

  ScannerRepository get _repo => ref.read(scannerRepositoryProvider);
  String get _gateSaleKey => 'ticklo_gate_sale_${widget.eventId}';

  @override
  void initState() {
    super.initState();
    // The phone stays awake at the gate.
    unawaited(WakelockPlus.enable().catchError((Object _) {}));
    unawaited(_refreshCounts());
    _countTimer = Timer.periodic(_countPoll, (_) => _refreshCounts());
    // "Just let in" Undo buttons disappear after 2 minutes.
    _clock = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
    _listenForCheckins();
    unawaited(_loadGateSale());
  }

  @override
  void dispose() {
    _resultTimer?.cancel();
    _countTimer?.cancel();
    _clock?.cancel();
    final channel = _channel;
    if (channel != null) unawaited(ref.read(supabaseClientProvider).removeChannel(channel));
    unawaited(_camera.dispose());
    unawaited(_feedback.dispose());
    unawaited(WakelockPlus.disable().catchError((Object _) {}));
    super.dispose();
  }

  /// SCN-08: live count. Realtime when another phone checks someone in, plus polling.
  void _listenForCheckins() {
    _channel = ref
        .read(supabaseClientProvider)
        .channel('scan-count-${widget.eventId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'checkins',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'event_id', value: widget.eventId),
          callback: (_) => _refreshCounts(),
        )
        .subscribe();
  }

  Future<void> _refreshCounts() async {
    try {
      final counts = await _repo.counts(eventId: widget.eventId, sessionId: widget.sessionId);
      if (mounted) setState(() => _counts = counts ?? _counts);
    } on ScannerFailure catch (e) {
      if (mounted && e.kind == ScannerFailureKind.offline) setState(() => _offline = true);
    } on Object {
      // The count is a nice-to-have; scanning still works.
    }
  }

  Future<void> _loadGateSale() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_gateSaleKey);
      if (mounted && saved != null) setState(() => _gateSale = saved);
    } on Object {
      // Not remembered on this phone: starts as Off.
    }
  }

  Future<void> _setGateSale(String? method) async {
    setState(() => _gateSale = method);
    try {
      final prefs = await SharedPreferences.getInstance();
      method == null ? await prefs.remove(_gateSaleKey) : await prefs.setString(_gateSaleKey, method);
    } on Object {
      // Only for this session then.
    }
  }

  void _remember(RecentEntry entry) => setState(() => _recent = RecentEntry.add(_recent, entry));

  void _show(ScanView view) {
    unawaited(view.ok ? _feedback.success() : _feedback.failure());
    _resultTimer?.cancel();
    setState(() => _result = view);
    _resultTimer = Timer(_resultTime, _closeResult);
  }

  void _closeResult() {
    _resultTimer?.cancel();
    if (mounted) setState(() => _result = null);
    _guard.release();
  }

  /// SCN-03: every scan is checked on the server.
  Future<void> _onCode(String code) async {
    if (!_guard.tryStart(code)) return;
    setState(() => _checking = true);
    try {
      final res = await _repo.scan(token: code, eventId: widget.eventId, sessionId: widget.sessionId);
      if (!mounted) return;
      var view = describeScan(res);
      if (res.isOk && res.gateSold) view = view.withSubtitle(await _gateSaleNote(res));
      if (res.isOk && res.ticketId != null) {
        _remember(
          RecentEntry(
            ticketId: res.ticketId!,
            name: res.holderName ?? 'Ticket',
            ticketType: res.ticketType,
            at: DateTime.now(),
          ),
        );
      }
      setState(() => _offline = false);
      _show(view);
      unawaited(_refreshCounts());
    } on ScannerFailure catch (e) {
      _guard.forget(code); // the same QR can be tried again at once
      if (!mounted) return;
      setState(() => _offline = e.kind == ScannerFailureKind.offline);
      _show(switch (e.kind) {
        ScannerFailureKind.offline => ScanView.offline,
        ScannerFailureKind.serverOutdated => ScanView.serverOutdated,
        _ => ScanView.couldNotCheck,
      });
    } on Object {
      _guard.forget(code);
      if (mounted) _show(ScanView.couldNotCheck);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  /// D-042: an unsold paper ticket was just counted as sold at the gate.
  Future<String> _gateSaleNote(ScanResult res) async {
    final price = formatPkr(res.salePricePaisa ?? 0, freeLabel: 'Free');
    final method = _gateSale;
    if (method == null || res.ticketId == null) {
      return 'Paper ticket was not marked sold. Counted as sold ($price).';
    }
    try {
      final recorded = await _repo.recordGateSale(ticketId: res.ticketId!, method: method);
      return recorded
          ? 'Gate sale: collect $price (${gateSaleLabel(method)})'
          : 'Counted as sold ($price). Payment not recorded.';
    } on Object {
      return 'Counted as sold ($price). Payment not recorded.';
    }
  }

  void _toast(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  /// D-093: take back a check-in made by mistake; the ticket can be scanned again.
  Future<bool> _undo(String ticketId, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Undo the check-in for $name?'),
        content: const Text('Their ticket can be scanned again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Undo')),
        ],
      ),
    );
    if (ok != true || !mounted) return false;
    setState(() => _undoingId = ticketId);
    try {
      final stillSold = await _repo.undo(ticketId: ticketId, sessionId: widget.sessionId);
      if (!mounted) return true;
      setState(() => _recent = _recent.where((r) => r.ticketId != ticketId).toList());
      _guard.forgetAll();
      _toast('Undone: $name can be scanned again.${stillSold ? ' The paper ticket stays marked sold.' : ''}');
      unawaited(_refreshCounts());
      return true;
    } on ScannerFailure catch (e) {
      if (mounted) _toast(e.message);
      return false;
    } on Object {
      if (mounted) _toast('Could not undo. Check your internet.');
      return false;
    } finally {
      if (mounted) setState(() => _undoingId = null);
    }
  }

  Future<void> _openFindByName({required bool organizer}) async {
    _guard.forgetAll();
    await showModalBottomSheet<void>(
      backgroundColor: Colors.white,
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FindByNameSheet(
        eventId: widget.eventId,
        sessionId: widget.sessionId,
        organizer: organizer,
        onCheckedIn: (entry) {
          _remember(entry);
          unawaited(_refreshCounts());
        },
        onUndo: _undo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = ref.watch(scanEventProvider(widget.eventId)).value;
    final doors = ref.watch(scanDoorsProvider(widget.eventId)).value;
    final hasPrinted = ref.watch(eventHasPrintedProvider(widget.eventId)).value ?? false;
    final organizer = event?.isOrganizer ?? false;
    final session = widget.sessionId == null ? null : doors?.session(widget.sessionId!);
    final canSwitch = (doors?.count ?? 0) > 1;
    final now = DateTime.now();
    final undoable = _recent.where((r) => r.canUndo(organizer: organizer, now: now)).toList();
    final doorName = session?.name ?? 'Main Gate';
    const green = Color(0xFF006A36);

    return Theme(
      data: buildTheme(Brightness.dark),
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: TickloColors.scannerBackground,
            body: Column(
              children: [
                // D-086: green ENTRY band (red while offline: nothing can be checked)
                Container(
                  color: _offline ? const Color(0xFFBA1A1A) : green,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Back',
                            onPressed: () => context.pop(),
                            icon: const Icon(Icons.arrow_back, color: Colors.white),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      _offline ? Icons.wifi_off_rounded : Icons.verified_user_outlined,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        _offline ? 'No internet, scan nahi ho rahe' : 'ENTRY · $doorName',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 17,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  _offline
                                      ? 'Scanning is paused so duplicate tickets do not slip through.'
                                      : (session != null
                                            ? 'Only tickets that include this session'
                                            : 'People go in when the screen turns green'),
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          if (canSwitch && !_offline)
                            Material(
                              color: Colors.white,
                              shape: const StadiumBorder(),
                              child: InkWell(
                                customBorder: const StadiumBorder(),
                                onTap: () => context.replace(AppRoutes.scanDoors(widget.eventId, pick: true)),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                  child: Text(
                                    'Change door',
                                    style: TextStyle(
                                      color: TickloColors.navy,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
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
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _counts == null ? '- inside' : '${_counts!.checkedIn} / ${_counts!.total} inside',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const Spacer(),
                      const Icon(Icons.phonelink_lock_outlined, size: 15, color: TickloColors.greenLight),
                      const SizedBox(width: 4),
                      const Text('Screen stays awake', style: TextStyle(color: TickloColors.greenLight, fontSize: 12)),
                    ],
                  ),
                ),
                Expanded(
                  child: _offline
                      ? _OfflinePaused(counts: _counts, onRetry: _refreshCounts)
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          children: [
                            Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 480),
                                child: Stack(
                                  children: [
                                    ScannerCamera(controller: _camera, onCode: _onCode, checking: _checking),
                                    Positioned(
                                      bottom: 14,
                                      left: 0,
                                      right: 0,
                                      child: Center(
                                        child: ValueListenableBuilder(
                                          valueListenable: _camera,
                                          builder: (context, state, _) {
                                            final on = state.torchState == TorchState.on;
                                            return Material(
                                              color: on ? Colors.white : const Color(0xFF243447),
                                              shape: const StadiumBorder(),
                                              child: InkWell(
                                                customBorder: const StadiumBorder(),
                                                onTap: () => unawaited(_camera.toggleTorch()),
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.flashlight_on_outlined,
                                                        size: 16,
                                                        color: on ? TickloColors.navy : Colors.white,
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        on ? 'Flashlight: On' : 'Flashlight: Off',
                                                        style: TextStyle(
                                                          color: on ? TickloColors.navy : Colors.white,
                                                          fontWeight: FontWeight.w600,
                                                          fontSize: 12,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: TickloColors.navy,
                              ),
                              onPressed: () => _openFindByName(organizer: organizer),
                              icon: const Icon(Icons.person_search_outlined),
                              label: const Text('QR not working? Find by name'),
                            ),
                            if (hasPrinted) ...[
                              const SizedBox(height: 14),
                              GateSalePicker(method: _gateSale, onChanged: _setGateSale),
                            ],
                            const SizedBox(height: 14),
                            JustLetInList(
                              entries: undoable,
                              organizer: organizer,
                              undoingId: _undoingId,
                              onUndo: (e) => unawaited(_undo(e.ticketId, e.name)),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
          // SCN-04: over everything
          if (_result != null)
            Material(
              type: MaterialType.transparency,
              child: Stack(
                children: [ScanResultOverlay(view: _result!, onClose: _closeResult)],
              ),
            ),
        ],
      ),
    );
  }
}

/// Offline: scanning is paused (never green without the server, D-104).
class _OfflinePaused extends StatelessWidget {
  const _OfflinePaused({required this.counts, required this.onRetry});
  final ScanCounts? counts;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Spacer(),
          Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(color: Color(0xFFFFDAD6), shape: BoxShape.circle),
            child: const Icon(Icons.pause_circle_outline, size: 40, color: Color(0xFFBA1A1A)),
          ),
          const SizedBox(height: 16),
          const Text(
            'Gate scanning paused',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Reconnect to campus Wi-Fi or mobile data.${counts == null ? '' : ' Your count (${counts!.checkedIn} / ${counts!.total}) is saved safely.'}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
          const Spacer(),
          FilledButton(onPressed: onRetry, child: const Text('Retry connection')),
        ],
      ),
    );
  }
}
