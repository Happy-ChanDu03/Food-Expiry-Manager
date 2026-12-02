import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/recipe_suggestion.dart';

class RecipeDetailSheet extends StatelessWidget {
  const RecipeDetailSheet({
    super.key,
    required this.recipe,
    this.currentIngredients = const [],
  });

  final RecipeSuggestion recipe;
  final List<String> currentIngredients;

  Future<void> _launchSearch(String platform) async {
    final query = Uri.encodeComponent('${recipe.title} 레시피');
    Uri url;
    if (platform == 'youtube') {
      url = Uri.parse('https://www.youtube.com/results?search_query=$query');
    } else {
      url = Uri.parse('https://search.naver.com/search.naver?query=$query');
    }

    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw Exception('Could not launch $url');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                recipe.title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F766E),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                recipe.description,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
              ),
              const Divider(height: 32),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    const Text('필요한 재료', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(
                      '* 빨간색 재료는 현재 냉장고에 없는 재료입니다.',
                      style: TextStyle(fontSize: 12, color: Colors.red.shade400),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: recipe.ingredients.map((ing) {
                        // 냉장고에 있는 재료인지 확인 (간단한 포함 관계 확인)
                        final isOwned = currentIngredients.any((myIng) => ing.contains(myIng) || myIng.contains(ing));
                        
                        return Chip(
                          label: Text(
                            ing,
                            style: TextStyle(
                              color: isOwned ? Colors.black87 : Colors.red.shade900,
                              fontWeight: isOwned ? FontWeight.normal : FontWeight.bold,
                            ),
                          ),
                          backgroundColor: isOwned ? Colors.orange.shade50 : Colors.red.shade50,
                          side: isOwned ? BorderSide.none : BorderSide(color: Colors.red.shade200),
                          avatar: isOwned ? null : Icon(Icons.warning_amber_rounded, size: 16, color: Colors.red.shade400),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 32),
                    const Text('조리 순서', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    ...recipe.steps.asMap().entries.map((entry) {
                      final idx = entry.key + 1;
                      final step = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: const Color(0xFF0F766E),
                              child: Text('$idx', style: const TextStyle(color: Colors.white, fontSize: 12)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text(step, style: const TextStyle(fontSize: 15, height: 1.5))),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 20),
                    const Text('더 자세한 정보를 원하시나요?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _launchSearch('youtube'),
                            icon: const Icon(Icons.play_circle_fill, color: Colors.red),
                            label: const Text('유튜브 검색'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black87,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _launchSearch('blog'),
                            icon: const Icon(Icons.search, color: Colors.green),
                            label: const Text('블로그 검색'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black87,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
