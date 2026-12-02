import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../fireBaseDB/auth_service.dart';
import '../fireBaseDB/food_db_service.dart';
import '../services/local_storage_service.dart';

class AuthController extends ChangeNotifier {
  AuthController({
    required LocalStorageService storageService,
    required AuthService authService,
    required FoodDbService foodDbService,
  })  : _storageService = storageService,
        _authService = authService,
        _foodDbService = foodDbService;

  final LocalStorageService _storageService;
  final AuthService _authService;
  final FoodDbService _foodDbService;

  User? _currentUser;
  bool _isReady = false;

  bool get isReady => _isReady;
  bool get isLoggedIn => _currentUser != null;
  User? get currentUser => _currentUser;
  String? get userId => _currentUser?.uid;

  Future<void> load() async {
    _currentUser = _authService.getCurrentUser();
    _isReady = true;
    notifyListeners();
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    if (password != confirmPassword) {
      throw Exception('비밀번호 확인이 일치하지 않습니다.');
    }

    final user = await _authService.signUp(email, password);
    if (user == null) {
      throw Exception('회원가입에 실패했습니다.');
    }

    await user.updateDisplayName(name);
    await user.reload(); 
    _currentUser = FirebaseAuth.instance.currentUser;
    
    notifyListeners();
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    final user = await _authService.signIn(email, password);
    if (user == null) {
      throw Exception('이메일 또는 비밀번호가 올바르지 않습니다.');
    }

    _currentUser = user;
    notifyListeners();
  }

  Future<void> logout() async {
    await _authService.signOut();
    _currentUser = null;
    notifyListeners();
  }

  Future<void> withdraw() async {
    final uid = _currentUser?.uid;
    if (uid == null) return;

    try {
      // 1. DB 데이터 삭제
      await _foodDbService.deleteAllUserData(uid);
      // 2. 계정 삭제
      await _authService.deleteAccount();
      // 3. 상태 초기화
      _currentUser = null;
      notifyListeners();
    } catch (e) {
      debugPrint('회원 탈퇴 중 오류 발생: $e');
      rethrow;
    }
  }

  Future<void> updateProfile({
    required String name,
    String? birthday,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('로그인이 필요합니다.');
    }

    // 1. 이름 업데이트 수행
    await user.updateDisplayName(name);
    
    // 2. 중요: 서버 상태를 기기로 동기화
    await user.reload();
    
    // 3. 최신 정보를 다시 가져와 멤버 변수 업데이트
    _currentUser = FirebaseAuth.instance.currentUser;
    
    // 4. 즉시 알림
    notifyListeners();
  }
}
