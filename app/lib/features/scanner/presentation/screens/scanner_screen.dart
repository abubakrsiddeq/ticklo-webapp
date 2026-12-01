import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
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
import 'package:ticklo/features/scanner/presentation/widgets/scanner_offline_bar.dart';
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
    final user = ref.watch(currentUserProvider);
    final organizer = event?.isOrganizer ?? false;
    final session = widget.sessionId == null ? null : doors?.session(widget.sessionId!);
    final canSwitch = (doors?.count ?? 0) > 1;
    final now = DateTime.now();
    final undoable = _recent.where((r) => r.canUndo(organizer: organizer, now: now)).toList();
    final scannerName = (user?.userMetadata?['full_name'] as String?) ?? user?.email ?? '';
    final doorName = session?.name ?? (canSwitch ? 'Main gate' : null);

    return Theme(
      data: buildTheme(Brightness.dark),
      child: Stack(
        children: [
          Scaffold(
            appBar: AppBar(
              title: Text(doorName ?? 'Scan tickets'),
              actions: [
                IconButton(
                  tooltip: 'Flashlight',
                  icon: const Icon(Icons.flashlight_on_outlined),
                  onPressed: () => unawaited(_camera.toggleTorch()),
                ),
              ],
            ),
            body: Stack(
              children: [
                ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    // D-086: green "Entry" band, this phone lets people in
                    Container(
                      color: const Color(0xFF16A34A),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      child: const Text(
                        'ENTRY · this phone lets people in',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, letterSpacing: 1),
                      ),
                    ),
                    if (_offline) const ScannerOfflineBar(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  event?.name ?? '',
                                  style: Theme.of(context).textTheme.titleMedium,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'Signed in as $scannerName',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Semantics(
                            liveRegion: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  _counts == null ? '-' : '${_counts!.checkedIn}/${_counts!.total}',
                                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                Text(
                                  'inside · ${_counts?.percent ?? 0}%',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: ScannerCamera(controller: _camera, onCode: _onCode, checking: _checking),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (hasPrinted) ...[
                            GateSalePicker(method: _gateSale, onChanged: _setGateSale),
                            const SizedBox(height: 16),
                          ],
                          JustLetInList(
                            entries: undoable,
                            organizer: organizer,
                            undoingId: _undoingId,
                            onUndo: (e) => unawaited(_undo(e.ticketId, e.name)),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => _openFindByName(organizer: organizer),
                            icon: const Icon(Icons.checklist),
                            label: const Text('QR not working? Find by name'),
                          ),
                          if (canSwitch) ...[
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () => context.replace(AppRoutes.scanDoors(widget.eventId, pick: true)),
                              child: const Text('Change door'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // SCN-04: over everything, also the top bar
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
