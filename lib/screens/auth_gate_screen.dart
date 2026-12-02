import 'package:flutter/material.dart';

import '../controllers/auth_controller.dart';
import '../controllers/fridge_controller.dart';
import 'home_screen.dart';
import 'login_screen.dart';

class AuthGateScreen extends StatefulWidget {
  const AuthGateScreen({
    super.key,
    required this.authController,
    required this.fridgeController,
  });

  final AuthController authController;
  final FridgeController fridgeController;

  @override
  State<AuthGateScreen> createState() => _AuthGateScreenState();
}

class _AuthGateScreenState extends State<AuthGateScreen> {
  bool _lastLoginState = false;

  @override
  void initState() {
    super.initState();
    _lastLoginState = widget.authController.isLoggedIn;
    // 로그인 상태 변화를 감지하기 위해 리스너 등록
    widget.authController.addListener(_handleAuthChange);
  }

  @override
  void dispose() {
    widget.authController.removeListener(_handleAuthChange);
    super.dispose();
  }

  void _handleAuthChange() {
    if (widget.authController.isLoggedIn && !_lastLoginState) {
      // 로그인이 확인되는 즉시 냉장고 데이터를 서버에서 불러옵니다.
      widget.fridgeController.load();
    }
    _lastLoginState = widget.authController.isLoggedIn;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.authController,
      builder: (BuildContext context, Widget? child) {
        if (!widget.authController.isReady) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (widget.authController.isLoggedIn) {
          return HomeScreen(
            controller: widget.fridgeController,
            authController: widget.authController,
          );
        }

        return LoginScreen(authController: widget.authController);
      },
    );
  }
}
