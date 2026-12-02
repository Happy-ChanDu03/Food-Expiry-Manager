import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  // 파이어베이스 인증 서버와 통신하는 전용 통로
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // 1. 회원가입 기능
  Future<User?> signUp(String email, String password) async {
    try {
      UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return credential.user;
    } catch (e) {
      debugPrint('회원가입 실패: $e');
      return null;
    }
  }

  // 2. 로그인 기능
  Future<User?> signIn(String email, String password) async {
    try {
      UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return credential.user;
    } catch (e) {
      debugPrint('로그인 실패: $e');
      return null;
    }
  }

  // 3. 로그아웃 기능
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // 4. 회원 탈퇴 기능
  Future<void> deleteAccount() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await user.delete();
      }
    } catch (e) {
      debugPrint('회원 탈퇴 실패: $e');
      rethrow;
    }
  }

  // 5. 현재 로그인한 유저 정보 확인하기
  User? getCurrentUser() {
    return _auth.currentUser;
  }
}