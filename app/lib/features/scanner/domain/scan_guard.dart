/// Stops the camera from sending the same QR again and again while it is in
/// view: one scan at a time, and the same code is ignored for 5 seconds
/// (same as the web scanner).
class ScanGuard {
  ScanGuard({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const sameCodeCooldown = Duration(seconds: 5);

  final DateTime Function() _clock;
  final _lastSeen = <String, DateTime>{};
  bool _busy = false;

  bool get isBusy => _busy;

  /// True when this code should be checked now; then the guard is busy until
  /// [release] is called.
  bool tryStart(String code) {
    if (_busy) return false;
    final now = _clock();
    final last = _lastSeen[code];
    if (last != null && now.difference(last) < sameCodeCooldown) return false;
    _busy = true;
    _lastSeen[code] = now;
    return true;
  }

  /// Ready for the next scan (result closed).
  void release() => _busy = false;

  /// Lets this code be scanned again at once (the check failed on the network).
  void forget(String code) => _lastSeen.remove(code);

  /// After an Undo the same QR must work straight away.
  void forgetAll() => _lastSeen.clear();
}
