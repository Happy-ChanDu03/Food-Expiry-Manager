# Fridge Guard (Food Expiry Manager)

Flutter/Dart 기반의 냉장고 재고 및 유통기한 관리 앱입니다. Firebase(Auth, Cloud Firestore), 영수증 OCR, 바코드 스캔, AI 레시피 추천 및 유통기한 예측 기능을 포함하고 있습니다.

## 주요 기능

- **회원 인증 및 클라우드 동기화**: Firebase Auth 및 Cloud Firestore 기반 계정/냉장고 데이터 관리
- **영수증 사진 OCR**: Google ML Kit 한국어 텍스트 인식으로 영수증에서 재료 후보 추출 (인식 영역 크롭 지원)
- **바코드 스캔 및 제품 자동 조회**: 바코드 스캔 후 Firestore 공유 DB 및 식품안전나라 OpenAPI(C005) 연동 조회
- **유통기한 관리 및 달력 보기**: 재료명, 수량, 단위, 카테고리, 유통기한, 메모 저장 및 유통기한 임박(5일 미만) 경고
- **AI 레시피 추천 & 유통기한 예측**: OpenAI / Gemini API를 활용한 보유 재료 기반 레시피 추천 및 식품 유통기한 예측

## 시작하기

### 1. 저장소 클론 및 패키지 설치

```bash
git clone https://github.com/Happy-ChanDu03/Food-Expiry-Manager.git
cd Food-Expiry-Manager
flutter pub get
```

### 2. Firebase 설정

보안을 위해 실제 Firebase 프로젝트 키는 저장소에 포함되어 있지 않습니다. 실행 전 본인의 Firebase 프로젝트를 연결해 주세요.

```bash
flutterfire configure --out=lib/fireBaseDB/firebase_options.dart
```

또는 `--dart-define`으로 Firebase 옵션을 주입하여 실행할 수 있습니다.

### 3. Android 권한

카메라 스캔 기능(바코드/영수증)을 위해 `AndroidManifest.xml`에 카메라 및 인터넷 권한이 설정되어 있습니다.

### 4. API 키 설정 (앱 내 설정 화면)

앱 실행 후 우측 상단 메뉴의 **프로필 및 AI 설정** 또는 **AI 간편 설정**에서 다음 값을 입력할 수 있습니다.

- `OpenAI API Key` / `Gemini API Key` 및 모델명
- `식품안전나라 API Key` (바코드 자동 조회용 OpenAPI 인증키, [식품안전나라](https://www.foodsafetykorea.go.kr/)에서 발급)

## 프로젝트 구조

- `lib/screens/home_screen.dart`: 메인 대시보드(냉장고, 홈, 달력)
- `lib/screens/barcode_scanner_screen.dart`: 바코드 스캐너
- `lib/screens/receipt_crop_screen.dart`: 영수증 OCR 영역 선택
- `lib/screens/login_screen.dart`, `signup_screen.dart`, `profile_screen.dart`: 인증 및 프로필/설정 화면
- `lib/services/receipt_scan_service.dart`: 영수증 OCR 및 후보 추출
- `lib/services/food_safety_barcode_service.dart`: 식품안전나라 바코드 조회
- `lib/services/openai_recipe_service.dart`, `gemini_recipe_service.dart`: AI 레시피 추천 및 유통기한 예측
- `lib/fireBaseDB/`: Firebase Auth 및 Cloud Firestore 연동 서비스
- `lib/controllers/`: 상태 관리 (`AuthController`, `FridgeController`)
