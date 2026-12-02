import 'dart:convert';

// 재료가 어떤 방식으로 등록되었는지 표시하는 값입니다.
// 이 값은 화면의 뱃지 표시와 등록 흐름 구분에 사용됩니다.
enum ItemSource { manual, receipt, barcode }

// 냉장고 재료 1개를 표현하는 데이터 모델입니다.
// 화면(HomeScreen), 저장(LocalStorageService), AI 추천(OpenAiRecipeService)이
// 모두 이 모델을 공통 형식으로 사용합니다.
class FridgeItem {
  FridgeItem({
    required this.id,
    required this.name,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.expiryDate,
    required this.source,
    required this.createdAt,
    this.barcode,
    this.note,
  });

  final String id;
  final String name;
  final String category;
  final int quantity;
  final String unit;
  final DateTime expiryDate;
  final ItemSource source;
  final DateTime createdAt;
  final String? barcode;
  final String? note;

  // 오늘 날짜를 기준으로 유통기한이 며칠 남았는지 계산합니다.
  // HomeScreen과 InventoryItemCard에서 경고 표시에 사용됩니다.
  int daysUntilExpiry(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final expiry = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    return expiry.difference(today).inDays;
  }

  // 이미 유통기한이 지났는지 확인할 때 씁니다.
  bool isExpired(DateTime now) => daysUntilExpiry(now) < 0;

  // "임박" 기준입니다.
  // 현재는 5일 미만이면 경고 대상으로 판단합니다.
  bool isExpiringSoon(DateTime now) => daysUntilExpiry(now) < 5;

  // enum 값을 화면에 보여줄 한글 문구로 바꿉니다.
  String get sourceLabel {
    switch (source) {
      case ItemSource.manual:
        return '직접 입력';
      case ItemSource.receipt:
        return '영수증 인식';
      case ItemSource.barcode:
        return '바코드';
    }
  }

  // SharedPreferences에 저장하기 위해 Map 형태로 바꾸는 부분입니다.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'category': category,
      'quantity': quantity,
      'unit': unit,
      'expiryDate': expiryDate.toIso8601String(),
      'source': source.name,
      'createdAt': createdAt.toIso8601String(),
      'barcode': barcode,
      'note': note,
    };
  }

  // 저장된 Map 데이터를 다시 FridgeItem 객체로 되돌립니다.
  factory FridgeItem.fromMap(Map<String, dynamic> map) {
    return FridgeItem(
      id: map['id'] as String,
      name: map['name'] as String,
      category: map['category'] as String? ?? '기타',
      quantity: map['quantity'] as int? ?? 1,
      unit: map['unit'] as String? ?? '개',
      expiryDate: DateTime.parse(map['expiryDate'] as String),
      source: ItemSource.values.byName(map['source'] as String? ?? 'manual'),
      createdAt: DateTime.parse(map['createdAt'] as String),
      barcode: map['barcode'] as String?,
      note: map['note'] as String?,
    );
  }

  // 문자열 한 줄로 저장하기 위해 JSON으로 바꿉니다.
  String toJson() => jsonEncode(toMap());

  // 저장된 JSON 문자열을 다시 객체로 복원합니다.
  factory FridgeItem.fromJson(String source) =>
      FridgeItem.fromMap(jsonDecode(source) as Map<String, dynamic>);
}
