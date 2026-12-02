import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/auth_controller.dart';
import '../controllers/fridge_controller.dart';
import '../models/ai_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key, 
    required this.authController,
    required this.fridgeController,
  });

  final AuthController authController;
  final FridgeController fridgeController;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  
  // AI 설정용 컨트롤러
  late AiProvider _aiProvider;
  late final TextEditingController _openAiApiKeyCtrl;
  late final TextEditingController _openAiModelCtrl;
  late final TextEditingController _geminiApiKeyCtrl;
  late final TextEditingController _geminiModelCtrl;
  late final TextEditingController _foodSafetyApiKeyCtrl;

  DateTime? _birthday;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final user = widget.authController.currentUser;
    _nameCtrl = TextEditingController(text: user?.displayName ?? '');
    
    final fc = widget.fridgeController;
    _aiProvider = fc.aiProvider;
    _openAiApiKeyCtrl = TextEditingController(text: fc.openAiApiKey);
    _openAiModelCtrl = TextEditingController(text: fc.openAiModel);
    _geminiApiKeyCtrl = TextEditingController(text: fc.geminiApiKey);
    _geminiModelCtrl = TextEditingController(text: fc.geminiModel);
    _foodSafetyApiKeyCtrl = TextEditingController(text: fc.foodSafetyApiKey);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _openAiApiKeyCtrl.dispose();
    _openAiModelCtrl.dispose();
    _geminiApiKeyCtrl.dispose();
    _geminiModelCtrl.dispose();
    _foodSafetyApiKeyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authController.currentUser;
    final initial = (user?.displayName?.isNotEmpty == true) ? user!.displayName![0].toUpperCase() : '?';

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text('프로필 및 AI 설정'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: CircleAvatar(
                    radius: 44,
                    backgroundColor: const Color(0xFF0F766E),
                    child: Text(
                      initial,
                      style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                _SectionLabel(label: '기본 정보'),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: '닉네임', prefixIcon: Icon(Icons.person_outline)),
                  validator: (v) => (v == null || v.trim().length < 2) ? '2글자 이상 입력해주세요.' : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  initialValue: user?.email ?? '',
                  readOnly: true,
                  decoration: InputDecoration(
                    labelText: '이메일',
                    prefixIcon: const Icon(Icons.email_outlined),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                  ),
                ),
                const SizedBox(height: 32),

                _SectionLabel(label: 'AI 서비스 설정'),
                const SizedBox(height: 12),
                SegmentedButton<AiProvider>(
                  segments: const [
                    ButtonSegment(value: AiProvider.openai, label: Text('OpenAI')),
                    ButtonSegment(value: AiProvider.gemini, label: Text('Gemini')),
                  ],
                  selected: {_aiProvider},
                  onSelectionChanged: (val) => setState(() => _aiProvider = val.first),
                ),
                const SizedBox(height: 20),
                if (_aiProvider == AiProvider.openai) ...[
                  TextFormField(
                    controller: _openAiApiKeyCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'OpenAI API Key', hintText: 'sk-...'),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _openAiModelCtrl,
                    decoration: const InputDecoration(labelText: 'OpenAI 모델명', hintText: 'gpt-5-mini'),
                  ),
                ] else ...[
                  TextFormField(
                    controller: _geminiApiKeyCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Gemini API Key', hintText: 'AIza...'),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _geminiModelCtrl,
                    decoration: const InputDecoration(labelText: 'Gemini 모델명', hintText: 'gemini-3.1-flash-lite'),
                  ),
                ],
                const SizedBox(height: 18),
                TextFormField(
                  controller: _foodSafetyApiKeyCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: '식품안전나라 API Key',
                    hintText: '바코드 자동 조회용 인증키',
                  ),
                ),
                const SizedBox(height: 32),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _isSaving ? null : _saveAllSettings,
                    child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text('모든 설정 저장'),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _logout,
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: const BorderSide(color: Colors.red)),
                    icon: const Icon(Icons.logout),
                    label: const Text('로그아웃'),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: _isSaving ? null : _confirmWithdrawal,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.blue.shade700,
                    ),
                    child: const Text(
                      '회원 탈퇴',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmWithdrawal() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('회원 탈퇴'),
        content: const Text(
          '정말로 탈퇴하시겠습니까?\n탈퇴 시 냉장고에 등록된 모든 데이터가 영구적으로 삭제되며 복구할 수 없습니다.',
          style: TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('탈퇴하기'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => _isSaving = true);
      try {
        await widget.authController.withdraw();
        if (mounted) {
          _showMessage('회원 탈퇴가 완료되었습니다.');
          Navigator.pop(context); // 프로필 화면 닫기 -> AuthGate가 로그인 화면으로 전환
        }
      } catch (e) {
        if (mounted) {
          String message = '탈퇴 처리 중 오류가 발생했습니다.';
          if (e.toString().contains('requires-recent-login')) {
            message = '보안을 위해 재로그인 후 다시 시도해주세요.';
          }
          _showMessage(message);
        }
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _saveAllSettings() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      // 1. 프로필 정보 저장
      await widget.authController.updateProfile(name: _nameCtrl.text);
      
      // 2. AI 설정 저장
      await widget.fridgeController.saveAiSettings(
        provider: _aiProvider,
        openAiApiKey: _openAiApiKeyCtrl.text,
        openAiModel: _openAiModelCtrl.text,
        geminiApiKey: _geminiApiKeyCtrl.text,
        geminiModel: _geminiModelCtrl.text,
        foodSafetyApiKey: _foodSafetyApiKeyCtrl.text,
      );
      
      if (mounted) _showMessage('설정이 저장되었습니다.');
    } catch (e) {
      if (mounted) _showMessage('저장 실패: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('로그아웃'),
        content: const Text('정말로 로그아웃 하시겠습니까?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: Colors.red), child: const Text('로그아웃')),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.authController.logout();
      if (mounted) Navigator.pop(context);
    }
  }

  void _showMessage(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    return Text(label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700));
  }
}
