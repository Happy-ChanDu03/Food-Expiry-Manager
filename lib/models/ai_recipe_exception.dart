import 'ai_provider.dart';

enum AiRecipeErrorCode {
  invalidApiKey,
  rateLimited,
  requestFailed,
  invalidResponse,
}

class AiRecipeException implements Exception {
  const AiRecipeException({
    required this.code,
    required this.provider,
    required this.message,
  });

  final AiRecipeErrorCode code;
  final AiProvider provider;
  final String message;

  bool get isInvalidApiKey => code == AiRecipeErrorCode.invalidApiKey;
  bool get isRateLimited => code == AiRecipeErrorCode.rateLimited;

  @override
  String toString() => message;
}
