import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

// 영수증 OCR 결과 전체 텍스트와, 그중 재료 후보만 뽑은 결과를 함께 담습니다.
class ReceiptScanResult {
  const ReceiptScanResult({
    required this.rawText,
    required this.candidates,
  });

  final String rawText;
  final List<String> candidates;
}

// 영수증 사진에서 글자를 읽고 재료 후보를 추리는 서비스입니다.
// HomeScreen -> FridgeController -> ReceiptScanService 순서로 호출됩니다.
class ReceiptScanService {
  // image_picker로 받은 이미지 경로를 넘기면 OCR을 수행합니다.
  Future<ReceiptScanResult> scanReceipt(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.korean);

    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final recognizedText = await recognizer.processImage(inputImage);
      final rawText = recognizedText.text;
      final candidates = _extractCandidates(rawText);

      return ReceiptScanResult(
        rawText: rawText,
        candidates: candidates,
      );
    } finally {
      await recognizer.close();
    }
  }

  // 테스트나 후처리에서 직접 호출할 수 있도록 후보 추출 함수를 공개했습니다.
  // 실제 앱의 scanReceipt()도 결국 이 함수를 사용합니다.
  List<String> extractCandidatesFromText(String rawText) {
    const ignoredTokens = <String>{
      '합계',
      '총액',
      '카드',
      '승인',
      '부가세',
      '과세',
      '면세',
      '거스름돈',
      '영수증',
      '매장',
      '결제',
      '단가',
      '수량',
      '금액',
      '주문',
      '전화',
      '현금',
      '사업자',
      '포인트',
      '적립',
      '쿠폰',
      '세일',
      '행사',
      '할인',
      '계산대',
      '반품',
      '교환',
      '입금',
      '출금',
      '캐셔',
      '롯데카드',
      '신한카드',
      '현대카드',
      '국민카드',
      '삼성카드',
      '농협',
      '우리카드',
    };

    final seen = <String>{};
    final results = <String>[];

    // 영수증을 줄 단위로 훑으면서 재료명 같지 않은 줄은 제외합니다.
    for (final rawLine in rawText.split('\n')) {
      final normalized = _normalizeCandidateLine(rawLine);
      if (normalized == null) {
        continue;
      }
      if (ignoredTokens.any(normalized.contains)) {
        continue;
      }
      if (!_looksLikeFoodCandidate(normalized)) {
        continue;
      }
      if (seen.add(normalized)) {
        results.add(normalized);
      }

      // 후보가 너무 많으면 사용자가 고르기 어려우므로 8개에서 끊습니다.
      if (results.length == 8) {
        break;
      }
    }

    return results;
  }

  // OCR 결과에는 가격, 합계, 승인번호 같은 불필요한 줄이 많아서
  // 재료명처럼 보이는 텍스트만 후보로 추립니다.
  List<String> _extractCandidates(String rawText) {
    return extractCandidatesFromText(rawText);
  }

  // 가격, 수량, 바코드, 날짜 같은 영수증 메타정보를 줄에서 제거하고
  // 상품명처럼 보이는 부분만 남깁니다.
  String? _normalizeCandidateLine(String rawLine) {
    var text = rawLine.trim();
    if (text.length < 2) {
      return null;
    }

    // 행 번호나 품목 코드처럼 앞에 붙는 숫자/짧은 코드 제거
    text = text.replaceFirst(RegExp(r'^[A-Z0-9]{1,6}\s+'), '');

    // 뒤에 붙는 가격/합계 제거
    text = text.replaceFirst(
      RegExp(r'\s+\d{1,3}(?:,\d{3})+(?:원)?(?:\s.*)?$'),
      '',
    );
    text = text.replaceFirst(
      RegExp(r'\s+\d{2,}(?:원)?(?:\s.*)?$'),
      '',
    );

    // 날짜, 시간, 전화번호 형태가 주가 되는 줄은 제외
    if (text.contains(RegExp(r'\d{4}[-/.]\d{1,2}[-/.]\d{1,2}'))) {
      return null;
    }
    if (text.contains(RegExp(r'\d{2}:\d{2}:\d{2}'))) {
      return null;
    }
    if (text.contains(RegExp(r'\d{2,4}-\d{3,4}-\d{4}'))) {
      return null;
    }

    // 불필요한 특수문자는 제거하되, 상품명에 자주 쓰이는 단위 표기를 위해
    // 마침표/퍼센트/슬래시/하이픈 정도는 유지합니다.
    text = text.replaceAll(
      RegExp(r'[^\p{L}\p{N}\s.%/+_-]', unicode: true),
      ' ',
    );
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();

    // 뒤에 붙은 판매 수량/행번호 같은 메타 토큰 제거
    final tokens = text.split(' ');
    while (tokens.isNotEmpty && _isTrailingMetaToken(tokens.last)) {
      tokens.removeLast();
    }

    if (tokens.isEmpty) {
      return null;
    }

    text = tokens.join(' ').trim();
    if (text.length < 2 || text.length > 32) {
      return null;
    }

    return text;
  }

  bool _isTrailingMetaToken(String token) {
    final normalized = token.trim();
    if (normalized.isEmpty) {
      return true;
    }
    if (RegExp(r'^\d+$').hasMatch(normalized)) {
      return true;
    }
    if (RegExp(r'^\d+(개|봉|팩|입|병|캔|EA)$', caseSensitive: false)
        .hasMatch(normalized)) {
      return true;
    }
    if (RegExp(r'^[xX*]\d+$').hasMatch(normalized)) {
      return true;
    }
    return false;
  }

  // 음식명 후보인지 점수를 따지는 대신 규칙으로 빠르게 판별합니다.
  bool _looksLikeFoodCandidate(String text) {
    // 숫자 비율이 너무 높으면 상품명보다 금액/코드일 가능성이 큽니다.
    final digitCount = RegExp(r'\d').allMatches(text).length;
    if (digitCount > text.length / 2) {
      return false;
    }

    // 한글/영문이 하나도 없으면 음식명으로 보기 어렵습니다.
    if (!RegExp(r'[\p{L}]', unicode: true).hasMatch(text)) {
      return false;
    }

    // 너무 긴 설명 줄은 상품명이 아니라 안내 문장일 가능성이 큽니다.
    if (text.split(' ').length > 5) {
      return false;
    }

    // 바코드/승인번호 같은 긴 숫자열이 남아 있으면 제외
    if (RegExp(r'\d{6,}').hasMatch(text)) {
      return false;
    }

    return true;
  }
}
