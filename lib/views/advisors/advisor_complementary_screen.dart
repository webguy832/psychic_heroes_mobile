import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../services/advisor_service.dart';
import '../shared/loading_indicator.dart';
import '../shared/notification_bell_button.dart';

class AdvisorComplementaryScreen extends StatefulWidget {
  const AdvisorComplementaryScreen({Key? key}) : super(key: key);

  @override
  State<AdvisorComplementaryScreen> createState() => _AdvisorComplementaryScreenState();
}

class _AdvisorComplementaryScreenState extends State<AdvisorComplementaryScreen> {
  final AdvisorService _advisorService = AdvisorService();

  bool _isLoading = true;
  int _page = 1;
  static const int _pageSize = 20;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    setState(() => _isLoading = true);
    final rows = await _advisorService.getAdvisorBookingsHistory(page: _page, pageSize: _pageSize);
    if (!mounted) return;
    setState(() {
      _items = rows;
      _isLoading = false;
    });
  }

  String _typeLabel(dynamic rawType) {
    final t = int.tryParse(rawType?.toString() ?? '') ?? 0;
    switch (t) {
      case 1:
        return 'Chat';
      case 2:
        return 'Video';
      case 3:
        return 'Audio';
      case 4:
        return 'Text Reading';
      default:
        final s = rawType?.toString() ?? '';
        return s.isNotEmpty ? s : 'Session';
    }
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return 'N/A';
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return raw.toString();
    return DateFormat('dd/MM/yy, h:mm a').format(dt);
  }

  int _durationMinutes(dynamic raw) {
    if (raw is num) return raw.round().clamp(0, 99999);
    return (double.tryParse(raw?.toString() ?? '0') ?? 0).round().clamp(0, 99999);
  }

  Color _statusBg(String status) {
    final s = status.toLowerCase();
    if (s == '1' || s.contains('pending')) return const Color(0xFFFEF3C7);
    if (s == '2' || s.contains('active') || s.contains('progress')) return const Color(0xFFDBEAFE);
    if (s == '3' || s.contains('complet') || s.contains('voice') || s.contains('chat')) {
      return const Color(0xFFDCFCE7);
    }
    if (s == '4' || s.contains('cancel') || s.contains('reject')) return const Color(0xFFFEE2E2);
    return const Color(0xFFF1F5F9);
  }

  Color _statusFg(String status) {
    final s = status.toLowerCase();
    if (s == '1' || s.contains('pending')) return const Color(0xFFB45309);
    if (s == '2' || s.contains('active') || s.contains('progress')) return const Color(0xFF1D4ED8);
    if (s == '3' || s.contains('complet') || s.contains('voice') || s.contains('chat')) {
      return const Color(0xFF15803D);
    }
    if (s == '4' || s.contains('cancel') || s.contains('reject')) return const Color(0xFFB91C1C);
    return const Color(0xFF334155);
  }

  void _openComplimentaryDialog(Map<String, dynamic> req) {
    final requestId = (req['requestId'] ?? req['id'] ?? '').toString();
    final customerId = (req['clientId'] ?? req['customerId'] ?? '').toString();
    final clientName = (req['clientDisplayName'] ?? req['clientName'] ?? 'Client').toString();

    int selectedMinutes = 5;
    final remarksController = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: !isSubmitting,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              titlePadding: EdgeInsets.zero,
              title: Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  gradient: LinearGradient(
                    colors: [Color(0xFFEAF7E6), Color(0xFFF3F8FF), Color(0xFFFFF6F6)],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Complimentary Chatting",
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Grant complimentary minutes to $clientName",
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Minutes",
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      value: selectedMinutes,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                      ),
                      items: const [5, 10, 15, 20, 25, 30]
                          .map((m) => DropdownMenuItem<int>(value: m, child: Text("$m minutes")))
                          .toList(),
                      onChanged: isSubmitting
                          ? null
                          : (val) {
                              if (val != null) setDialogState(() => selectedMinutes = val);
                            },
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "Remarks",
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: remarksController,
                      maxLines: 4,
                      enabled: !isSubmitting,
                      decoration: InputDecoration(
                        hintText: "Write remarks here...",
                        hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              actions: [
                OutlinedButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF475569),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          setDialogState(() => isSubmitting = true);
                          try {
                            final ok = await _advisorService.submitComplimentaryReading(
                              customerId: customerId,
                              minutes: selectedMinutes,
                              remarks: remarksController.text.trim(),
                              chatRequestId: requestId,
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? "Complimentary session submitted"
                                      : "Failed to submit complimentary session",
                                ),
                                backgroundColor: ok ? AppColors.successGreen : AppColors.errorRed,
                              ),
                            );
                          } catch (_) {
                            if (!ctx.mounted) return;
                            setDialogState(() => isSubmitting = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text("Failed to submit complimentary session"),
                                backgroundColor: AppColors.errorRed,
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E7D32),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text("Submit"),
                ),
              ],
            );
          },
        );
      },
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
          "Complimentary",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
        ),
        actions: const [
          NotificationBellButton(onlyWhenPushed: true),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadRequests,
        color: AppColors.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header & History Button matching web app
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "View and manage complimentary session requests",
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AdvisorComplimentaryHistoryScreen()),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1E293B),
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.history_rounded, size: 18, color: AppColors.primary),
                      label: const Text(
                        "Complimentary Session History",
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: LoadingIndicator(message: "Loading requests...")),
                )
              else if (_items.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.card_giftcard_rounded, color: Color(0xFF94A3B8), size: 46),
                      SizedBox(height: 12),
                      Text(
                        "No requests found",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
                      ),
                      SizedBox(height: 4),
                      Text(
                        "Complimentary requests will appear here once available.",
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else ...[
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                          gradient: LinearGradient(
                            colors: [Color(0xFFEAF7E6), Color(0xFFF3F8FF), Color(0xFFFFF6F6)],
                          ),
                          border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Complimentary Requests",
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "Showing ${_items.length} requests",
                              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        itemBuilder: (ctx, i) {
                          final r = _items[i];
                          final rawId = (r['requestId'] ?? r['id'] ?? '').toString();
                          final shortId = rawId.length > 8 ? rawId.substring(0, 8) : rawId;
                          final type = _typeLabel(r['requestType'] ?? r['type']);
                          final clientName = (r['clientDisplayName'] ?? r['clientName'] ?? 'Client').toString();
                          final requested = _formatDate(r['requestOn'] ?? r['createdOn']);
                          final mins = _durationMinutes(r['duration']);
                          final status = (r['status'] ?? 'Completed').toString();

                          return Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      "#$shortId",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        type,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF475569),
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: _statusBg(status),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        status,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: _statusFg(status),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  clientName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        "$requested  •  ${mins}m",
                                        style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton(
                                      onPressed: () => _openComplimentaryDialog(r),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF2E7D32),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                      child: const Text(
                                        "Complimentary",
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Pagination Bar matching web app
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: _page > 1 && !_isLoading
                              ? () {
                                  setState(() => _page--);
                                  _loadRequests();
                                }
                              : null,
                          child: const Text("Prev"),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2E7D32),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            "$_page",
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: _items.length >= _pageSize && !_isLoading
                              ? () {
                                  setState(() => _page++);
                                  _loadRequests();
                                }
                              : null,
                          child: const Text("Next"),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AdvisorComplimentaryHistoryScreen extends StatefulWidget {
  const AdvisorComplimentaryHistoryScreen({Key? key}) : super(key: key);

  @override
  State<AdvisorComplimentaryHistoryScreen> createState() => _AdvisorComplimentaryHistoryScreenState();
}

class _AdvisorComplimentaryHistoryScreenState extends State<AdvisorComplimentaryHistoryScreen> {
  final AdvisorService _advisorService = AdvisorService();
  bool _isLoading = true;
  List<Map<String, dynamic>> _sessions = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoading = true);
    final rows = await _advisorService.getAdvisorComplimentaryReadings();
    if (!mounted) return;
    setState(() {
      _sessions = rows;
      _isLoading = false;
    });
  }

  String _formatDate(dynamic usedOn, dynamic createOn) {
    final raw = usedOn ?? createOn;
    if (raw == null) return 'N/A';
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return raw.toString();
    return DateFormat('dd/MM/yyyy').format(dt);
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
          "Complimentary Session History",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Colors.white),
        ),
        actions: const [
          NotificationBellButton(onlyWhenPushed: true),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadHistory,
        color: AppColors.primary,
        child: _isLoading
            ? const Center(child: LoadingIndicator(message: "Loading complimentary sessions..."))
            : _sessions.isEmpty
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
                            Icon(Icons.history_toggle_off_rounded, size: 48, color: Color(0xFF94A3B8)),
                            SizedBox(height: 12),
                            Text(
                              "No Complimentary Sessions",
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
                            ),
                            SizedBox(height: 4),
                            Text(
                              "Complimentary sessions you grant to clients will appear here.",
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
                    itemCount: _sessions.length + 1,
                    itemBuilder: (ctx, idx) {
                      if (idx == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  "Total: ${_sessions.length}",
                                  style: const TextStyle(
                                    color: Color(0xFF15803D),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      final s = _sessions[idx - 1];
                      final clientName = (s['customerName'] ?? 'N/A').toString();
                      final sessionType = (s['chatRequestId'] != null && s['chatRequestId'].toString().isNotEmpty)
                          ? 'Chat Session'
                          : 'N/A';
                      final mins = s['minutes'] ?? 0;
                      final date = _formatDate(s['usedOn'], s['createOn']);
                      final isCompleted = s['usedOn'] != null;
                      final remark = (s['remarks'] != null && s['remarks'].toString().trim().isNotEmpty)
                          ? s['remarks'].toString()
                          : 'No Remark';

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
                                Expanded(
                                  child: Text(
                                    clientName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isCompleted ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    isCompleted ? "Completed" : "Pending",
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isCompleted ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "$sessionType  •  $mins mins  •  $date",
                              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Text(
                                "Remark: $remark",
                                style: const TextStyle(color: Color(0xFF334155), fontSize: 12.5),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
