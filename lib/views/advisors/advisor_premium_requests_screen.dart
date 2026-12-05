import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/api_endpoints.dart';
import '../../models/premium_service_model.dart';
import '../../services/premium_service.dart';
import '../shared/notification_bell_button.dart';
import 'advisor_premium_order_detail_screen.dart';

class AdvisorPremiumRequestsScreen extends StatefulWidget {
  const AdvisorPremiumRequestsScreen({Key? key}) : super(key: key);

  @override
  State<AdvisorPremiumRequestsScreen> createState() => _AdvisorPremiumRequestsScreenState();
}

class _AdvisorPremiumRequestsScreenState extends State<AdvisorPremiumRequestsScreen> {
  final _premiumService = PremiumService();

  bool _isLoading = true;
  String _selectedFilter = 'All'; // All, Pending, Processing, Completed, Cancelled

  List<PremiumRequestModel> _allRequests = [];
  int _pageNumber = 1;
  final int _pageSize = 10;
  int _totalCount = 0;
  int _totalPages = 1;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadRequests();
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted) _silentPollRequests();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _silentPollRequests() async {
    try {
      final res = await _premiumService.getPremiumRequests(pageNumber: _pageNumber, pageSize: _pageSize);
      if (!mounted) return;
      final newRequests = (res['data'] as List<PremiumRequestModel>?) ?? [];
      final newCount = (res['totalCount'] as int?) ?? newRequests.length;
      final newPages = (res['totalPages'] as int?) ?? 1;
      setState(() {
        _allRequests = newRequests;
        _totalCount = newCount;
        _totalPages = newPages;
      });
    } catch (_) {}
  }

  Future<void> _loadRequests() async {
    setState(() => _isLoading = true);
    try {
      final res = await _premiumService.getPremiumRequests(pageNumber: _pageNumber, pageSize: _pageSize);
      _allRequests = (res['data'] as List<PremiumRequestModel>?) ?? [];
      _totalCount = (res['totalCount'] as int?) ?? _allRequests.length;
      _totalPages = (res['totalPages'] as int?) ?? 1;
    } catch (e) {
      debugPrint("Error loading advisor premium requests: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<PremiumRequestModel> get _filteredRequests {
    if (_selectedFilter == 'All') return _allRequests;
    return _allRequests.where((r) {
      final st = r.status.toLowerCase().trim();
      return st == _selectedFilter.toLowerCase().trim();
    }).toList();
  }

  Future<void> _handleAcceptOffer(PremiumRequestModel request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text("Accept Premium Offer", style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold)),
        content: Text(
          "Accept order '${request.title}' for \$${request.price.toStringAsFixed(2)} from ${request.customerDisplayName}?",
          style: const TextStyle(color: Color(0xFF475569), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel", style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF369A23)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Accept Offer", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _premiumService.acceptOffer(request.id);
      if (!mounted) return;
      _showActionCompletedDialog("Offer Accepted", "The premium order has been accepted. You may now perform the service and exchange clarification messages.");
      _loadRequests();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error accepting offer: $e"), backgroundColor: AppColors.errorRed),
      );
    }
  }

  Future<void> _handleMarkCompleted(PremiumRequestModel request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text("Mark as Completed", style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold)),
        content: Text(
          "Have you completed the luxe service for ${request.customerDisplayName}?",
          style: const TextStyle(color: Color(0xFF475569), fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel", style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E88E5)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Mark Completed", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _premiumService.markCompleted(request.id);
      if (!mounted) return;
      _showActionCompletedDialog("Service Completed", "The premium order has been successfully marked as completed.");
      _loadRequests();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error completing order: $e"), backgroundColor: AppColors.errorRed),
      );
    }
  }

  Future<void> _handleCancelRequest(PremiumRequestModel request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text("Cancel Premium Request", style: TextStyle(color: AppColors.errorRed, fontWeight: FontWeight.bold)),
        content: Text(
          "Are you sure you want to cancel the request '${request.title}'? The funds will be refunded to the client.",
          style: const TextStyle(color: Color(0xFF475569), fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("No, Keep", style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.errorRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Yes, Cancel", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _premiumService.cancelRequest(request.id);
      if (!mounted) return;
      _showActionCompletedDialog("Request Cancelled", "The request has been cancelled and customer fees refunded.");
      _loadRequests();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error cancelling request: $e"), backgroundColor: AppColors.errorRed),
      );
    }
  }

  void _showActionCompletedDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 24),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Text(message, style: const TextStyle(color: Color(0xFF475569), fontSize: 13.5)),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF369A23)),
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Done", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bg;
    Color text;

    switch (status.toLowerCase().trim()) {
      case 'pending':
        bg = const Color(0xFFFEF3C7);
        text = const Color(0xFFB45309);
        break;
      case 'processing':
        bg = const Color(0xFFDBEAFE);
        text = const Color(0xFF1D4ED8);
        break;
      case 'completed':
        bg = const Color(0xFFDCFCE7);
        text = const Color(0xFF16A34A);
        break;
      case 'cancelled':
        bg = const Color(0xFFFEE2E2);
        text = const Color(0xFFDC2626);
        break;
      default:
        bg = const Color(0xFFF1F5F9);
        text = const Color(0xFF475569);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status, style: TextStyle(color: text, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text("Luxe Requests", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          const NotificationBellButton(onlyWhenPushed: true),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.accentGold),
            onPressed: _loadRequests,
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Tabs
          _buildFilterTabs(),

          // Request List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : RefreshIndicator(
                    onRefresh: _loadRequests,
                    color: AppColors.primary,
                    child: _filteredRequests.isEmpty ? _buildEmptyState() : _buildRequestList(),
                  ),
          ),

          // Pagination Bar
          if (!_isLoading && _totalPages > 1) _buildPaginationBar(),
        ],
      ),
    );
  }

  Widget _buildFilterTabs() {
    final filters = ['All', 'Pending', 'Processing', 'Completed', 'Cancelled'];

    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final f = filters[index];
          final isSelected = _selectedFilter == f;
          return ChoiceChip(
            label: Text(f),
            selected: isSelected,
            selectedColor: AppColors.primary,
            backgroundColor: const Color(0xFFF8FAFC),
            side: BorderSide(color: isSelected ? AppColors.primary : const Color(0xFFE2E8F0)),
            labelStyle: TextStyle(
              color: isSelected ? Colors.white : const Color(0xFF475569),
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            onSelected: (_) => setState(() => _selectedFilter = f),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.2),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.workspace_premium_outlined, size: 56, color: Color(0xFF94A3B8)),
                const SizedBox(height: 16),
                Text(
                  _selectedFilter == 'All' ? "No luxe requests found" : "No $_selectedFilter requests found",
                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  "When customers purchase your luxe rituals or services, they will appear here.",
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRequestList() {
    final list = _filteredRequests;

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final r = list[index];
        final custPhotoUrl = ApiEndpoints.resolveImageUrl(r.customerPhoto);
        final statusLower = r.status.toLowerCase().trim();

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Customer & Status Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: const Color(0xFFF3E8FF),
                    backgroundImage: custPhotoUrl.isNotEmpty ? NetworkImage(custPhotoUrl) : null,
                    child: custPhotoUrl.isEmpty
                        ? Text(r.customerDisplayName.isNotEmpty ? r.customerDisplayName[0].toUpperCase() : 'C',
                            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold))
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.customerDisplayName,
                          style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          DateFormat('MMM dd, yyyy • hh:mm a').format(r.createdOn),
                          style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  _buildStatusBadge(r.status),
                ],
              ),
              const SizedBox(height: 12),

              // Service Title & Price
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      r.title,
                      style: const TextStyle(color: AppColors.primary, fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "\$${r.price.toStringAsFixed(2)}",
                    style: const TextStyle(color: Color(0xFF16A34A), fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              if (r.serviceDescription.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  r.serviceDescription,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF475569), fontSize: 12, height: 1.4),
                ),
              ],
              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 12),

              // Action Toolbar matching Web Angular
              Row(
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.visibility_outlined, color: Color(0xFF475569), size: 14),
                    label: const Text("Details & Chat", style: TextStyle(color: Color(0xFF0F172A), fontSize: 12, fontWeight: FontWeight.w600)),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AdvisorPremiumOrderDetailScreen(requestId: r.id),
                        ),
                      ).then((_) => _loadRequests());
                    },
                  ),
                  const Spacer(),

                  // If Pending: Accept Offer & Cancel
                  if (statusLower == 'pending') ...[
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      ),
                      onPressed: () => _handleCancelRequest(r),
                      child: const Text("Cancel", style: TextStyle(color: Color(0xFFDC2626), fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 6),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF369A23),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => _handleAcceptOffer(r),
                      child: const Text("Accept Offer", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ],

                  // If Processing: Mark Completed
                  if (statusLower == 'processing') ...[
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.check_circle_outline, color: Colors.white, size: 14),
                      label: const Text("Mark Completed", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                      onPressed: () => _handleMarkCompleted(r),
                    ),
                  ],

                  // If Completed
                  if (statusLower == 'completed') ...[
                    Row(
                      children: const [
                        Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 16),
                        SizedBox(width: 4),
                        Text("Delivered", style: TextStyle(color: Color(0xFF16A34A), fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPaginationBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Icon(Icons.chevron_left, color: _pageNumber > 1 ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1)),
            onPressed: _pageNumber > 1
                ? () {
                    setState(() => _pageNumber--);
                    _loadRequests();
                  }
                : null,
          ),
          Text(
            "Page $_pageNumber of $_totalPages",
            style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13, fontWeight: FontWeight.w600),
          ),
          IconButton(
            icon: Icon(Icons.chevron_right, color: _pageNumber < _totalPages ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1)),
            onPressed: _pageNumber < _totalPages
                ? () {
                    setState(() => _pageNumber++);
                    _loadRequests();
                  }
                : null,
          ),
        ],
      ),
    );
  }
}
