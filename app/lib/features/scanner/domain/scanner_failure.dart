/// Why a scanner action did not reach a result. The message is safe to show.
class ScannerFailure implements Exception {
  const ScannerFailure(this.kind, this.message);

  final ScannerFailureKind kind;
  final String message;

  @override
  String toString() => message;
}

enum ScannerFailureKind {
  /// No connection: the scanner only works online (D-104).
  offline,

  /// The server refused with a reason (e.g. undo after 2 minutes).
  refused,

  /// The server does not have this feature yet (Edge Function not deployed).
  serverOutdated,

  /// Anything else.
  unknown,
}
