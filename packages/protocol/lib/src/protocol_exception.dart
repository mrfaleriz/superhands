/// Error thrown when decoding or validating a SuperHands protocol payload.
class ProtocolException implements Exception {
  const ProtocolException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'ProtocolException($code): $message';
}
