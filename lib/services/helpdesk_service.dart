import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';

class HelpdeskService {
  /// Fetches Knowledge Base articles from api/help/kb (requiresAuth: true)
  Future<List<Map<String, dynamic>>> getKbArticles({
    String lang = 'en',
    String? category,
    String? q,
  }) async {
    final queryParams = <String, String>{'lang': lang};
    if (category != null && category.isNotEmpty) queryParams['category'] = category;
    if (q != null && q.isNotEmpty) queryParams['q'] = q;

    final res = await ApiClient.get(
      ApiEndpoints.helpKb,
      requiresAuth: true,
      queryParams: queryParams,
    );
    if (res is List) {
      return res.whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  /// Fetches single KB article detail body from api/help/kb/{id}
  Future<Map<String, dynamic>?> getKbArticleDetail(String id) async {
    final res = await ApiClient.get('${ApiEndpoints.helpKb}/$id', requiresAuth: true);
    if (res is Map<String, dynamic>) return res;
    return null;
  }

  /// Fetches user's support tickets from api/help/tickets
  Future<List<Map<String, dynamic>>> getTickets({int page = 1, int pageSize = 20}) async {
    final res = await ApiClient.get(
      ApiEndpoints.helpTickets,
      requiresAuth: true,
      queryParams: {
        'page': page.toString(),
        'pageSize': pageSize.toString(),
      },
    );
    if (res is List) {
      return res.whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  /// Fetches ticket detail & replies from api/help/tickets/{id}
  Future<Map<String, dynamic>?> getTicketDetail(String id) async {
    final res = await ApiClient.get('${ApiEndpoints.helpTickets}/$id', requiresAuth: true);
    if (res is Map<String, dynamic>) return res;
    return null;
  }

  /// Creates a new support ticket via POST api/help/tickets
  Future<String> createTicket({
    required int type,
    required int priority,
    required String subject,
    required String description,
    String? requestId,
  }) async {
    final body = <String, dynamic>{
      'type': type,
      'priority': priority,
      'subject': subject,
      'description': description,
      if (requestId != null && requestId.isNotEmpty) 'requestId': requestId,
    };
    final res = await ApiClient.post(
      ApiEndpoints.helpTickets,
      body: body,
      requiresAuth: true,
    );
    if (res is Map<String, dynamic> && res['id'] != null) {
      return res['id'].toString();
    }
    return '';
  }

  /// Sends a reply to an existing ticket via POST api/help/tickets/{id}/reply
  Future<void> replyToTicket(String id, String message) async {
    await ApiClient.post(
      '${ApiEndpoints.helpTickets}/$id/reply',
      body: {'message': message},
      requiresAuth: true,
    );
  }

  /// Public Contact Us submission via POST api/ContactUs/add-request (for logged-out users)
  Future<String> submitContactMessage({
    required String name,
    required String email,
    required String phoneNumber,
    required String message,
  }) async {
    final res = await ApiClient.post(
      ApiEndpoints.contactUsAddRequest,
      body: {
        'name': name,
        'email': email,
        'phoneNumber': phoneNumber,
        'message': message,
      },
      requiresAuth: false,
    );
    if (res is Map<String, dynamic> && res['message'] != null) {
      return res['message'].toString();
    }
    return 'Your message has been sent successfully! Our support team will get back to you shortly.';
  }
}
