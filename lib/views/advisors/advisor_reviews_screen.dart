import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../models/advisor_model.dart';
import '../../services/advisor_service.dart';
import '../shared/loading_indicator.dart';
import '../shared/notification_bell_button.dart';

class AdvisorReviewsScreen extends StatefulWidget {
  const AdvisorReviewsScreen({Key? key}) : super(key: key);

  @override
  State<AdvisorReviewsScreen> createState() => _AdvisorReviewsScreenState();
}

class _AdvisorReviewsScreenState extends State<AdvisorReviewsScreen> {
  final AdvisorService _advisorService = AdvisorService();
  bool _isLoading = true;
  List<AdvisorReviewDto> _reviews = [];
  int _totalCount = 0;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    setState(() => _isLoading = true);
    final profile = await _advisorService.getAdvisorProfileDetails();
    final advisorId = (profile?['advisorId'] ?? profile?['loginId'] ?? profile?['id'] ?? '').toString();
    if (advisorId.isNotEmpty) {
      final res = await _advisorService.getAdvisorReviews(advisorId, pageNumber: 1, pageSize: 20);
      if (!mounted) return;
      setState(() {
        _reviews = (res['reviews'] as List<AdvisorReviewDto>?) ?? [];
        _totalCount = (res['totalCount'] as int?) ?? _reviews.length;
        _isLoading = false;
      });
    } else {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          "Client Reviews",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
        ),
        actions: const [
          NotificationBellButton(onlyWhenPushed: true),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadReviews,
        color: AppColors.primary,
        child: _isLoading
            ? const Center(child: LoadingIndicator(message: "Loading reviews..."))
            : _reviews.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(24),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: const Column(
                          children: [
                            Icon(Icons.star_outline_rounded, size: 48, color: Color(0xFF94A3B8)),
                            SizedBox(height: 12),
                            Text(
                              "No Reviews Yet",
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
                            ),
                            SizedBox(height: 4),
                            Text(
                              "Client ratings and feedback will appear here.",
                              style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: _reviews.length + 1,
                    itemBuilder: (ctx, idx) {
                      if (idx == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            "Total Reviews: $_totalCount",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: Color(0xFF475569),
                            ),
                          ),
                        );
                      }
                      final r = _reviews[idx - 1];
                      final dt = r.createDate?.toLocal();
                      final dateStr = dt != null ? DateFormat('dd/MM/yyyy').format(dt) : '';
                      final comment = (r.description ?? '').trim();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  r.reviewerName.isNotEmpty ? r.reviewerName : "Client",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                Row(
                                  children: List.generate(
                                    5,
                                    (sIdx) => Icon(
                                      sIdx < r.rating.round() ? Icons.star_rounded : Icons.star_border_rounded,
                                      color: AppColors.accentGold,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (dateStr.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(dateStr, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)),
                            ],
                            if (comment.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                comment,
                                style: const TextStyle(color: Color(0xFF334155), fontSize: 13, height: 1.4),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
