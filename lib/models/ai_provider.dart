enum AiProvider {
  openai,
  gemini,
  deepseek,
}

extension AiProviderLabel on AiProvider {
  String get label {
    switch (this) {
      case AiProvider.openai:
        return 'OpenAI';
      case AiProvider.gemini:
        return 'Gemini';
      case AiProvider.deepseek:
        return 'DeepSeek';
    }
  }
}
