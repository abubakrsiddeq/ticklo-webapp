/// Thrown with a message that is safe to show to the user.
class AuthFailure implements Exception {
  AuthFailure(this.message, {this.code});
  final String message;
  final String? code;
  @override
  String toString() => message;
}
