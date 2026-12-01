import 'dart:async';

import 'package:flutter/material.dart';

/// PAY-02: "Tickets held for 42:10". When it reaches zero, [onExpired] runs
/// once (the screen reloads the order and shows "Hold expired").
class HoldTimer extends StatefulWidget {
  const HoldTimer({super.key, required this.until, required this.onExpired});
  final DateTime until;
  final VoidCallback onExpired;

  @override
  State<HoldTimer> createState() => _HoldTimerState();
}

class _HoldTimerState extends State<HoldTimer> {
  Timer? _timer;
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (!_fired && !widget.until.isAfter(DateTime.now())) {
        _fired = true;
        widget.onExpired();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.until.difference(DateTime.now());
    final secs = left.isNegative ? 0 : left.inSeconds;
    final text = '${(secs ~/ 60).toString().padLeft(2, '0')}:${(secs % 60).toString().padLeft(2, '0')}';
    final urgent = secs < 10 * 60;
    final color = urgent ? Theme.of(context).colorScheme.error : const Color(0xFF8A5A00);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(Icons.timer_outlined, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Your tickets are held for $text. Pay and upload the screenshot before the time runs out.',
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
