import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'controllers/auth_controller.dart';
import 'controllers/fridge_controller.dart';
import 'fireBaseDB/firebase_options.dart';
import 'screens/auth_gate_screen.dart';
import 'services/food_safety_barcode_service.dart';
import 'services/gemini_recipe_service.dart';
import 'services/local_storage_service.dart';
import 'services/openai_recipe_service.dart';
import 'services/receipt_scan_service.dart';
import 'fireBaseDB/auth_service.dart';
import 'fireBaseDB/food_db_service.dart';

// 앱이 가장 먼저 시작되는 진입점입니다.
// 여기서 공통으로 사용할 Controller와 Service들을 연결한 뒤,
// 첫 화면(HomeScreen)으로 넘겨줍니다.
Future<void> main() async {
  // SharedPreferences 같은 비동기 초기화를 쓰기 전에 필요합니다.
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase 초기화
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // FridgeController는 화면과 실제 기능 사이를 연결하는 중심 객체입니다.
  final storageService = LocalStorageService();
  final authService = AuthService();
  final foodDbService = FoodDbService();

  final controller = FridgeController(
    foodSafetyBarcodeService: FoodSafetyBarcodeService(),
    storageService: storageService,
    foodDbService: foodDbService,
    recipeService: OpenAiRecipeService(),
    geminiRecipeService: GeminiRecipeService(),
    receiptScanService: ReceiptScanService(),
    authService: authService,
  );
  
  final authController = AuthController(
    storageService: storageService,
    authService: authService,
    foodDbService: foodDbService,
  );

  // 앱 시작 전에 저장된 재료와 AI 설정을 먼저 불러옵니다.
  await controller.load();
  await authController.load();

  runApp(
    FridgeGuardApp(
      controller: controller,
      authController: authController,
    ),
  );
}

// MaterialApp, 앱 전체 테마, 첫 화면 연결을 담당하는 루트 위젯입니다.
class FridgeGuardApp extends StatelessWidget {
  const FridgeGuardApp({
    super.key,
    required this.controller,
    required this.authController,
  });

  // main()에서 만든 controller를 그대로 받아서 첫 화면까지 전달합니다.
  final FridgeController controller;
  final AuthController authController;

  @override
  Widget build(BuildContext context) {
    // 앱 전체 기본 색상입니다.
    const seed = Color(0xFF0F766E);

    return MaterialApp(
      title: 'Fridge Guard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7F2),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
      // 첫 화면은 로그인 여부를 판단하는 AuthGateScreen입니다.
      home: AuthGateScreen(
        authController: authController,
        fridgeController: controller,
      ),
    );
  }
}
