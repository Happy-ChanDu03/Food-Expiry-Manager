import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/ai_provider.dart';
import '../models/ai_recipe_exception.dart';
import '../models/fridge_item.dart';
import '../models/recipe_suggestion.dart';

class GeminiRecipeService {
  Future<List<RecipeSuggestion>> generateRecipes({
    required List<FridgeItem> items,
    required String apiKey,
    required String model,
    String goal = '',
  }) async {
    final prompt = _buildPrompt(items, goal);

    final http.Response response;
    try {
      response = await http
          .post(
            Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
            ),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode(
              <String, dynamic>{
                'contents': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'parts': <Map<String, String>>[
                      <String, String>{
                        'text':
                            '당신은 냉장고 재료를 보고 현실적인 요리 아이디어를 제안하는 셰프입니다. '
                                '반드시 JSON만 반환하세요. 형식은 {"recipes":[{"title":"",'
                                '"description":"","ingredients":[""],"steps":[""]}]}. '
                                'recipes는 3개 이하이며, 곧 유통기한이 끝나는 재료를 우선 사용하세요.\n\n'
                                '$prompt',
                      },
                    ],
                  },
                ],
                'generationConfig': <String, dynamic>{
                  'responseMimeType': 'application/json',
                },
              },
            ),
          )
          .timeout(const Duration(seconds: 30));
    } on Exception {
      throw const AiRecipeException(
        code: AiRecipeErrorCode.requestFailed,
        provider: AiProvider.gemini,
        message: 'Gemini 서버에 연결할 수 없어요. 네트워크 상태를 확인해주세요.',
      );
    }

    if (response.statusCode != 200) {
      final body = response.body;
      if (response.statusCode == 429) {
        throw const AiRecipeException(
          code: AiRecipeErrorCode.rateLimited,
          provider: AiProvider.gemini,
          message: '무료 한도 초과 또는 요청 과다입니다. 잠시 후 다시 시도해주세요.',
        );
      }
      if (body.contains('API key') ||
          body.contains('API_KEY') ||
          body.contains('authentication') ||
          response.statusCode == 401 ||
          response.statusCode == 403) {
        throw const AiRecipeException(
          code: AiRecipeErrorCode.invalidApiKey,
          provider: AiProvider.gemini,
          message: 'Gemini API 키가 잘못되었습니다.',
        );
      }
      throw AiRecipeException(
        code: AiRecipeErrorCode.requestFailed,
        provider: AiProvider.gemini,
        message: 'Gemini 추천 요청에 실패했어요. (${response.statusCode})',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>? ?? <dynamic>[];
    if (candidates.isEmpty) {
      throw const AiRecipeException(
        code: AiRecipeErrorCode.invalidResponse,
        provider: AiProvider.gemini,
        message: 'Gemini 응답이 비어 있습니다.',
      );
    }

    final candidate = candidates.first as Map<String, dynamic>;
    final content = candidate['content'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final parts = content['parts'] as List<dynamic>? ?? <dynamic>[];
    final rawText = parts
        .map((dynamic part) => (part as Map<String, dynamic>)['text']?.toString() ?? '')
        .join();

    final parsed = jsonDecode(_extractJson(rawText)) as Map<String, dynamic>;
    final recipes = (parsed['recipes'] as List<dynamic>? ?? <dynamic>[])
        .map((dynamic item) =>
            RecipeSuggestion.fromMap(item as Map<String, dynamic>))
        .toList();

    if (recipes.isEmpty) {
      throw const AiRecipeException(
        code: AiRecipeErrorCode.invalidResponse,
        provider: AiProvider.gemini,
        message: 'Gemini 추천 결과를 해석하지 못했습니다.',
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
            Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
            ),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode(
              <String, dynamic>{
                'contents': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'parts': <Map<String, String>>[
                      <String, String>{
                        'text': '당신은 식품 위생 전문가입니다. 사용자가 입력한 식품의 일반적인 유통기한(구매일로부터 소비 가능한 일수)을 숫자로만 응답하세요. 반드시 {"days": 숫자} 형식의 JSON으로 답변하세요. 식품명: $itemName',
                      },
                    ],
                  },
                ],
                'generationConfig': <String, dynamic>{
                  'responseMimeType': 'application/json',
                },
              },
            ),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) throw Exception('API 호출 실패');

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final rawText = decoded['candidates'][0]['content']['parts'][0]['text'];
      final parsed = jsonDecode(_extractJson(rawText)) as Map<String, dynamic>;
      return parsed['days'] as int? ?? 7;
    } catch (e) {
      debugPrint('Gemini 유통기한 예측 오류: $e');
      return 7;
    }
  }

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

  String _extractJson(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) {
      throw const AiRecipeException(
        code: AiRecipeErrorCode.invalidResponse,
        provider: AiProvider.gemini,
        message: 'Gemini JSON 응답을 찾지 못했습니다.',
      );
    }
    return raw.substring(start, end + 1);
  }
}
