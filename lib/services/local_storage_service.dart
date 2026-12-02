import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/ai_provider.dart';
import '../models/fridge_item.dart';

// 앱에서 저장해둘 AI 관련 설정 묶음입니다.
// 현재는 OpenAI API 키, 모델명, 식품안전나라 API 키를 저장합니다.
class AiSettings {
  const AiSettings({
    required this.provider,
    required this.openAiApiKey,
    required this.openAiModel,
    required this.geminiApiKey,
    required this.geminiModel,
    required this.foodSafetyApiKey,
  });

  final AiProvider provider;
  final String openAiApiKey;
  final String openAiModel;
  final String geminiApiKey;
  final String geminiModel;
  final String foodSafetyApiKey;
}

// 휴대폰 내부에 간단한 데이터를 저장하는 서비스입니다.
// 화면은 이 파일을 직접 부르지 않고, 반드시 FridgeController를 통해 사용합니다.
class LocalStorageService {
  static const _itemsKey = 'fridge_items';
  static const _providerKey = 'ai_provider';
  static const _openAiApiKeyKey = 'openai_api_key';
  static const _openAiModelKey = 'openai_model';
  static const _geminiApiKeyKey = 'gemini_api_key';
  static const _geminiModelKey = 'gemini_model';
  static const _foodSafetyApiKeyKey = 'food_safety_api_key';
  static const _defaultOpenAiModel = 'gpt-5-mini';
  static const _defaultGeminiModel = 'gemini-3.1-flash-lite';
  static const _defaultFoodSafetyApiKey = String.fromEnvironment(
    'FOOD_SAFETY_API_KEY',
    defaultValue: '',
  );

  // 저장된 재료 목록을 읽어옵니다.
  // 문자열 리스트를 FridgeItem 객체 리스트로 복원합니다.
  Future<List<FridgeItem>> loadItems() async {
    final prefs = await SharedPreferences.getInstance();
    final rawItems = prefs.getStringList(_itemsKey) ?? <String>[];

    return rawItems
        .map((String item) => FridgeItem.fromJson(item))
        .toList(growable: false);
  }

  // 현재 재료 목록 전체를 덮어써서 저장합니다.
  Future<void> saveItems(List<FridgeItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = items.map((FridgeItem item) => item.toJson()).toList();
    await prefs.setStringList(_itemsKey, encoded);
  }

  // 저장된 API 키와 모델명을 읽어옵니다.
  Future<AiSettings> loadAiSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final storedFoodSafetyApiKey = prefs.getString(_foodSafetyApiKeyKey);
    final rawProvider = prefs.getString(_providerKey) ?? AiProvider.openai.name;

    return AiSettings(
      provider: AiProvider.values.byName(rawProvider),
      openAiApiKey: prefs.getString(_openAiApiKeyKey) ?? '',
      openAiModel: prefs.getString(_openAiModelKey) ?? _defaultOpenAiModel,
      geminiApiKey: prefs.getString(_geminiApiKeyKey) ?? '',
      geminiModel: prefs.getString(_geminiModelKey) ?? _defaultGeminiModel,
      foodSafetyApiKey:
          storedFoodSafetyApiKey?.trim() ?? _defaultFoodSafetyApiKey,
    );
  }

  // AI 설정을 저장합니다.
  Future<void> saveAiSettings({
    required AiProvider provider,
    required String openAiApiKey,
    required String openAiModel,
    required String geminiApiKey,
    required String geminiModel,
    required String foodSafetyApiKey,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_providerKey, provider.name);
    await prefs.setString(_openAiApiKeyKey, openAiApiKey);
    await prefs.setString(_openAiModelKey, openAiModel);
    await prefs.setString(_geminiApiKeyKey, geminiApiKey);
    await prefs.setString(_geminiModelKey, geminiModel);
    await prefs.setString(_foodSafetyApiKeyKey, foodSafetyApiKey);
  }

  // 현재 재료 목록을 사람이 읽기 쉬운 JSON 문자열로 바꾸는 보조 함수입니다.
  // 지금 화면에서는 직접 쓰지 않지만, 나중에 내보내기 기능을 만들 때 사용할 수 있습니다.
  String exportItems(List<FridgeItem> items) {
    final maps = items.map((FridgeItem item) => item.toMap()).toList();
    return const JsonEncoder.withIndent('  ').convert(maps);
  }
}
