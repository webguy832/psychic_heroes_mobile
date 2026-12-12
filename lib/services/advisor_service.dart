import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';
import '../models/advisor_model.dart';

class AdvisorService {
  /// Fetches home page advisors with filtering & search
  Future<List<AdvisorDto>> getHomeAdvisors({String? categoryId, String? search}) async {
    final body = <String, dynamic>{
      'page': 1,
      'pageSize': 10,
      'recordCount': 0,
      'sortColumn': 'displayName',
      'sortOrder': 'asc',
      'searchName': search ?? '',
      'categoryId': (categoryId != null && categoryId.isNotEmpty) ? categoryId : null,
      'items': [],
    };

    final response = await ApiClient.post(
      ApiEndpoints.homeAdvisors,
      body: body,
      requiresAuth: false,
    );

    if (response is Map && response.containsKey('items') && response['items'] is List) {
      final list = response['items'] as List;
      return list.map((item) => AdvisorDto.fromJson(item as Map<String, dynamic>)).toList();
    } else if (response is Map && response.containsKey('advisors') && response['advisors'] is List) {
      final list = response['advisors'] as List;
      return list.map((item) => AdvisorDto.fromJson(item as Map<String, dynamic>)).toList();
    } else if (response is Map && response.containsKey('data') && response['data'] is List) {
      final list = response['data'] as List;
      return list.map((item) => AdvisorDto.fromJson(item as Map<String, dynamic>)).toList();
    } else if (response is List) {
      return response.map((item) => AdvisorDto.fromJson(item as Map<String, dynamic>)).toList();
    }
    return [];
  }

  /// Fetches full Advisor profile details by ID from api/advisor/{id}?userId={userId} (matching web_angular_2025)
  Future<AdvisorDto> getAdvisorById(String advisorId, {String? userId}) async {
    final queryParams = <String, String>{};
    if (userId != null && userId.isNotEmpty) {
      queryParams['userId'] = userId;
    }

    final endpoint = '${ApiEndpoints.advisorDetail}/$advisorId';
    final response = await ApiClient.get(
      endpoint,
      requiresAuth: false,
      queryParams: queryParams.isNotEmpty ? queryParams : null,
    );

    if (response is Map<String, dynamic>) {
      final data = response.containsKey('data') && response['data'] is Map<String, dynamic>
          ? response['data'] as Map<String, dynamic>
          : response;
      return AdvisorDto.fromJson(data);
    }
    throw Exception("Failed to load advisor details from API");
  }

  /// Fetches real advisor customer reviews from api/Web/GetAdvisorReviews (matching web_angular_2025)
  Future<Map<String, dynamic>> getAdvisorReviews(String advisorId, {int pageNumber = 1, int pageSize = 10}) async {
    try {
      final response = await ApiClient.get(
        ApiEndpoints.advisorReviews,
        requiresAuth: false,
        queryParams: {
          'advisorId': advisorId,
          'pageNumber': pageNumber.toString(),
          'pageSize': pageSize.toString(),
        },
      );

      List<AdvisorReviewDto> reviews = [];
      int totalCount = 0;

      if (response is Map<String, dynamic>) {
        totalCount = (response['totalCount'] is num)
            ? (response['totalCount'] as num).toInt()
            : int.tryParse(response['totalCount']?.toString() ?? '0') ?? 0;

        final rawData = response['data'];
        if (rawData is List) {
          reviews = rawData.map((item) => AdvisorReviewDto.fromJson(item as Map<String, dynamic>)).toList();
        }
      } else if (response is List) {
        reviews = response.map((item) => AdvisorReviewDto.fromJson(item as Map<String, dynamic>)).toList();
        totalCount = reviews.length;
      }

      return {
        'reviews': reviews,
        'totalCount': totalCount,
      };
    } catch (_) {
      return {
        'reviews': <AdvisorReviewDto>[],
        'totalCount': 0,
      };
    }
  }

  /// Fetches user free minutes discount from api/web/GetUserFreeMinutes (matching web_angular_2025)
  Future<int> getUserFreeMinutes(String? userId) async {
    try {
      final queryParams = <String, String>{};
      if (userId != null && userId.isNotEmpty) {
        queryParams['userId'] = userId;
      }

      final response = await ApiClient.get(
        ApiEndpoints.userFreeMinutes,
        requiresAuth: false,
        queryParams: queryParams.isNotEmpty ? queryParams : null,
      );

      if (response is num) {
        return response.toInt();
      } else if (response is String) {
        return int.tryParse(response) ?? 0;
      } else if (response is Map && response.containsKey('data')) {
        final d = response['data'];
        if (d is num) return d.toInt();
        if (d is String) return int.tryParse(d) ?? 0;
      }
      return 0;
    } catch (_) {
      return 0;
    }
  }

  /// Checks session eligibility, balance, and advisor online status from api/user/checkSessionEligibilty (matching web_angular_2025)
  Future<SessionEligibilityDto> checkSessionEligibility(String advisorId) async {
    final response = await ApiClient.post(
      ApiEndpoints.checkSessionEligibility,
      requiresAuth: true,
      queryParams: {'advisorId': advisorId},
    );

    if (response is Map<String, dynamic>) {
      return SessionEligibilityDto.fromJson(response);
    }
    throw Exception("Failed to check session eligibility");
  }

  /// Fetches advisor's own profile details (including Guid profile ID) via api/advisor/GetAdvisorProfileDetails
  Future<Map<String, dynamic>?> getAdvisorProfileDetails() async {
    try {
      final response = await ApiClient.get("api/advisor/GetAdvisorProfileDetails", requiresAuth: true);
      if (response is Map<String, dynamic>) {
        return response;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Fetches real advisor dashboard overview stats from api/advisor/dashboard/getdashboard
  Future<Map<String, dynamic>?> getAdvisorDashboard({String? advisorProfileId}) async {
    try {
      final endpoint = (advisorProfileId != null && advisorProfileId.isNotEmpty)
          ? "${ApiEndpoints.advisorDashboard}/$advisorProfileId"
          : ApiEndpoints.advisorDashboard;
      final response = await ApiClient.get(endpoint, requiresAuth: true);
      if (response is Map<String, dynamic>) {
        if (response['success'] == true && response['data'] is Map<String, dynamic>) {
          return response['data'] as Map<String, dynamic>;
        }
        if (response.containsKey('quickStats')) {
          return response;
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Fetches real advisor recent client sessions from api/advisor/dashboard/bookings/history
  Future<List<Map<String, dynamic>>> getAdvisorBookingsHistory({int page = 1, int pageSize = 10}) async {
    try {
      final response = await ApiClient.get(
        ApiEndpoints.advisorBookingsHistory,
        requiresAuth: true,
        queryParams: {
          'page': page.toString(),
          'pageSize': pageSize.toString(),
        },
      );
      if (response is List) {
        return response.whereType<Map<String, dynamic>>().toList();
      }
      if (response is Map<String, dynamic> && response['data'] is List) {
        return (response['data'] as List).whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Updates advisor pricing & enabled communication styles via api/advisor/set-fee
  Future<bool> updateAdvisorPricing(Map<String, dynamic> payload) async {
    try {
      final response = await ApiClient.post("api/advisor/set-fee", body: payload);
      if (response is Map<String, dynamic>) {
        return response['success'] != false;
      }
      return response != null;
    } catch (_) {
      return false;
    }
  }

  /// Updates advisor public profile via PUT api/advisor/{id}
  Future<bool> updateAdvisorProfile(String profileId, Map<String, dynamic> payload) async {
    try {
      final response = await ApiClient.put("api/advisor/$profileId", body: payload);
      return response != null;
    } catch (_) {
      return false;
    }
  }

  /// Submits a complimentary reading grant via POST api/complementaryreading (matching web_angular_2025)
  Future<bool> submitComplimentaryReading({
    required String customerId,
    required int minutes,
    required String remarks,
    required String chatRequestId,
  }) async {
    final response = await ApiClient.post(
      ApiEndpoints.complementaryReading,
      body: {
        'customerId': customerId,
        'minutes': minutes,
        'remarks': remarks,
        'ChatRequestId': chatRequestId,
      },
      requiresAuth: true,
    );
    return response != null;
  }

  /// Fetches advisor complimentary session history via GET api/advisor/dashboard/complementary-readings
  Future<List<Map<String, dynamic>>> getAdvisorComplimentaryReadings() async {
    try {
      final response = await ApiClient.get(
        ApiEndpoints.advisorComplementaryReadings,
        requiresAuth: true,
      );
      if (response is List) {
        return response.whereType<Map<String, dynamic>>().toList();
      }
      if (response is Map<String, dynamic> && response['data'] is List) {
        return (response['data'] as List).whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  // --- Advisor Wallet: Summary, Policy, Payout Methods, Withdrawals ---

  Future<Map<String, dynamic>?> getAdvisorWalletSummary() async {
    try {
      final res = await ApiClient.get(ApiEndpoints.advisorWalletSummary, requiresAuth: true);
      if (res is Map<String, dynamic>) {
        if (res['data'] is Map<String, dynamic>) return res['data'] as Map<String, dynamic>;
        return res;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> getWithdrawalPolicy() async {
    try {
      final res = await ApiClient.get(ApiEndpoints.advisorWalletPolicy, requiresAuth: true);
      if (res is Map<String, dynamic>) {
        if (res['data'] is Map<String, dynamic>) return res['data'] as Map<String, dynamic>;
        return res;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getPayoutMethods() async {
    try {
      final res = await ApiClient.get(ApiEndpoints.advisorPayoutMethods, requiresAuth: true);
      if (res is List) return res.whereType<Map<String, dynamic>>().toList();
      if (res is Map<String, dynamic> && res['data'] is List) {
        return (res['data'] as List).whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> addPayoutMethod(Map<String, dynamic> dto) async {
    try {
      final res = await ApiClient.post(ApiEndpoints.advisorPayoutMethods, body: dto, requiresAuth: true);
      if (res is Map<String, dynamic>) return res;
      return {'success': res != null, 'data': res?.toString()};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<bool> sendPayoutOtp(String methodId) async {
    try {
      final res = await ApiClient.post(
        ApiEndpoints.advisorPayoutSendOtp,
        body: {'methodId': methodId},
        requiresAuth: true,
      );
      if (res is Map<String, dynamic>) return res['success'] != false;
      return res != null;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> verifyPayoutOtp(String methodId, String otpCode) async {
    try {
      final res = await ApiClient.post(
        ApiEndpoints.advisorPayoutVerifyOtp,
        body: {'methodId': methodId, 'otpCode': otpCode},
        requiresAuth: true,
      );
      if (res is Map<String, dynamic>) return res;
      return {'success': res != null};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<bool> setDefaultPayoutMethod(String id) async {
    try {
      final res = await ApiClient.put('${ApiEndpoints.advisorPayoutMethods}/$id/default', body: {}, requiresAuth: true);
      if (res is Map<String, dynamic>) return res['success'] != false;
      return res != null;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deletePayoutMethod(String id) async {
    try {
      final res = await ApiClient.delete('${ApiEndpoints.advisorPayoutMethods}/$id', requiresAuth: true);
      if (res is Map<String, dynamic>) return res['success'] != false;
      return res != null;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getWithdrawRequests() async {
    try {
      final res = await ApiClient.get(ApiEndpoints.advisorWithdrawals, requiresAuth: true);
      if (res is List) return res.whereType<Map<String, dynamic>>().toList();
      if (res is Map<String, dynamic> && res['data'] is List) {
        return (res['data'] as List).whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> createWithdrawRequest({
    required double amount,
    required String payoutMethodId,
  }) async {
    try {
      final res = await ApiClient.post(
        ApiEndpoints.advisorWithdrawals,
        body: {'amount': amount, 'payoutMethodId': payoutMethodId},
        requiresAuth: true,
      );
      if (res is Map<String, dynamic>) return res;
      return {'success': res != null};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // --- Advisor Follow-Up Suggestions ---

  Future<List<Map<String, dynamic>>> getFollowUpSuggestions(String requestId) async {
    try {
      final res = await ApiClient.get('${ApiEndpoints.advisorFollowUp}/$requestId', requiresAuth: true);
      if (res is List) return res.whereType<Map<String, dynamic>>().toList();
      if (res is Map<String, dynamic> && res['data'] is List) {
        return (res['data'] as List).whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<bool> createFollowUpSuggestion(String requestId, Map<String, dynamic> dto) async {
    try {
      final res = await ApiClient.post('${ApiEndpoints.advisorFollowUp}/$requestId', body: dto, requiresAuth: true);
      return res != null;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteFollowUpSuggestion(String requestId, String suggestionId) async {
    try {
      await ApiClient.delete('${ApiEndpoints.advisorFollowUp}/$requestId/$suggestionId', requiresAuth: true);
      return true;
    } catch (_) {
      return false;
    }
  }
}
