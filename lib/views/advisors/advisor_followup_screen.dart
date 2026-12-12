import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../services/advisor_service.dart';
import '../shared/loading_indicator.dart';
import '../shared/notification_bell_button.dart';

class AdvisorFollowUpScreen extends StatefulWidget {
  final String? initialRequestId;
  const AdvisorFollowUpScreen({Key? key, this.initialRequestId}) : super(key: key);

  @override
  State<AdvisorFollowUpScreen> createState() => _AdvisorFollowUpScreenState();
}

class _AdvisorFollowUpScreenState extends State<AdvisorFollowUpScreen> {
  final AdvisorService _advisorService = AdvisorService();
  bool _loadingSessions = true;
  bool _loadingFollowUps = false;
  bool _saving = false;

  List<Map<String, dynamic>> _sessions = [];
  String? _selectedRequestId;
  List<Map<String, dynamic>> _suggestions = [];

  int _type = 1; // 1=Rebook, 2=Message, 3=Article, 4=Affirmation, 5=NextReading
  bool _visibleToClient = true;
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _urlCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedRequestId = widget.initialRequestId;
    _loadSessions();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSessions() async {
    setState(() => _loadingSessions = true);
    final rows = await _advisorService.getAdvisorBookingsHistory(page: 1, pageSize: 20);
    if (!mounted) return;
    String? pick = _selectedRequestId;
    if ((pick == null || pick.isEmpty) && rows.isNotEmpty) {
      pick = (rows.first['requestId'] ?? rows.first['id'] ?? '').toString();
    }
    setState(() {
      _sessions = rows;
      _selectedRequestId = pick;
      _loadingSessions = false;
    });
    if (pick != null && pick.isNotEmpty) {
      _loadFollowUps(pick);
    }
  }

  Future<void> _loadFollowUps(String requestId) async {
    setState(() => _loadingFollowUps = true);
    final items = await _advisorService.getFollowUpSuggestions(requestId);
    if (!mounted) return;
    setState(() {
      _suggestions = items;
      _loadingFollowUps = false;
    });
  }

  String _typeLabel(int t) {
    switch (t) {
      case 1:
        return 'Rebook';
      case 2:
        return 'Message';
      case 3:
        return 'Article';
      case 4:
        return 'Affirmation';
      case 5:
        return 'Next Reading';
      default:
        return 'Suggestion';
    }
  }

  Future<void> _addSuggestion() async {
    final reqId = _selectedRequestId;
    if (reqId == null || reqId.isEmpty) return;
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a follow-up title."), backgroundColor: AppColors.errorRed),
      );
      return;
    }
    if (_type == 3 && _urlCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Article suggestion requires an Action URL."), backgroundColor: AppColors.errorRed),
      );
      return;
    }

    setState(() => _saving = true);
    final ok = await _advisorService.createFollowUpSuggestion(reqId, {
      'type': _type,
      'title': title,
      'description': _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      'actionUrl': _urlCtrl.text.trim().isEmpty ? null : _urlCtrl.text.trim(),
      'isVisibleToClient': _visibleToClient,
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      _titleCtrl.clear();
      _descCtrl.clear();
      _urlCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Follow-up suggestion added!"), backgroundColor: AppColors.successGreen),
      );
      _loadFollowUps(reqId);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Could not add follow-up suggestion."), backgroundColor: AppColors.errorRed),
      );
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
          "Advisor Follow Up",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
        ),
        actions: const [
          NotificationBellButton(onlyWhenPushed: true),
        ],
      ),
      body: _loadingSessions
          ? const Center(child: LoadingIndicator(message: "Loading sessions..."))
          : RefreshIndicator(
              onRefresh: _loadSessions,
              color: AppColors.primary,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  // Session Selector
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Select Client Session",
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        ),
                        const SizedBox(height: 10),
                        if (_sessions.isEmpty)
                          const Text(
                            "No completed client sessions found yet.",
                            style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                          )
                        else
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: _sessions.any((s) => (s['requestId'] ?? s['id'])?.toString() == _selectedRequestId)
                                ? _selectedRequestId
                                : null,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                            ),
                            items: _sessions.map((s) {
                              final id = (s['requestId'] ?? s['id'] ?? '').toString();
                              final client = (s['clientDisplayName'] ?? s['clientName'] ?? 'Client').toString();
                              final rawDt = s['requestOn'] ?? s['createdOn'];
                              final dt = rawDt != null ? DateTime.tryParse(rawDt.toString())?.toLocal() : null;
                              final dtStr = dt != null ? DateFormat('dd/MM/yy').format(dt) : '';
                              final shortId = id.length > 6 ? id.substring(0, 6) : id;
                              return DropdownMenuItem(
                                value: id,
                                child: Text(
                                  "$client (#$shortId${dtStr.isNotEmpty ? ' • $dtStr' : ''})",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedRequestId = val);
                                _loadFollowUps(val);
                              }
                            },
                          ),
                      ],
                    ),
                  ),

                  if (_selectedRequestId != null && _selectedRequestId!.isNotEmpty) ...[
                    const SizedBox(height: 16),

                    // Add Follow-Up Suggestion Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Add Follow-Up Suggestion",
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            value: _type,
                            decoration: InputDecoration(
                              labelText: "Suggestion Type",
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            items: const [
                              DropdownMenuItem(value: 1, child: Text("Rebook Session")),
                              DropdownMenuItem(value: 2, child: Text("Personal Message")),
                              DropdownMenuItem(value: 3, child: Text("Recommended Article")),
                              DropdownMenuItem(value: 4, child: Text("Daily Affirmation")),
                              DropdownMenuItem(value: 5, child: Text("Next Reading")),
                            ],
                            onChanged: (v) => setState(() => _type = v ?? 1),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _titleCtrl,
                            decoration: InputDecoration(
                              labelText: "Title *",
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _descCtrl,
                            maxLines: 3,
                            decoration: InputDecoration(
                              labelText: "Description (Optional)",
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _urlCtrl,
                            decoration: InputDecoration(
                              labelText: _type == 3 ? "Action URL *" : "Action URL (Optional)",
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                          const SizedBox(height: 6),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _visibleToClient,
                            activeColor: AppColors.primary,
                            onChanged: (v) => setState(() => _visibleToClient = v),
                            title: const Text("Visible to Client", style: TextStyle(fontSize: 13.5)),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _saving ? null : _addSuggestion,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: _saving
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Text("Save Follow-Up", style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Existing Follow-Ups List
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Saved Follow-Up Suggestions",
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          ),
                          const SizedBox(height: 12),
                          if (_loadingFollowUps)
                            const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                          else if (_suggestions.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Text(
                                "No follow-up suggestions added for this session yet.",
                                style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                              ),
                            )
                          else
                            ..._suggestions.map((s) {
                              final sid = (s['id'] ?? '').toString();
                              final typeNum = (s['type'] is num) ? (s['type'] as num).toInt() : 1;
                              final title = (s['title'] ?? '').toString();
                              final desc = (s['description'] ?? '').toString();
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF3E8FF),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              _typeLabel(typeNum),
                                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A))),
                                          if (desc.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(desc, style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569))),
                                          ],
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.errorRed, size: 20),
                                      onPressed: () async {
                                        final reqId = _selectedRequestId!;
                                        await _advisorService.deleteFollowUpSuggestion(reqId, sid);
                                        _loadFollowUps(reqId);
                                      },
                                    ),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
