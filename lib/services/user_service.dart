import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';
import '../core/utils/storage_service.dart';
import '../models/user_model.dart';
import '../models/notification_model.dart';
import '../models/text_reading_model.dart';
import 'text_reading_service.dart';

class UserService {
  Future<UserModel> getUserProfile() async {
    final results = await Future.wait([
      ApiClient.get(ApiEndpoints.userProfile).catchError((_) => null),
      ApiClient.get(ApiEndpoints.updateUserProfile).catchError((_) => null),
    ]);

    final Map<String, dynamic> merged = {};

    final r0 = results[0];
    if (r0 is Map<String, dynamic>) {
      final d = r0.containsKey('data') && r0['data'] is Map<String, dynamic>
          ? r0['data'] as Map<String, dynamic>
          : r0;
      merged.addAll(d);
    }

    final r1 = results[1];
    if (r1 is Map<String, dynamic>) {
      final d = r1.containsKey('data') && r1['data'] is Map<String, dynamic>
          ? r1['data'] as Map<String, dynamic>
          : r1;
      for (final entry in d.entries) {
        final v = entry.value;
        if (v != null && v.toString().trim().isNotEmpty) {
          merged[entry.key] = v;
        }
      }
    }

    if (merged.isNotEmpty) {
      return UserModel.fromJson(merged);
    }
    throw Exception("Invalid user profile payload");
  }

  Future<bool> editProfile(Map<String, dynamic> updateDto) async {
    final dob = (updateDto['dateOfBirth'] ?? '').toString().trim();
    final payload = <String, dynamic>{
      'screenName': updateDto['screenName'],
      'firstName': updateDto['firstName'],
      'lastName': updateDto['lastName'],
      'gender': updateDto['gender'],
      if (dob.isNotEmpty && dob != 'Not set') 'dateOfBirth': dob,
      'addressStreet': updateDto['addressStreet'],
      'addressCity': updateDto['addressCity'],
      'addressState': updateDto['addressState'],
      'addressZip': updateDto['addressZip'],
      'addressCountry': updateDto['addressCountry'] ?? updateDto['country'],
      'addressPhone': updateDto['addressPhone'] ?? updateDto['phoneNumber'],
      'addressAltEmail': updateDto['addressAltEmail'] ?? updateDto['email'],
      'userDescription': updateDto['userDescription'],
      'isActive': true,
    };
    await ApiClient.put(ApiEndpoints.updateUserProfile, body: payload);
    return true;
  }

  Future<Map<String, dynamic>> getUserBalanceSummary() async {
    final response = await ApiClient.get(ApiEndpoints.userBalance);
    if (response is Map<String, dynamic>) {
      return response;
    }
    return {
      'balance': 0.0,
      'freeMinutes': 0,
      'totalPoints': 0,
      'currentStreak': 1,
      'tierLevel': 'Member'
    };
  }

  Future<double> getUserBalance() async {
    final summary = await getUserBalanceSummary();
    final bal = summary['balance'] ?? summary['walletBalance'] ?? 0;
    return (bal as num).toDouble();
  }

  double _extractAdvisorRate(Map<String, dynamic> details) {
    final profile = (details['userProfile'] is Map<String, dynamic>)
        ? details['userProfile'] as Map<String, dynamic>
        : details;
    final candidates = [
      details['offeredFee'],
      details['OfferedFee'],
      details['fee'],
      details['Fee'],
      details['callRatePerMinute'],
      details['pricePerMinute'],
      profile['offeredFee'],
      profile['OfferedFee'],
      profile['fee'],
      profile['Fee'],
    ];
    for (final raw in candidates) {
      if (raw is num && raw > 0) return raw.toDouble();
      if (raw != null) {
        final parsed = double.tryParse(raw.toString());
        if (parsed != null && parsed > 0) return parsed;
      }
    }
    return 0.0;
  }

  Future<UserWalletSummary?> getWalletSummary({bool isAdvisor = false}) async {
    final token = await StorageService.getToken();
    if (token == null || token.isEmpty) return null;

    UserWalletSummary? summary;
    if (isAdvisor) {
      try {
        final response = await ApiClient.get(ApiEndpoints.advisorWalletSummary);
        if (response is Map<String, dynamic>) {
          final data = response.containsKey('data') && response['data'] is Map<String, dynamic>
              ? response['data']
              : response;
          summary = UserWalletSummary.fromJson(data as Map<String, dynamic>);
        }
      } catch (_) {}
    }

    if (summary == null) {
      try {
        final response = await ApiClient.get(ApiEndpoints.walletSummary);
        if (response is Map<String, dynamic>) {
          final data = response.containsKey('data') && response['data'] is Map<String, dynamic>
              ? response['data']
              : response;
          summary = UserWalletSummary.fromJson(data as Map<String, dynamic>);
        }
      } catch (_) {
        // If customer wallet summary fails, try advisor wallet summary
        try {
          final response = await ApiClient.get(ApiEndpoints.advisorWalletSummary);
          if (response is Map<String, dynamic>) {
            final data = response.containsKey('data') && response['data'] is Map<String, dynamic>
                ? response['data']
                : response;
            summary = UserWalletSummary.fromJson(data as Map<String, dynamic>);
          }
        } catch (_) {}
      }
    }

    if (summary != null && isAdvisor && summary.ratePerMin <= 0) {
      try {
        final advDetails = await ApiClient.get("api/advisor/GetAdvisorProfileDetails", requiresAuth: true);
        if (advDetails is Map<String, dynamic>) {
          final apiRate = _extractAdvisorRate(advDetails);
          if (apiRate > 0) {
            summary = UserWalletSummary(
              balance: summary.balance,
              minBalance: summary.minBalance,
              ratePerMin: apiRate,
              updatedAt: summary.updatedAt,
            );
          }
        }
      } catch (_) {}
    }

    return summary;
  }

  List? _extractList(dynamic response) {
    if (response is List) return response;
    if (response is Map) {
      if (response['data'] is List) return response['data'] as List;
      if (response['items'] is List) return response['items'] as List;
      if (response['data'] is Map && response['data']['items'] is List) {
        return response['data']['items'] as List;
      }
      if (response['result'] is List) return response['result'] as List;
    }
    return null;
  }

  Future<List<TransactionHistoryDto>> getTransactions({bool isAdvisor = false}) async {
    final token = await StorageService.getToken();
    if (token == null || token.isEmpty) return [];

    if (isAdvisor) {
      try {
        final response = await ApiClient.get(ApiEndpoints.advisorWalletTransactions);
        final list = _extractList(response);
        if (list != null && list.isNotEmpty) {
          return list.whereType<Map>().map((item) => TransactionHistoryDto.fromJson(Map<String, dynamic>.from(item))).toList();
        }
      } catch (_) {}

      // Also try earnings history
      try {
        final earnResp = await ApiClient.get(ApiEndpoints.advisorEarningsHistory);
        final list = _extractList(earnResp);
        if (list != null && list.isNotEmpty) {
          return list.whereType<Map>().map((item) => TransactionHistoryDto.fromJson(Map<String, dynamic>.from(item))).toList();
        }
      } catch (_) {}
    }

    try {
      final response = await ApiClient.get(ApiEndpoints.walletTransactions);
      final list = _extractList(response);
      if (list != null) {
        return list.whereType<Map>().map((item) => TransactionHistoryDto.fromJson(Map<String, dynamic>.from(item))).toList();
      }
      return [];
    } catch (_) {
      // If customer transactions fail or unauthorized, fallback to advisor transactions
      try {
        final response = await ApiClient.get(ApiEndpoints.advisorWalletTransactions);
        final list = _extractList(response);
        if (list != null && list.isNotEmpty) {
          return list.whereType<Map>().map((item) => TransactionHistoryDto.fromJson(Map<String, dynamic>.from(item))).toList();
        }
      } catch (_) {}
      return [];
    }
  }

  Future<List<ReadingHistoryItem>> getReadingHistory({bool isAdvisor = false}) async {
    final token = await StorageService.getToken();
    if (token == null || token.isEmpty) return [];

    if (isAdvisor) {
      final List<ReadingHistoryItem> advisorResults = [];
      try {
        final advResp = await ApiClient.get(ApiEndpoints.advisorBookingsHistory);
        final list = (advResp is List)
            ? advResp
            : (advResp is Map && advResp['data'] is List ? advResp['data'] : null);
        if (list != null && list.isNotEmpty) {
          advisorResults.addAll(
            list.map((item) => ReadingHistoryItem.fromJson(item as Map<String, dynamic>)),
          );
        }
      } catch (_) {}

      if (advisorResults.isEmpty) {
        try {
          final earnResp = await ApiClient.get(ApiEndpoints.advisorEarningsHistory);
          final list = (earnResp is List)
              ? earnResp
              : (earnResp is Map && earnResp['data'] is List ? earnResp['data'] : null);
          if (list != null && list.isNotEmpty) {
            advisorResults.addAll(
              list.map((item) => ReadingHistoryItem.fromJson(item as Map<String, dynamic>)),
            );
          }
        } catch (_) {}
      }

      // Include advisor text readings so the Text Readings filter & All Sessions show them
      if (!advisorResults.any((r) => r.typeKey == 'text')) {
        try {
          final textResp = await TextReadingService().getAdvisorTextReadings(pageNumber: 1, pageSize: 20);
          final textItems = (textResp['data'] as List?)?.whereType<TextReadingModel>().toList() ?? [];
          for (final t in textItems) {
            final dt = t.completedOn ?? t.createdOn;
            final dateStr = dt != null
                ? '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}'
                : 'Recent';
            final q = (t.specQuestion != null && t.specQuestion!.isNotEmpty)
                ? t.specQuestion!
                : (t.generalDescription.isNotEmpty ? t.generalDescription : 'Text reading session');
            final st = (t.status != null && t.status!.isNotEmpty)
                ? t.status!
                : (t.isCompleted ? 'Completed' : 'Pending');
            final client = t.customerName.isNotEmpty ? t.customerName : (t.screenName ?? 'Client');
            advisorResults.add(
              ReadingHistoryItem(
                id: t.id.toString(),
                title: 'Text Reading',
                advisorName: client,
                type: 'Text Reading',
                typeKey: 'text',
                duration: st,
                date: dateStr,
                cost: t.price,
                summary: q,
              ),
            );
          }
        } catch (_) {}
      }

      return advisorResults;
    }

    // Customer flow
    try {
      final List<ReadingHistoryItem> results = [];
      try {
        final response = await ApiClient.get(ApiEndpoints.readingHistory);
        if (response is List) {
          results.addAll(response.map((item) => ReadingHistoryItem.fromJson(item as Map<String, dynamic>)));
        } else if (response is Map<String, dynamic> && response['data'] is List) {
          results.addAll((response['data'] as List).map((item) => ReadingHistoryItem.fromJson(item as Map<String, dynamic>)));
        }
      } catch (_) {}

      // Also merge completed customer text readings
      try {
        final textReadingsResp = await ApiClient.get(ApiEndpoints.customerTextReadings);
        final list = (textReadingsResp is List)
            ? textReadingsResp
            : (textReadingsResp is Map && textReadingsResp['data'] is List ? textReadingsResp['data'] : null);
        if (list != null) {
          for (final item in list) {
            final isCompleted = item['isCompleted'] == true || item['completedOn'] != null;
            if (isCompleted) {
              final idStr = (item['id'] ?? item['requestId'] ?? '').toString();
              // Prevent duplicate entry if backend history already included it
              if (!results.any((r) => r.id == idStr)) {
                results.add(ReadingHistoryItem(
                  id: idStr,
                  title: 'Text Reading - ${item['customerName'] ?? 'POI'}',
                  advisorName: item['advisorName'] ?? item['advisorDisplayName'] ?? 'Advisor',
                  type: 'Text Reading',
                  typeKey: 'text',
                  duration: item['readingType'] == true ? 'Fast Track (1 hr)' : 'Regular (24 hrs)',
                  date: item['completedOn'] != null ? item['completedOn'].toString().split('T').first : 'Completed',
                  cost: (item['price'] is num)
                      ? (item['price'] as num).toDouble()
                      : (double.tryParse(item['price']?.toString() ?? '0') ?? 0.0),
                  summary: item['finalReadingText'] ?? item['specQuestion'] ?? item['generalDescription'] ?? 'Completed Text Reading',
                  profilePhoto: item['advisorImage'] ?? item['photoUrl'],
                ));
              }
            }
          }
        }
      } catch (_) {}

      return results;
    } catch (_) {
      // If customer history 403s (e.g. user is logged in as advisor), fallback to advisor history
      try {
        final advResp = await ApiClient.get(ApiEndpoints.advisorBookingsHistory);
        final list = (advResp is List)
            ? advResp
            : (advResp is Map && advResp['data'] is List ? advResp['data'] : null);
        if (list != null && list.isNotEmpty) {
          return list.map((item) => ReadingHistoryItem.fromJson(item as Map<String, dynamic>)).toList();
        }
      } catch (_) {}
      return [];
    }
  }

  List<NotificationDto> _parseNotificationList(dynamic response) {
    final list = (response is List)
        ? response
        : (response is Map && response['data'] is List
            ? response['data']
            : (response is Map && response['Data'] is List ? response['Data'] : null));
    if (list is List) {
      return list
          .whereType<Map>()
          .map((item) => NotificationDto.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    return [];
  }

  Future<List<NotificationDto>> getNotifications({bool isAdvisor = false}) async {
    final token = await StorageService.getToken();
    if (token == null || token.isEmpty) return [];

    if (isAdvisor) {
      final results = await Future.wait([
        ApiClient.get(ApiEndpoints.advisorNotifications, logoutOn401: false).catchError((_) => null),
        ApiClient.get(ApiEndpoints.userNotifications, logoutOn401: false).catchError((_) => null),
      ]);
      final Map<int, NotificationDto> merged = {};
      for (final res in results) {
        for (final item in _parseNotificationList(res)) {
          if (item.id > 0) {
            merged.putIfAbsent(item.id, () => item);
          }
        }
      }
      final list = merged.values.toList()..sort((a, b) => b.id.compareTo(a.id));
      return list;
    }

    try {
      final response = await ApiClient.get(ApiEndpoints.userNotifications, logoutOn401: false);
      return _parseNotificationList(response);
    } catch (_) {
      return [];
    }
  }

  Future<bool> markNotificationAsRead(int id, {bool isAdvisor = false}) async {
    try {
      if (isAdvisor) {
        await ApiClient.post(ApiEndpoints.markAdvisorNotificationRead(id));
        return true;
      }
      await ApiClient.post(ApiEndpoints.markNotificationRead(id));
      return true;
    } catch (_) {
      try {
        await ApiClient.post(isAdvisor
            ? ApiEndpoints.markNotificationRead(id)
            : ApiEndpoints.markAdvisorNotificationRead(id));
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  Future<bool> readAllNotifications({bool isAdvisor = false}) async {
    try {
      if (isAdvisor) {
        await ApiClient.post(ApiEndpoints.readAllAdvisorNotifications);
        return true;
      }
      await ApiClient.post(ApiEndpoints.readAllNotifications);
      return true;
    } catch (_) {
      try {
        await ApiClient.post(isAdvisor
            ? ApiEndpoints.readAllNotifications
            : ApiEndpoints.readAllAdvisorNotifications);
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  Future<List<BillingAddressDto>> getBillingAddresses() async {
    final token = await StorageService.getToken();
    if (token == null || token.isEmpty) return [];
    try {
      final response = await ApiClient.get(ApiEndpoints.getBillingAddresses);
      List<dynamic>? rawList;
      if (response is List) {
        rawList = response;
      } else if (response is Map && response['data'] is List) {
        rawList = response['data'] as List;
      }
      if (rawList != null) {
        return rawList
            .whereType<Map>()
            .map((item) => BillingAddressDto.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<bool> createBillingAddress(BillingAddressDto dto) async {
    final response = await ApiClient.post(ApiEndpoints.createBillingAddress, body: dto.toJson());
    return response != null;
  }

  Future<bool> updateBillingAddress(BillingAddressDto dto) async {
    if (dto.billingId == null) return false;
    final response = await ApiClient.put(ApiEndpoints.updateBillingAddress(dto.billingId!), body: dto.toJson());
    return response != null || true;
  }

  Future<bool> deleteBillingAddress(int billingId) async {
    await ApiClient.delete(ApiEndpoints.updateBillingAddress(billingId));
    return true;
  }
}
