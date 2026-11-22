/// An error from the Gemini integration with a message safe to show to users.
class GeminiException implements Exception {
  final String message;

  const GeminiException(this.message);

  @override
  String toString() => message;
}
