import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';

class RewardsService {
  Future<Map<String, dynamic>?> getGamificationSummary() async {
    final res = await ApiClient.get(
      ApiEndpoints.rewardsGamificationSummary,
      requiresAuth: true,
    );
    if (res is Map<String, dynamic>) return res;
    if (res is Map) return Map<String, dynamic>.from(res);
    return null;
  }

  Future<Map<String, dynamic>> dailyCheckIn() async {
    final res = await ApiClient.post(
      ApiEndpoints.rewardsDailyCheckIn,
      body: {},
      requiresAuth: true,
    );
    if (res is Map<String, dynamic>) return res;
    if (res is Map) return Map<String, dynamic>.from(res);
    return {'success': false, 'message': 'Unexpected response from server.'};
  }

  Future<Map<String, dynamic>> spinWheel() async {
    final res = await ApiClient.post(
      ApiEndpoints.rewardsSpinWheel,
      body: {},
      requiresAuth: true,
    );
    if (res is Map<String, dynamic>) return res;
    if (res is Map) return Map<String, dynamic>.from(res);
    return {'success': false, 'message': 'Unexpected response from server.'};
  }

  Future<Map<String, dynamic>> consultCrystalBall() async {
    final res = await ApiClient.post(
      ApiEndpoints.rewardsCrystalBall,
      body: {},
      requiresAuth: true,
    );
    if (res is Map<String, dynamic>) return res;
    if (res is Map) return Map<String, dynamic>.from(res);
    return {'success': false, 'message': 'Unexpected response from server.'};
  }

  Future<Map<String, dynamic>?> getRewardsSummary() async {
    final res = await ApiClient.get(ApiEndpoints.rewardsSummary, requiresAuth: true);
    if (res is Map<String, dynamic>) return res;
    if (res is Map) return Map<String, dynamic>.from(res);
    return null;
  }

  Future<List<Map<String, dynamic>>> getRewardCatalog() async {
    final res = await ApiClient.get(ApiEndpoints.rewardsCatalog, requiresAuth: false);
    if (res is List) {
      return res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> redeemReward(String catalogId) async {
    final res = await ApiClient.post(
      ApiEndpoints.rewardsRedeem,
      body: {'catalogId': catalogId},
      requiresAuth: true,
    );
    if (res is Map<String, dynamic>) return res;
    if (res is Map) return Map<String, dynamic>.from(res);
    return {'success': false, 'message': 'Unexpected response from server.'};
  }

  Future<List<Map<String, dynamic>>> getReferralOffers() async {
    final res = await ApiClient.get(ApiEndpoints.referralOffers, requiresAuth: true);
    if (res is List) {
      return res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>?> getReferralProgram() async {
    final res = await ApiClient.get(ApiEndpoints.referralProgram, requiresAuth: true);
    if (res is Map<String, dynamic>) return res;
    if (res is Map) return Map<String, dynamic>.from(res);
    return null;
  }
}
