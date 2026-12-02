import 'package:flutter/material.dart';
import '../controllers/fridge_controller.dart';
import '../models/ai_provider.dart';

class AiSettingsSheet extends StatefulWidget {
  const AiSettingsSheet({
    super.key,
    required this.controller,
  });

  final FridgeController controller;

  @override
  State<AiSettingsSheet> createState() => _AiSettingsSheetState();
}

class _AiSettingsSheetState extends State<AiSettingsSheet> {
  final _formKey = GlobalKey<FormState>();
  late AiProvider _provider;
  late final TextEditingController _openAiApiKeyController;
  late final TextEditingController _openAiModelController;
  late final TextEditingController _geminiApiKeyController;
  late final TextEditingController _geminiModelController;
  late final TextEditingController _foodSafetyApiKeyController;

  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    _provider = c.aiProvider;
    _openAiApiKeyController = TextEditingController(text: c.openAiApiKey);
    _openAiModelController = TextEditingController(text: c.openAiModel);
    _geminiApiKeyController = TextEditingController(text: c.geminiApiKey);
    _geminiModelController = TextEditingController(text: c.geminiModel);
    _foodSafetyApiKeyController = TextEditingController(text: c.foodSafetyApiKey);
  }

  @override
  void dispose() {
    _openAiApiKeyController.dispose();
    _openAiModelController.dispose();
    _geminiApiKeyController.dispose();
    _geminiModelController.dispose();
    _foodSafetyApiKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 20),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'AI 설정',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text('OpenAI 또는 Gemini 중 하나를 골라 레시피 추천에 사용할 수 있어요.'),
              const SizedBox(height: 16),
              SegmentedButton<AiProvider>(
                segments: const <ButtonSegment<AiProvider>>[
                  ButtonSegment<AiProvider>(
                    value: AiProvider.openai,
                    label: Text('OpenAI'),
                  ),
                  ButtonSegment<AiProvider>(
                    value: AiProvider.gemini,
                    label: Text('Gemini'),
                  ),
                ],
                selected: <AiProvider>{_provider},
                onSelectionChanged: (Set<AiProvider> value) {
                  setState(() => _provider = value.first);
                },
              ),
              const SizedBox(height: 20),
              if (_provider == AiProvider.openai) ...<Widget>[
                TextFormField(
                  controller: _openAiApiKeyController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'OpenAI API Key',
                    hintText: 'sk-...',
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _openAiModelController,
                  decoration: const InputDecoration(
                    labelText: 'OpenAI 모델명',
                    hintText: 'gpt-5-mini',
                  ),
                  validator: (String? value) {
                    if (_provider == AiProvider.openai &&
                        (value == null || value.trim().isEmpty)) {
                      return 'OpenAI 모델명을 입력해주세요.';
                    }
                    return null;
                  },
                ),
              ] else ...<Widget>[
                TextFormField(
                  controller: _geminiApiKeyController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Gemini API Key',
                    hintText: 'AIza...',
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _geminiModelController,
                  decoration: const InputDecoration(
                    labelText: 'Gemini 모델명',
                    hintText: 'gemini-3.1-flash-lite',
                  ),
                  validator: (String? value) {
                    if (_provider == AiProvider.gemini &&
                        (value == null || value.trim().isEmpty)) {
                      return 'Gemini 모델명을 입력해주세요.';
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 18),
              TextFormField(
                controller: _foodSafetyApiKeyController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: '식품안전나라 API Key',
                  hintText: '바코드 자동 조회용 인증키',
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '언제든 다른 API 키로 바꿔 저장할 수 있어요. 저장 후 즉시 새 설정으로 추천이 동작합니다.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: const Text('설정 저장'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    await widget.controller.saveAiSettings(
      provider: _provider,
      openAiApiKey: _openAiApiKeyController.text.trim(),
      openAiModel: _openAiModelController.text.trim(),
      geminiApiKey: _geminiApiKeyController.text.trim(),
      geminiModel: _geminiModelController.text.trim(),
      foodSafetyApiKey: _foodSafetyApiKeyController.text.trim(),
    );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}
