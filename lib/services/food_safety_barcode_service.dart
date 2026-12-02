import 'dart:convert';

import 'package:http/http.dart' as http;

// 식품안전나라 바코드 조회 결과를 앱에서 쓰기 쉬운 형태로 정리한 모델입니다.
class BarcodeLookupResult {
  const BarcodeLookupResult({
    required this.barcode,
    required this.productName,
    this.companyName,
    this.productType,
    this.reportNumber,
  });

  final String barcode;
  final String productName;
  final String? companyName;
  final String? productType;
  final String? reportNumber;

  // 입력 폼의 메모 칸에 미리 넣어주기 위한 안내 문장입니다.
  String? buildPrefillNote() {
    final parts = <String>[];
    if (companyName != null && companyName!.isNotEmpty) {
      parts.add('제조사: $companyName');
    }
    if (productType != null && productType!.isNotEmpty) {
      parts.add('식품유형: $productType');
    }
    if (reportNumber != null && reportNumber!.isNotEmpty) {
      parts.add('품목보고번호: $reportNumber');
    }
    if (parts.isEmpty) {
      return null;
    }
    return parts.join(' / ');
  }
}

// 식품안전나라 OpenAPI를 호출해 바코드에 해당하는 제품 정보를 조회합니다.
// 공식 서비스명은 C005(바코드연계제품정보)입니다.
class FoodSafetyBarcodeService {
  Future<BarcodeLookupResult?> lookupProduct({
    required String apiKey,
    required String barcode,
  }) async {
    final normalizedBarcode = barcode.trim();
    if (apiKey.trim().isEmpty || normalizedBarcode.isEmpty) {
      return null;
    }

    final uri = Uri.parse(
      'https://openapi.foodsafetykorea.go.kr/api/'
      '${apiKey.trim()}/C005/json/1/5/BAR_CD=$normalizedBarcode',
    );

    final http.Response response;
    try {
      response = await http
          .get(uri)
          .timeout(const Duration(seconds: 15));
    } on Exception {
      throw Exception('식품안전나라 서버에 연결할 수 없어요. 네트워크 상태를 확인해주세요.');
    }
    if (response.statusCode != 200) {
      throw Exception('식품안전나라 조회 실패 (${response.statusCode})');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final serviceData = decoded['C005'];
    if (serviceData is! Map<String, dynamic>) {
      return null;
    }

    final rows = serviceData['row'];
    if (rows is! List<dynamic> || rows.isEmpty) {
      return null;
    }

    final firstRow = rows.first;
    if (firstRow is! Map<String, dynamic>) {
      return null;
    }

    final productName = _readString(
      firstRow,
      <String>[
        'PRDLST_NM',
        'PRDT_NM',
        'PRODUCT_NM',
      ],
    );

    if (productName == null || productName.isEmpty) {
      return null;
    }

    return BarcodeLookupResult(
      barcode: normalizedBarcode,
      productName: productName,
      companyName: _readString(
        firstRow,
        <String>[
          'BSSH_NM',
          'CMPNY_NM',
          'BIZPLC_NM',
          'COMPANY_NM',
        ],
      ),
      productType: _readString(
        firstRow,
        <String>[
          'PRDLST_DCNM',
          'PRDLST_NM_DC',
          'FOOD_TYPE',
          'PRDLST_TYPE',
        ],
      ),
      reportNumber: _readString(
        firstRow,
        <String>[
          'PRDLST_REPORT_NO',
          'PRDLST_REPORT_NM',
          'REPORT_NO',
        ],
      ),
    );
  }

  String? _readString(Map<String, dynamic> source, List<String> keys) {
    for (final key in keys) {
      final value = source[key];
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) {
        return text;
      }
    }
    return null;
  }
}
