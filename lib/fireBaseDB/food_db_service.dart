import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class FoodDbService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // 1. 공용 DB(foods)에서 바코드로 식품 확인 
  Future<Map<String, dynamic>?> checkFoodInDb(String barcode) async {
    try {
      var doc = await _firestore.collection('foods').doc(barcode).get();
      if (doc.exists) return doc.data();
      return null;
    } catch (e) {
      debugPrint('DB 조회 중 오류 발생: $e');
      return null;
    }
  }

  // 2. OpenAPI 호출해서 식품 정보 가져오기 (식품안전나라)
  Future<Map<String, dynamic>?> fetchFoodFromApi(String barcode, String apiKey) async {
    if (apiKey.trim().isEmpty) return null;
    
    final url = 'https://openapi.foodsafetykorea.go.kr/api/$apiKey/C005/json/1/1/BAR_CD=$barcode';
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['C005'] != null && data['C005']['total_count'] != "0") {
          var foodInfo = data['C005']['row'][0];
          Map<String, dynamic> result = {
            'barcode': barcode,
            'name': foodInfo['PRDLST_NM'],
            'category': foodInfo['PRDLST_DCLS_NM'],
            'manufacturer': foodInfo['BSSH_NM'],
          };
          await _firestore.collection('foods').doc(barcode).set(result);
          return result;
        }
      }
      return null;
    } catch (e) {
      debugPrint('API 호출 중 오류 발생: $e');
      return null;
    }
  }

  // 3. 유저의 냉장고 DB에 최종 저장
  Future<void> saveToRefrigerator(String userId, Map<String, dynamic> foodData, String expiryDate) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('refrigerator')
          .add({
        ...foodData,
        'expiryDate': expiryDate,
        'addedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('냉장고 저장 중 오류 발생: $e');
      rethrow; // 에러를 던져서 Controller가 알 수 있게 함
    }
  }

  // 4. 유저의 냉장고 데이터 모두 불러오기
  Future<List<Map<String, dynamic>>> getRefrigeratorItems(String userId) async {
    try {
      // 인덱스 생성 전까지 발생할 수 있는 오류를 방지하기 위해 orderBy를 제거하고
      // 가져온 뒤 앱 내(FridgeController)에서 정렬합니다.
      var snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('refrigerator')
          .get();

      return snapshot.docs.map((doc) {
        var data = doc.data();
        data['docId'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      debugPrint('냉장고 데이터 로드 오류: $e');
      return [];
    }
  }

  // 5. 냉장고 아이템 삭제
  Future<void> deleteFromRefrigerator(String userId, String docId) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('refrigerator')
          .doc(docId)
          .delete();
    } catch (e) {
      debugPrint('삭제 오류: $e');
      rethrow;
    }
  }

  // 6. 수량 업데이트
  Future<void> updateItemQuantity(String userId, String docId, int newQuantity) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('refrigerator')
          .doc(docId)
          .update({'quantity': newQuantity});
    } catch (e) {
      debugPrint('수량 업데이트 오류: $e');
      rethrow;
    }
  }

  // 7. 유저의 모든 데이터 삭제 (탈퇴 시 호출)
  Future<void> deleteAllUserData(String userId) async {
    try {
      final refrigeratorRef = _firestore.collection('users').doc(userId).collection('refrigerator');
      final snapshot = await refrigeratorRef.get();
      
      final batch = _firestore.batch();
      for (var doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      
      // 유저 문서 자체도 삭제
      batch.delete(_firestore.collection('users').doc(userId));
      
      await batch.commit();
    } catch (e) {
      debugPrint('데이터 삭제 중 오류 발생: $e');
      rethrow;
    }
  }

  // 8. 새로운 바코드 상품 정보를 공유 DB에 등록
  Future<void> addFoodToGlobalDb({
    required String barcode,
    required String name,
    required String category,
  }) async {
    try {
      await _firestore.collection('foods').doc(barcode).set({
        'barcode': barcode,
        'name': name,
        'category': category,
        'addedByUser': true,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('공유 DB 등록 오류: $e');
    }
  }
}
