import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/ai_provider.dart';
import '../models/ai_recipe_exception.dart';
import '../models/fridge_item.dart';
import '../models/recipe_suggestion.dart';

// OpenAI API와 통신해서 레시피를 추천받는 전용 서비스입니다.
// HomeScreen이 직접 이 파일을 호출하지 않고, 반드시 FridgeController를 통해 사용합니다.
class OpenAiRecipeService {
  // 현재 냉장고 재료 목록을 OpenAI에 보내고 레시피 리스트를 돌려줍니다.
  Future<List<RecipeSuggestion>> generateRecipes({
    required List<FridgeItem> items,
    required String apiKey,
    required String model,
    String goal = '',
  }) async {
    // 실제로 AI에게 보낼 사용자 요청 문장을 만듭니다.
    final prompt = _buildPrompt(items, goal);

    // Chat Completions API로 요청합니다.
    // 여기서 model, apiKey, messages를 함께 보냅니다.
    final http.Response response;
    try {
      response = await http
          .post(
            Uri.parse('https://api.openai.com/v1/chat/completions'),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode(
              <String, dynamic>{
                'model': model,
                'response_format': <String, String>{'type': 'json_object'},
                'messages': <Map<String, String>>[
                  <String, String>{
                    'role': 'system',
                    'content':
                        '당신은 냉장고 재료를 보고 현실적인 요리 아이디어를 제안하는 셰프입니다. '
                            '반드시 JSON만 반환하세요. 형식은 {"recipes":[{"title":"",'
                            '"description":"","ingredients":[""],"steps":[""]}]}. '
                            'recipes는 3개 이하이며, 곧 유통기한이 끝나는 재료를 우선 사용하세요.',
                  },
                  <String, String>{
                    'role': 'user',
                    'content': prompt,
                  },
                ],
              },
            ),
          )
          .timeout(const Duration(seconds: 30));
    } on Exception {
      throw const AiRecipeException(
        code: AiRecipeErrorCode.requestFailed,
        provider: AiProvider.openai,
        message: 'OpenAI 서버에 연결할 수 없어요. 네트워크 상태를 확인해주세요.',
      );
    }

    // 200이 아니면 인증 오류, 모델명 오류, 사용량 초과 등이 있을 수 있습니다.
    if (response.statusCode != 200) {
      if (response.body.contains('invalid_api_key') ||
          response.body.contains('Incorrect API key') ||
          response.statusCode == 401) {
        throw const AiRecipeException(
          code: AiRecipeErrorCode.invalidApiKey,
          provider: AiProvider.openai,
          message: 'OpenAI API 키가 잘못되었습니다.',
        );
      }
      if (response.statusCode == 429) {
        throw const AiRecipeException(
          code: AiRecipeErrorCode.rateLimited,
          provider: AiProvider.openai,
          message: '무료 한도 초과 또는 요청 과다입니다. 잠시 후 다시 시도해주세요.',
        );
      }
      throw AiRecipeException(
        code: AiRecipeErrorCode.requestFailed,
        provider: AiProvider.openai,
        message: 'OpenAI 추천 요청에 실패했어요. (${response.statusCode})',
      );
    }

    // OpenAI 응답에서 실제 메시지 내용을 꺼내 JSON으로 해석합니다.
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = decoded['choices'] as List<dynamic>? ?? <dynamic>[];
    if (choices.isEmpty) {
      throw const AiRecipeException(
        code: AiRecipeErrorCode.invalidResponse,
        provider: AiProvider.openai,
        message: 'OpenAI 응답이 비어 있습니다.',
      );
    }

    final message =
        choices.first['message'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final content = message['content'];
    final rawJson = _normalizeContent(content);
    final parsed = jsonDecode(_extractJson(rawJson)) as Map<String, dynamic>;
    final recipes = (parsed['recipes'] as List<dynamic>? ?? <dynamic>[])
        .map((dynamic item) =>
            RecipeSuggestion.fromMap(item as Map<String, dynamic>))
        .toList();

    if (recipes.isEmpty) {
      throw const AiRecipeException(
        code: AiRecipeErrorCode.invalidResponse,
        provider: AiProvider.openai,
        message: 'OpenAI 추천 결과를 해석하지 못했습니다.',
      );
    }

    return recipes;
  }

  Future<int> predictExpiryDate({
    required String itemName,
    required String apiKey,
    required String model,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('https://api.openai.com/v1/chat/completions'),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode(
              <String, dynamic>{
                'model': model,
                'response_format': <String, String>{'type': 'json_object'},
                'messages': <Map<String, String>>[
                  <String, String>{
                    'role': 'system',
                    'content': '당신은 식품 위생 전문가입니다. 사용자가 입력한 식품의 일반적인 유통기한(구매일로부터 소비 가능한 일수)을 숫자로만 응답하세요. 반드시 {"days": 숫자} 형식의 JSON으로 답변하세요.',
                  },
                  <String, String>{
                    'role': 'user',
                    'content': '식품명: $itemName',
                  },
                ],
              },
            ),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) throw Exception('API 호출 실패');
      
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final content = decoded['choices'][0]['message']['content'];
      final parsed = jsonDecode(content) as Map<String, dynamic>;
      return parsed['days'] as int? ?? 7;
    } catch (e) {
      debugPrint('OpenAI 유통기한 예측 오류: $e');
      return 7; // 기본값
    }
  }

  // 냉장고 재료 목록을 사람이 읽는 문장으로 바꾸고,
  // 어떤 스타일의 레시피를 원하는지도 함께 적어 AI에 보냅니다.
  String _buildPrompt(List<FridgeItem> items, String goal) {
    final now = DateTime.now();
    final ingredientLines = items.map((FridgeItem item) {
      final expiry = item.daysUntilExpiry(now);
      final badge = expiry < 0 ? '이미 지남' : '$expiry일 남음';
      return '- ${item.name} (${item.quantity}${item.unit}, ${item.category}, $badge)';
    }).join('\n');

    final goalLine = goal.trim().isEmpty ? '특별 요청 없음' : goal.trim();

    return '''
다음 재료로 만들 수 있는 한식 또는 집밥 위주 레시피를 추천해주세요.
조건:
- 조리 난이도는 초중급
- 30분 내외로 만들 수 있으면 좋음
- 5일 미만 남은 재료를 우선 사용
- 겹치는 레시피 대신 서로 다른 스타일로 제안

사용 가능한 재료:
$ingredientLines

추가 요청:
$goalLine
''';
  }

  // API 버전에 따라 content가 문자열 하나일 수도 있고,
  // 여러 조각(block) 리스트일 수도 있어서 둘 다 처리합니다.
  String _normalizeContent(dynamic content) {
    if (content is String) {
      return content;
    }

    if (content is List<dynamic>) {
      return content
          .map((dynamic part) {
            if (part is Map<String, dynamic>) {
              return part['text']?.toString() ?? '';
            }
            return '';
          })
          .join();
    }

    return '';
  }

  // 모델이 설명 문장을 조금 섞어서 보내도,
  // 중괄호 범위를 찾아 JSON 부분만 잘라내기 위한 함수입니다.
  String _extractJson(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) {
      throw const AiRecipeException(
        code: AiRecipeErrorCode.invalidResponse,
        provider: AiProvider.openai,
        message: 'OpenAI JSON 응답을 찾지 못했습니다.',
      );
    }
    return raw.substring(start, end + 1);
  }
}
