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

  void _showReviewDetails(AdvisorReviewDto r) {
    final dt = r.createDate?.toLocal();
    final dateStr = dt != null ? DateFormat('dd MMM yyyy, h:mm a').format(dt) : 'N/A';
    final comment = (r.description ?? '').trim();
    final client = r.reviewerName.isNotEmpty ? r.reviewerName : 'Client';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: const Color(0xFFF3E8FF),
                  child: Text(
                    client[0].toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.primary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        client,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 2),
                      Text(dateStr, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...List.generate(
                    5,
                    (sIdx) => Icon(
                      sIdx < r.rating.round() ? Icons.star_rounded : Icons.star_border_rounded,
                      color: AppColors.accentGold,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "${r.rating.toStringAsFixed(1)} / 5.0",
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF92400E)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              "Client Feedback",
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                comment.isNotEmpty ? comment : "No written comment provided.",
                style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B), height: 1.45),
              ),
            ),
          ],
        ),
      ),
    );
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
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3E8FF),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              "Total Reviews: $_totalCount",
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const Text(
                            "Tap a row for full details",
                            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              showCheckboxColumn: false,
                              headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                              columnSpacing: 18,
                              horizontalMargin: 14,
                              columns: const [
                                DataColumn(label: Text("#", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)))),
                                DataColumn(label: Text("Client", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)))),
                                DataColumn(label: Text("Rating", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)))),
                                DataColumn(label: Text("Date", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)))),
                                DataColumn(label: Text("Review", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)))),
                              ],
                              rows: List.generate(_reviews.length, (i) {
                                final r = _reviews[i];
                                final dt = r.createDate?.toLocal();
                                final dateStr = dt != null ? DateFormat('dd/MM/yyyy').format(dt) : '—';
                                final comment = (r.description ?? '').trim();
                                final client = r.reviewerName.isNotEmpty ? r.reviewerName : 'Client';

                                return DataRow(
                                  onSelectChanged: (_) => _showReviewDetails(r),
                                  cells: [
                                    DataCell(Text("${i + 1}", style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)))),
                                    DataCell(Text(client, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)))),
                                    DataCell(
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.star_rounded, color: AppColors.accentGold, size: 16),
                                          const SizedBox(width: 3),
                                          Text(r.rating.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                                        ],
                                      ),
                                    ),
                                    DataCell(Text(dateStr, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
                                    DataCell(
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 180),
                                        child: Text(
                                          comment.isNotEmpty ? comment : '—',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
