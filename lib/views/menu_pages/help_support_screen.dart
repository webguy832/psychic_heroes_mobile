import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_styles.dart';
import '../../providers/auth_provider.dart';
import '../../providers/user_provider.dart';
import '../../services/helpdesk_service.dart';
import '../shared/custom_button.dart';
import '../shared/custom_text_field.dart';
import '../shared/app_footer_widget.dart';
import '../shared/notification_bell_button.dart';

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({Key? key}) : super(key: key);

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  final HelpdeskService _helpdesk = HelpdeskService();
  final _searchController = TextEditingController();

  // Ticket form controllers (logged-in)
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  int _selectedType = 1; // 1=General, 2=Payment, 3=Refund, 4=Dispute, 5=Technical
  int _selectedPriority = 2; // 1=Low, 2=Normal, 3=High, 4=Urgent

  // Public Contact Us controllers (logged-out)
  final _contactNameController = TextEditingController();
  final _contactEmailController = TextEditingController();
  final _contactPhoneController = TextEditingController();
  final _contactMessageController = TextEditingController();

  bool _isSubmitting = false;
  bool _isLoadingKb = false;
  bool _isLoadingTickets = false;

  List<Map<String, dynamic>> _kbArticles = [];
  final Map<String, String> _kbBodies = {};
  List<Map<String, dynamic>> _tickets = [];

  final List<Map<String, String>> _fallbackFaqs = const [
    {
      'question': 'How do I start a live session with an advisor?',
      'answer': 'Tap on any online advisor from the home screen, choose Chat, Voice Call, or Video Call, and tap Connect. First-time users enjoy up to 45 seconds free!',
    },
    {
      'question': 'How are charges calculated during a session?',
      'answer': 'Sessions are billed per minute based on the advisor\'s listed rate. You can see the active timer and wallet balance live on your screen.',
    },
    {
      'question': 'What happens if I lose connection during a reading?',
      'answer': 'Your remaining wallet balance is never overcharged. If a call disconnects due to a technical issue, submit a support ticket below for a prompt review.',
    },
    {
      'question': 'How do Text Readings work?',
      'answer': 'Submit your detailed question and birth info on an advisor\'s profile. Your advisor will reply directly in your Text Reading thread within 24 hours.',
    },
    {
      'question': 'How do I add funds or use a promo coupon?',
      'answer': 'Go to Add Funds & Recharge from the menu, pick a credit package, apply any promo code, and pay securely via Card or PayPal.',
    },
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _subjectController.dispose();
    _messageController.dispose();
    _contactNameController.dispose();
    _contactEmailController.dispose();
    _contactPhoneController.dispose();
    _contactMessageController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final isLoggedIn = Provider.of<AuthProvider>(context, listen: false).isLoggedIn;
    if (!isLoggedIn) return;

    await Future.wait([
      _loadKbArticles(),
      _loadTickets(),
    ]);
  }

  Future<void> _loadKbArticles({String? query}) async {
    if (!mounted) return;
    setState(() => _isLoadingKb = true);
    try {
      final list = await _helpdesk.getKbArticles(lang: 'en', q: query);
      if (mounted) {
        setState(() {
          _kbArticles = list;
          _isLoadingKb = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingKb = false);
    }
  }

  Future<void> _loadKbBody(String id) async {
    if (_kbBodies.containsKey(id)) return;
    try {
      final detail = await _helpdesk.getKbArticleDetail(id);
      if (mounted && detail != null && detail['body'] != null) {
        setState(() => _kbBodies[id] = detail['body'].toString());
      }
    } catch (_) {}
  }

  Future<void> _loadTickets() async {
    if (!mounted) return;
    setState(() => _isLoadingTickets = true);
    try {
      final list = await _helpdesk.getTickets(page: 1, pageSize: 20);
      if (mounted) {
        setState(() {
          _tickets = list;
          _isLoadingTickets = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingTickets = false);
    }
  }

  Future<void> _submitTicket() async {
    final subject = _subjectController.text.trim();
    final description = _messageController.text.trim();

    if (subject.isEmpty || description.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter both a subject and ticket details."),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      String ticketId = '';
      bool submittedViaContact = false;
      try {
        ticketId = await _helpdesk.createTicket(
          type: _selectedType,
          priority: _selectedPriority,
          subject: subject,
          description: description,
        );
      } catch (e) {
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('403') || errStr.contains('forbidden') || errStr.contains('401')) {
          final user = Provider.of<UserProvider>(context, listen: false).user;
          await _helpdesk.submitContactMessage(
            name: (user?.displayName.isNotEmpty == true) ? user!.displayName : 'Psychic Heroes User',
            email: (user?.email.isNotEmpty == true) ? user!.email : 'support@psychicheroes.com',
            phoneNumber: user?.phoneNumber ?? '',
            message: '[$subject]\n\n$description',
          );
          submittedViaContact = true;
        } else {
          rethrow;
        }
      }

      if (!mounted) return;
      _subjectController.clear();
      _messageController.clear();
      if (!submittedViaContact) {
        await _loadTickets();
      }

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: const [
              Icon(Icons.mark_email_read_rounded, color: Color(0xFF16A34A), size: 28),
              SizedBox(width: 8),
              Text("Ticket Submitted!", style: TextStyle(color: Color(0xFF0F172A), fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(
            submittedViaContact
                ? "Your support request has been sent to our support team. We will get back to you shortly."
                : (ticketId.isNotEmpty
                    ? "Your support ticket (#${ticketId.substring(0, ticketId.length > 8 ? 8 : ticketId.length).toUpperCase()}) has been created. You can track and reply to it under My Support Tickets above."
                    : "Your support ticket has been created successfully."),
            style: const TextStyle(color: Color(0xFF475569), fontSize: 13.5),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF369A23)),
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Got it!", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Failed to submit ticket: $e"),
          backgroundColor: AppColors.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitContactUs() async {
    final name = _contactNameController.text.trim();
    final email = _contactEmailController.text.trim();
    final phone = _contactPhoneController.text.trim();
    final message = _contactMessageController.text.trim();

    if (name.isEmpty || email.isEmpty || message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Name, Email, and Message are required."),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }

    final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+$');
    if (!emailRegex.hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter a valid email address."),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final serverMessage = await _helpdesk.submitContactMessage(
        name: name,
        email: email,
        phoneNumber: phone,
        message: message,
      );

      if (!mounted) return;
      _contactNameController.clear();
      _contactEmailController.clear();
      _contactPhoneController.clear();
      _contactMessageController.clear();

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: const [
              Icon(Icons.mark_email_read_rounded, color: Color(0xFF16A34A), size: 28),
              SizedBox(width: 8),
              Text("Message Sent!", style: TextStyle(color: Color(0xFF0F172A), fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(
            serverMessage,
            style: const TextStyle(color: Color(0xFF475569), fontSize: 13.5),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF369A23)),
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Got it!", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Failed to send message: $e"),
          backgroundColor: AppColors.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _typeLabel(int? t) {
    switch (t) {
      case 1:
        return 'General';
      case 2:
        return 'Payment';
      case 3:
        return 'Refund';
      case 4:
        return 'Dispute';
      case 5:
        return 'Technical';
      default:
        return 'General';
    }
  }

  String _statusLabel(int? s) {
    switch (s) {
      case 1:
        return 'Open';
      case 2:
        return 'In Progress';
      case 3:
        return 'Waiting on you';
      case 4:
        return 'Resolved';
      case 5:
        return 'Closed';
      default:
        return 'Open';
    }
  }

  Color _statusColor(int? s) {
    switch (s) {
      case 1:
        return const Color(0xFF2563EB);
      case 2:
        return const Color(0xFFD97706);
      case 3:
        return const Color(0xFF7C3AED);
      case 4:
        return const Color(0xFF16A34A);
      case 5:
        return const Color(0xFF64748B);
      default:
        return const Color(0xFF2563EB);
    }
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return '';
    try {
      final dt = DateTime.parse(raw.toString()).toLocal();
      return DateFormat('MMM d, h:mm a').format(dt);
    } catch (_) {
      return raw.toString();
    }
  }

  void _openTicketDetail(String ticketId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TicketDetailSheet(
        ticketId: ticketId,
        helpdesk: _helpdesk,
        typeLabel: _typeLabel,
        statusLabel: _statusLabel,
        statusColor: _statusColor,
        formatDate: _formatDate,
        onReplied: _loadTickets,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = Provider.of<AuthProvider>(context).isLoggedIn;
    final query = _searchController.text.trim().toLowerCase();

    final filteredFallback = _fallbackFaqs.where((f) {
      if (query.isEmpty) return true;
      return f['question']!.toLowerCase().contains(query) || f['answer']!.toLowerCase().contains(query);
    }).toList();

    final filteredKb = _kbArticles.where((a) {
      if (query.isEmpty) return true;
      final title = (a['title'] ?? '').toString().toLowerCase();
      final cat = (a['category'] ?? '').toString().toLowerCase();
      return title.contains(query) || cat.contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text("Help Center & 24/7 Support", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)),
        actions: const [
          NotificationBellButton(),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: AppColors.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            children: [
              Padding(
                padding: AppStyles.paddingPage,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Hero Contact Support Banner
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: AppColors.accentGold.withOpacity(0.2), shape: BoxShape.circle),
                            child: const Icon(Icons.support_agent_rounded, color: AppColors.accentGold, size: 38),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Text("24/7 Psychic Customer Care", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
                                SizedBox(height: 4),
                                Text("We are here to assist with billing, session questions, or technical help anytime.", style: TextStyle(color: Colors.white70, fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    const Text("Knowledge Base & FAQs", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                    const SizedBox(height: 10),

                    // FAQ Search Box
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: TextField(
                        controller: _searchController,
                        style: const TextStyle(color: Color(0xFF0F172A)),
                        decoration: const InputDecoration(
                          icon: Icon(Icons.search_rounded, color: Color(0xFF64748B)),
                          hintText: "Search help topics or questions...",
                          hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                          border: InputBorder.none,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),

                    const SizedBox(height: 12),

                    if (_isLoadingKb)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                      )
                    else if (isLoggedIn && filteredKb.isNotEmpty)
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filteredKb.length,
                        itemBuilder: (ctx, i) {
                          final article = filteredKb[i];
                          final id = (article['id'] ?? '').toString();
                          final title = (article['title'] ?? '').toString();
                          final category = (article['category'] ?? '').toString();
                          final body = _kbBodies[id];

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: ExpansionTile(
                              iconColor: AppColors.primary,
                              collapsedIconColor: const Color(0xFF64748B),
                              onExpansionChanged: (expanded) {
                                if (expanded && id.isNotEmpty) {
                                  _loadKbBody(id);
                                }
                              },
                              title: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (category.isNotEmpty)
                                    Text(category.toUpperCase(), style: const TextStyle(color: AppColors.primary, fontSize: 10, fontWeight: FontWeight.bold)),
                                  Text(title, style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w600, fontSize: 13.5)),
                                ],
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                  child: body == null
                                      ? const Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)))
                                      : Text(body, style: const TextStyle(color: Color(0xFF475569), fontSize: 13, height: 1.45)),
                                ),
                              ],
                            ),
                          );
                        },
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filteredFallback.length,
                        itemBuilder: (ctx, i) {
                          final faq = filteredFallback[i];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: ExpansionTile(
                              iconColor: AppColors.primary,
                              collapsedIconColor: const Color(0xFF64748B),
                              title: Text(faq['question']!, style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w600, fontSize: 13.5)),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                  child: Text(
                                    faq['answer']!,
                                    style: const TextStyle(color: Color(0xFF475569), fontSize: 13, height: 1.45),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                    // My Support Tickets (Logged-in only, from api/help/tickets)
                    if (isLoggedIn) ...[
                      const SizedBox(height: 26),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("My Support Tickets", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                          IconButton(
                            icon: const Icon(Icons.refresh_rounded, color: AppColors.primary, size: 20),
                            onPressed: _loadTickets,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (_isLoadingTickets)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                        )
                      else if (_tickets.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: const Text(
                            "You have no support tickets yet. Submit a ticket below if you need help.",
                            style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                          ),
                        )
                      else
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _tickets.length,
                          itemBuilder: (ctx, i) {
                            final t = _tickets[i];
                            final id = (t['id'] ?? '').toString();
                            final subject = (t['subject'] ?? 'Support Ticket').toString();
                            final typeVal = (t['type'] as num?)?.toInt();
                            final statusVal = (t['status'] as num?)?.toInt();
                            final createdAt = _formatDate(t['createdAt']);
                            final sColor = _statusColor(statusVal);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                title: Text(subject, style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 14)),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Row(
                                    children: [
                                      Text(_typeLabel(typeVal), style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 11.5)),
                                      if (createdAt.isNotEmpty) ...[
                                        const Text(" • ", style: TextStyle(color: Color(0xFF94A3B8))),
                                        Text(createdAt, style: const TextStyle(color: Color(0xFF64748B), fontSize: 11)),
                                      ],
                                    ],
                                  ),
                                ),
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: sColor.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _statusLabel(statusVal),
                                    style: TextStyle(color: sColor, fontWeight: FontWeight.bold, fontSize: 11),
                                  ),
                                ),
                                onTap: () => _openTicketDetail(id),
                              ),
                            );
                          },
                        ),
                    ],

                    const SizedBox(height: 28),

                    if (isLoggedIn) ...[
                      const Text("Submit Support Ticket", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                      const SizedBox(height: 4),
                      const Text("Cannot find your answer above? Send a direct ticket to our support team.", style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5)),
                      const SizedBox(height: 14),

                      // Type & Priority Row (matching web app CreateTicketDto)
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<int>(
                                  value: _selectedType,
                                  isExpanded: true,
                                  dropdownColor: Colors.white,
                                  style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w600, fontSize: 13.5),
                                  items: const [
                                    DropdownMenuItem(value: 1, child: Text("General")),
                                    DropdownMenuItem(value: 2, child: Text("Payment")),
                                    DropdownMenuItem(value: 3, child: Text("Refund")),
                                    DropdownMenuItem(value: 4, child: Text("Dispute")),
                                    DropdownMenuItem(value: 5, child: Text("Technical")),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) setState(() => _selectedType = v);
                                  },
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<int>(
                                  value: _selectedPriority,
                                  isExpanded: true,
                                  dropdownColor: Colors.white,
                                  style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w600, fontSize: 13.5),
                                  items: const [
                                    DropdownMenuItem(value: 1, child: Text("Low Priority")),
                                    DropdownMenuItem(value: 2, child: Text("Normal Priority")),
                                    DropdownMenuItem(value: 3, child: Text("High Priority")),
                                    DropdownMenuItem(value: 4, child: Text("Urgent")),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) setState(() => _selectedPriority = v);
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      CustomTextField(controller: _subjectController, labelText: "Subject Line"),
                      const SizedBox(height: 12),
                      CustomTextField(controller: _messageController, labelText: "Ticket Details & Message", maxLines: 4),

                      const SizedBox(height: 20),

                      CustomButton(
                        text: _isSubmitting ? "Submitting Ticket..." : "Submit Support Ticket",
                        icon: _isSubmitting ? Icons.sync_rounded : Icons.send_rounded,
                        isLoading: _isSubmitting,
                        onPressed: _submitTicket,
                      ),
                    ] else ...[
                      const Text("Contact Us", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                      const SizedBox(height: 4),
                      const Text("Send a direct message to our 24/7 support team.", style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5)),
                      const SizedBox(height: 14),

                      CustomTextField(controller: _contactNameController, labelText: "Your Name"),
                      const SizedBox(height: 12),
                      CustomTextField(
                        controller: _contactEmailController,
                        labelText: "Email Address",
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 12),
                      CustomTextField(
                        controller: _contactPhoneController,
                        labelText: "Phone Number (Optional)",
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 12),
                      CustomTextField(controller: _contactMessageController, labelText: "Your Message", maxLines: 4),

                      const SizedBox(height: 20),

                      CustomButton(
                        text: _isSubmitting ? "Sending Message..." : "Send Message",
                        icon: _isSubmitting ? Icons.sync_rounded : Icons.send_rounded,
                        isLoading: _isSubmitting,
                        onPressed: _submitContactUs,
                      ),
                    ],
                  ],
                ),
              ),
              const AppFooterWidget(),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketDetailSheet extends StatefulWidget {
  final String ticketId;
  final HelpdeskService helpdesk;
  final String Function(int?) typeLabel;
  final String Function(int?) statusLabel;
  final Color Function(int?) statusColor;
  final String Function(dynamic) formatDate;
  final VoidCallback onReplied;

  const _TicketDetailSheet({
    required this.ticketId,
    required this.helpdesk,
    required this.typeLabel,
    required this.statusLabel,
    required this.statusColor,
    required this.formatDate,
    required this.onReplied,
  });

  @override
  State<_TicketDetailSheet> createState() => _TicketDetailSheetState();
}

class _TicketDetailSheetState extends State<_TicketDetailSheet> {
  final _replyController = TextEditingController();
  bool _isLoading = true;
  bool _isSending = false;
  Map<String, dynamic>? _detail;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final d = await widget.helpdesk.getTicketDetail(widget.ticketId);
      if (mounted) {
        setState(() {
          _detail = d;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendReply() async {
    final msg = _replyController.text.trim();
    if (msg.isEmpty) return;

    setState(() => _isSending = true);
    try {
      await widget.helpdesk.replyToTicket(widget.ticketId, msg);
      _replyController.clear();
      await _load();
      widget.onReplied();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to send reply: $e"), backgroundColor: AppColors.errorRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final replies = (_detail?['replies'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? [];
    final statusVal = (_detail?['status'] as num?)?.toInt();

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (_detail?['subject'] ?? 'Support Ticket').toString(),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "${widget.typeLabel((_detail?['type'] as num?)?.toInt())} • ${widget.statusLabel(statusVal)}",
                        style: const TextStyle(color: AppColors.accentGold, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_detail != null) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("Original Description", style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 6),
                              Text(
                                (_detail!['description'] ?? '').toString(),
                                style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13.5, height: 1.45),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (replies.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: Text("No replies yet. Add a message below if you have more details.", style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5)),
                          ),
                        )
                      else
                        ...replies.map((r) {
                          final isStaff = r['isStaff'] == true;
                          return Align(
                            alignment: isStaff ? Alignment.centerLeft : Alignment.centerRight,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                              decoration: BoxDecoration(
                                color: isStaff ? Colors.white : AppColors.primary,
                                borderRadius: BorderRadius.circular(14),
                                border: isStaff ? Border.all(color: const Color(0xFFE2E8F0)) : null,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isStaff ? "Support Team" : "You",
                                    style: TextStyle(
                                      color: isStaff ? AppColors.primary : AppColors.accentGold,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    (r['message'] ?? '').toString(),
                                    style: TextStyle(
                                      color: isStaff ? const Color(0xFF0F172A) : Colors.white,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.formatDate(r['createdAt']),
                                    style: TextStyle(
                                      color: isStaff ? const Color(0xFF94A3B8) : Colors.white60,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + MediaQuery.of(context).viewInsets.bottom),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _replyController,
                      style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: "Write a reply...",
                        hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _isSending ? null : _sendReply,
                    icon: _isSending
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                        : const Icon(Icons.send_rounded, color: AppColors.primary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
