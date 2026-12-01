import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// SCN-05: a sound and a vibration so volunteers notice the result in a noisy
/// crowd. Same notes as the web (two high beeps = OK, one low buzz = no).
class ScanFeedback {
  ScanFeedback() {
    // Plays over other audio briefly and does not stop the user's music for long.
    unawaited(_player.setReleaseMode(ReleaseMode.stop));
  }

  final _player = AudioPlayer();

  Future<void> success() async {
    unawaited(HapticFeedback.mediumImpact());
    await _play('sounds/scan-ok.wav');
  }

  Future<void> failure() async {
    unawaited(_buzzTwice());
    await _play('sounds/scan-fail.wav');
  }

  Future<void> _buzzTwice() async {
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    await HapticFeedback.heavyImpact();
  }

  Future<void> _play(String asset) async {
    try {
      await _player.stop();
      await _player.play(AssetSource(asset));
    } on Object {
      // No sound on this phone (silent mode, no audio): the colour still shows.
    }
  }

  Future<void> dispose() => _player.dispose();
}
