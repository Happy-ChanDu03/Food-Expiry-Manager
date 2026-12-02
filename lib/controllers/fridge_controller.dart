import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fireBaseDB/auth_service.dart';
import '../fireBaseDB/food_db_service.dart';
import '../models/ai_provider.dart';
import '../models/ai_recipe_exception.dart';
import '../models/fridge_item.dart';
import '../models/recipe_suggestion.dart';
import '../services/food_safety_barcode_service.dart';
import '../services/gemini_recipe_service.dart';
import '../services/local_storage_service.dart';
import '../services/openai_recipe_service.dart';
import '../services/receipt_scan_service.dart';

class FridgeController extends ChangeNotifier {
  FridgeController({
    required FoodSafetyBarcodeService foodSafetyBarcodeService,
    required LocalStorageService storageService,
    required FoodDbService foodDbService,
    required OpenAiRecipeService recipeService,
    required GeminiRecipeService geminiRecipeService,
    required ReceiptScanService receiptScanService,
    required AuthService authService,
  })  : _foodSafetyBarcodeService = foodSafetyBarcodeService,
        _storageService = storageService,
        _foodDbService = foodDbService,
        _recipeService = recipeService,
        _geminiRecipeService = geminiRecipeService,
        _receiptScanService = receiptScanService,
        _authService = authService;

  final FoodSafetyBarcodeService _foodSafetyBarcodeService;
  final LocalStorageService _storageService;
  final FoodDbService _foodDbService;
  final OpenAiRecipeService _recipeService;
  final GeminiRecipeService _geminiRecipeService;
  final ReceiptScanService _receiptScanService;
  final AuthService _authService;

  final List<FridgeItem> _items = <FridgeItem>[];
  List<RecipeSuggestion> _recipes = <RecipeSuggestion>[];

  bool _isBusy = false;
  bool _isGeneratingRecipes = false;

  AiProvider _aiProvider = AiProvider.openai;
  String _openAiApiKey = '';
  String _openAiModel = 'gpt-5-mini';
  String _geminiApiKey = '';
  String _geminiModel = 'gemini-3.1-flash-lite';
  String _foodSafetyApiKey = '';

  String _lastReceiptRawText = '';

  List<FridgeItem> get items => List<FridgeItem>.unmodifiable(_items);
  List<RecipeSuggestion> get recipes => List<RecipeSuggestion>.unmodifiable(_recipes);
  bool get isBusy => _isBusy;
  bool get isGeneratingRecipes => _isGeneratingRecipes;
  AiProvider get aiProvider => _aiProvider;
  String get openAiApiKey => _openAiApiKey;
  String get openAiModel => _openAiModel;
  String get geminiApiKey => _geminiApiKey;
  String get geminiModel => _geminiModel;
  String get activeApiKey => _aiProvider == AiProvider.openai ? _openAiApiKey : _geminiApiKey;
  String get activeModel => _aiProvider == AiProvider.openai ? _openAiModel : _geminiModel;
  String get foodSafetyApiKey => _foodSafetyApiKey;
  String get lastReceiptRawText => _lastReceiptRawText;

  List<FridgeItem> get expiringSoonItems {
    final now = DateTime.now();
    return _items.where((FridgeItem item) => item.isExpiringSoon(now)).toList();
  }

  int get totalQuantity => _items.fold<int>(0, (int sum, FridgeItem item) => sum + item.quantity);

  Future<void> load() async {
    _isBusy = true;
    notifyListeners();

    final settings = await _storageService.loadAiSettings();
    _aiProvider = settings.provider;
    _openAiApiKey = settings.openAiApiKey;
    _openAiModel = settings.openAiModel;
    _geminiApiKey = settings.geminiApiKey;
    _geminiModel = settings.geminiModel;
    _foodSafetyApiKey = settings.foodSafetyApiKey;

    final currentUser = _authService.getCurrentUser();
    if (currentUser != null) {
      final cloudItemsData = await _foodDbService.getRefrigeratorItems(currentUser.uid);
      _items.clear();
      for (var data in cloudItemsData) {
        _items.add(FridgeItem(
          id: data['docId'] ?? _generateId(),
          name: data['name'] ?? '알 수 없는 상품',
          category: data['category'] ?? '기타',
          quantity: data['quantity'] ?? 1,
          unit: data['unit'] ?? '개',
          expiryDate: data['expiryDate'] is String 
              ? DateTime.parse(data['expiryDate']) 
              : DateTime.now(),
          source: _parseItemSource(data['source']),
          createdAt: DateTime.now(),
          barcode: data['barcode'],
          note: data['note'],
        ));
      }
    } else {
      final storedItems = await _storageService.loadItems();
      _items.clear();
      _items.addAll(storedItems);

      // 앱 최초 실행 시에만 샘플 데이터를 넣습니다.
      final prefs = await SharedPreferences.getInstance();
      final isFirstRun = prefs.getBool('is_first_run_done') ?? false;
      
      if (!isFirstRun && storedItems.isEmpty) {
        final samples = _buildSampleItems();
        _items.addAll(samples);
        await _storageService.saveItems(samples);
        await prefs.setBool('is_first_run_done', true);
      }
    }

    _sortItems();
    _isBusy = false;
    notifyListeners();
  }

  ItemSource _parseItemSource(String? source) {
    if (source == null) return ItemSource.manual;
    try {
      return ItemSource.values.byName(source);
    } catch (_) {
      return ItemSource.manual;
    }
  }

  Future<void> addItem(FridgeItem item) async {
    // 1. 로컬에 즉시 추가 (낙관적 UI)
    _items.add(item);
    _sortItems();
    notifyListeners();

    final currentUser = _authService.getCurrentUser();
    if (currentUser != null) {
      try {
        // Firebase에 비동기로 저장
        await _foodDbService.saveToRefrigerator(
          currentUser.uid, 
          {
            'name': item.name,
            'category': item.category,
            'quantity': item.quantity,
            'unit': item.unit,
            'barcode': item.barcode,
            'source': item.source.name,
            'note': item.note,
          }, 
          item.expiryDate.toIso8601String()
        );
        // 저장 후 데이터 정합성을 위해 전체 로드 (서버 발급 docId 확보 목적)
        await load();
      } catch (e) {
        // 실패 시 롤백
        _items.removeWhere((i) => i.id == item.id);
        notifyListeners();
        rethrow;
      }
    } else {
      await _persistItems();
    }
  }

  Future<void> removeItem(String id) async {
    // 1. 로컬에서 즉시 삭제 (낙관적 UI)
    final index = _items.indexWhere((i) => i.id == id);
    if (index == -1) return;
    
    final removedItem = _items[index];
    _items.removeAt(index);
    notifyListeners();

    final currentUser = _authService.getCurrentUser();
    if (currentUser != null) {
      try {
        await _foodDbService.deleteFromRefrigerator(currentUser.uid, id);
      } catch (e) {
        // 실패 시 복구
        _items.add(removedItem);
        _sortItems();
        notifyListeners();
        rethrow;
      }
    } else {
      await _persistItems();
    }
  }

  Future<void> decreaseItemQuantity(String id) async {
    final index = _items.indexWhere((FridgeItem item) => item.id == id);
    if (index == -1) return;
    
    final item = _items[index];
    if (item.quantity <= 1) {
      await removeItem(id);
    } else {
      final updatedItem = FridgeItem(
        id: item.id,
        name: item.name,
        category: item.category,
        quantity: item.quantity - 1,
        unit: item.unit,
        expiryDate: item.expiryDate,
        source: item.source,
        createdAt: item.createdAt,
        barcode: item.barcode,
        note: item.note,
      );

      _items[index] = updatedItem;
      notifyListeners();

      final currentUser = _authService.getCurrentUser();
      if (currentUser != null) {
         try {
           await _foodDbService.updateItemQuantity(currentUser.uid, item.id, updatedItem.quantity);
         } catch (e) {
           await load();
         }
      } else {
        await _persistItems();
      }
    }
  }

  Future<void> saveAiSettings({
    required AiProvider provider,
    required String openAiApiKey,
    required String openAiModel,
    required String geminiApiKey,
    required String geminiModel,
    required String foodSafetyApiKey,
  }) async {
    _aiProvider = provider;
    _openAiApiKey = openAiApiKey.trim();
    _openAiModel = openAiModel.trim().isEmpty ? 'gpt-5-mini' : openAiModel.trim();
    _geminiApiKey = geminiApiKey.trim();
    _geminiModel = geminiModel.trim().isEmpty ? 'gemini-3.1-flash-lite' : geminiModel.trim();
    _foodSafetyApiKey = foodSafetyApiKey.trim();
    await _storageService.saveAiSettings(
      provider: _aiProvider,
      openAiApiKey: _openAiApiKey,
      openAiModel: _openAiModel,
      geminiApiKey: _geminiApiKey,
      geminiModel: _geminiModel,
      foodSafetyApiKey: _foodSafetyApiKey,
    );
    notifyListeners();
  }

  Future<ReceiptScanResult> scanReceipt(String imagePath) async {
    final result = await _receiptScanService.scanReceipt(imagePath);
    _lastReceiptRawText = result.rawText;
    notifyListeners();
    return result;
  }

  Future<BarcodeLookupResult?> lookupBarcodeProduct(String barcode) async {
    // 1. Firebase 캐시 먼저 확인
    final firebaseData = await _foodDbService.checkFoodInDb(barcode);
    if (firebaseData != null) {
      return BarcodeLookupResult(
        barcode: barcode,
        productName: firebaseData['name'] ?? '',
        productType: firebaseData['category'] ?? '',
      );
    }

    // 2. API 키 확인
    if (_foodSafetyApiKey.isEmpty) {
      throw const AiRecipeException(
        code: AiRecipeErrorCode.invalidApiKey,
        provider: AiProvider.openai, // 임의 지정 (분류용)
        message: '식품안전나라 API 키를 먼저 등록해주세요.',
      );
    }

    // 3. API 호출
    final apiData = await _foodDbService.fetchFoodFromApi(barcode, _foodSafetyApiKey);
    if (apiData != null) {
      return BarcodeLookupResult(
        barcode: barcode,
        productName: apiData['name'] ?? '',
        productType: apiData['category'] ?? '',
      );
    }

    // 4. 보조 서비스로 한번 더 시도
    return _foodSafetyBarcodeService.lookupProduct(
      apiKey: _foodSafetyApiKey,
      barcode: barcode,
    );
  }

  Future<void> addFoodToGlobalDb({
    required String barcode,
    required String name,
    required String category,
  }) async {
    await _foodDbService.addFoodToGlobalDb(
      barcode: barcode,
      name: name,
      category: category,
    );
  }

  Future<void> generateRecipes({List<FridgeItem>? customItems, String goal = ''}) async {
    if (activeApiKey.isEmpty) {
      throw AiRecipeException(
        code: AiRecipeErrorCode.invalidApiKey,
        provider: _aiProvider,
        message: '${_aiProvider.label} API 키를 먼저 저장해주세요.',
      );
    }
    
    final targetItems = customItems ?? _items;
    if (targetItems.isEmpty) {
      throw Exception('재료가 있어야 레시피를 추천할 수 있어요.');
    }

    _isGeneratingRecipes = true;
    notifyListeners();

    try {
      if (_aiProvider == AiProvider.openai) {
        _recipes = await _recipeService.generateRecipes(
          items: targetItems,
          apiKey: _openAiApiKey,
          model: _openAiModel,
          goal: goal,
        );
      } else {
        _recipes = await _geminiRecipeService.generateRecipes(
          items: targetItems,
          apiKey: _geminiApiKey,
          model: _geminiModel,
          goal: goal,
        );
      }
    } finally {
      _isGeneratingRecipes = false;
      notifyListeners();
    }
  }

  Future<DateTime> predictExpiryDate(String itemName) async {
    if (activeApiKey.isEmpty) {
      throw AiRecipeException(
        code: AiRecipeErrorCode.invalidApiKey,
        provider: _aiProvider,
        message: '${_aiProvider.label} API 키를 먼저 저장해주세요.',
      );
    }

    int days = 7;
    try {
      if (_aiProvider == AiProvider.openai) {
        days = await _recipeService.predictExpiryDate(
          itemName: itemName,
          apiKey: _openAiApiKey,
          model: _openAiModel,
        );
      } else {
        days = await _geminiRecipeService.predictExpiryDate(
          itemName: itemName,
          apiKey: _geminiApiKey,
          model: _geminiModel,
        );
      }
    } catch (_) {
      days = 7;
    }
    return DateTime.now().add(Duration(days: days));
  }

  Future<void> _persistItems() async {
    await _storageService.saveItems(_items);
  }

  void _sortItems() {
    _items.sort((FridgeItem a, FridgeItem b) {
      return a.expiryDate.compareTo(b.expiryDate);
    });
  }

  List<FridgeItem> _buildSampleItems() {
    final now = DateTime.now();
    return <FridgeItem>[
      FridgeItem(
        id: _generateId(),
        name: '우유',
        category: '유제품',
        quantity: 1,
        unit: '팩',
        expiryDate: now.add(const Duration(days: 3)),
        source: ItemSource.manual,
        createdAt: now,
        note: '샘플 데이터',
      ),
    ];
  }

  String _generateId() {
    final random = Random();
    return '${DateTime.now().microsecondsSinceEpoch}${random.nextInt(9999)}';
  }
}
