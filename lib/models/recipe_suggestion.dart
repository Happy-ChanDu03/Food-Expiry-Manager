// OpenAI가 돌려준 레시피 1개를 담는 모델입니다.
// HomeScreen의 "AI 레시피 추천" 영역에서 이 데이터를 화면에 뿌립니다.
class RecipeSuggestion {
  RecipeSuggestion({
    required this.title,
    required this.description,
    required this.ingredients,
    required this.steps,
  });

  final String title;
  final String description;
  final List<String> ingredients;
  final List<String> steps;

  // OpenAI 응답 JSON을 화면에서 쓰기 쉬운 객체로 변환합니다.
  factory RecipeSuggestion.fromMap(Map<String, dynamic> map) {
    final ingredients = (map['ingredients'] as List<dynamic>? ?? <dynamic>[])
        .map((dynamic item) => item.toString())
        .toList();
    final steps = (map['steps'] as List<dynamic>? ?? <dynamic>[])
        .map((dynamic item) => item.toString())
        .toList();

    return RecipeSuggestion(
      title: map['title'] as String? ?? '추천 레시피',
      description: map['description'] as String? ?? '',
      ingredients: ingredients,
      steps: steps,
    );
  }
}
