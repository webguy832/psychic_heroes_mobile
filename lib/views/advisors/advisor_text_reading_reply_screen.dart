import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/audio_service.dart';
import '../../models/text_reading_model.dart';
import '../../providers/user_provider.dart';
import '../../services/text_reading_service.dart';
import '../shared/notification_bell_button.dart';

class AdvisorTextReadingReplyScreen extends StatefulWidget {
  final int requestId;

  const AdvisorTextReadingReplyScreen({
    Key? key,
    required this.requestId,
  }) : super(key: key);

  @override
  State<AdvisorTextReadingReplyScreen> createState() => _AdvisorTextReadingReplyScreenState();
}

class _AdvisorTextReadingReplyScreenState extends State<AdvisorTextReadingReplyScreen> {
  final _service = TextReadingService();

  final _clarificationController = TextEditingController();
  final _finalReadingController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;

  bool _isRaiseQueryOpen = false;
  bool _isFinalSubmissionOpen = false;

  TextReadingModel? _textReading;
  List<ServiceMessageModel> _conversationMessages = [];
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadDetails();
    _startPolling();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _clarificationController.dispose();
    _finalReadingController.dispose();
    super.dispose();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _silentPollMessages());
  }

  Future<void> _silentPollMessages() async {
    if (!mounted) return;
    try {
      final messages = await _service.getServiceMessages(widget.requestId, entityType: 2);
      if (!mounted) return;
      if (messages.length > _conversationMessages.length) {
        final hasNewClient = messages.skip(_conversationMessages.length).any((m) => m.isAdvisor != true);
        if (hasNewClient) {
          AudioService.playMessageChime();
        }
        setState(() {
          _conversationMessages = messages;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadDetails() async {
    setState(() => _isLoading = true);
    try {
      final details = await _service.getTextReadingById(widget.requestId);
      _textReading = details;

      if (details != null && details.finalReadingText != null) {
        _finalReadingController.text = details.finalReadingText!;
      }

      final messages = await _service.getServiceMessages(widget.requestId, entityType: 2);
      _conversationMessages = messages;
    } catch (e) {
      debugPrint("Error loading reading details: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitClarificationQuery() async {
    final queryText = _clarificationController.text.trim();
    if (queryText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please write your clarification query.")),
      );
      return;
    }

    final userProv = Provider.of<UserProvider>(context, listen: false);
    final user = userProv.user;
    final advisorName = user?.displayName ?? user?.screenName ?? "Advisor";
    final advisorId = user?.id ?? "";

    setState(() => _isSubmitting = true);

    final payload = {
      'MessageText': queryText,
      'EntityTypeId': 2,
      'EntityId': widget.requestId,
      'ClientId': _textReading?.userId ?? "",
      'AdvisorLoginId': advisorId,
      'UserName': advisorName,
      'IsAdvisor': true,
    };

    try {
      await _service.createServiceMessage(payload);
      if (!mounted) return;
      _clarificationController.clear();
      _isRaiseQueryOpen = false;
      _showClarificationSentDialog();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to send query: ${e.toString()}")),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitFinalReading() async {
    final finalText = _finalReadingController.text.trim();
    if (finalText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please write your final reading text.")),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await _service.submitFinalTextReading(
        id: widget.requestId,
        text: finalText,
      );
      if (!mounted) return;
      _isFinalSubmissionOpen = false;
      _isRaiseQueryOpen = false;
      _showFinalReadingCompletedDialog();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Submission failed: ${e.toString()}")),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showFinalReadingCompletedDialog() {
    final clientName = _textReading?.customerName.isNotEmpty == true ? _textReading!.customerName : "Customer";
    final priceStr = _textReading != null ? "\$${_textReading!.price.toStringAsFixed(2)}" : "—";

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFF16A34A), width: 1.5),
        ),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF16A34A), width: 2),
              ),
              child: const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 50),
            ),
            const SizedBox(height: 18),
            const Text(
              "Reading Completed!",
              style: TextStyle(color: Color(0xFF0F172A), fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              "Your final reading has been successfully delivered to $clientName. The order is now completed and $priceStr has been credited to your account.",
              style: const TextStyle(color: Color(0xFF475569), fontSize: 13, height: 1.4),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF369A23),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 18),
                label: const Text(
                  "Return to Requests List",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context, true);
                },
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _loadDetails();
              },
              child: const Text(
                "Stay & View Completed Reading",
                style: TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showClarificationSentDialog() {
    final clientName = _textReading?.customerName.isNotEmpty == true ? _textReading!.customerName : "Customer";

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFD97706), width: 1.5),
        ),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFD97706), width: 2),
              ),
              child: const Icon(Icons.help_outline_rounded, color: Color(0xFFB45309), size: 44),
            ),
            const SizedBox(height: 18),
            const Text(
              "Clarification Query Sent!",
              style: TextStyle(color: Color(0xFF0F172A), fontSize: 19, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              "Your query has been sent to $clientName. The reading request remains in progress and you will be notified when they reply.",
              style: const TextStyle(color: Color(0xFF475569), fontSize: 13, height: 1.4),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFB45309),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 18),
                label: const Text(
                  "Back to Requests List",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context, true);
                },
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _loadDetails();
              },
              child: const Text(
                "Stay on Thread",
                style: TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userProv = Provider.of<UserProvider>(context);
    final currentAdvisorId = userProv.user?.id ?? "";

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Reading Request #${widget.requestId}",
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
        ),
        actions: const [
          NotificationBellButton(),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary)))
          : _textReading == null
              ? const Center(child: Text("Reading request not found.", style: TextStyle(color: Color(0xFF475569))))
              : SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 48),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header Card with POI & Client Info
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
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
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      const Icon(Icons.person_pin_rounded, color: AppColors.primary, size: 22),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _textReading!.customerName.isNotEmpty
                                              ? _textReading!.customerName
                                              : "Client Request",
                                          style: const TextStyle(
                                            color: Color(0xFF0F172A),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _textReading!.isCompleted
                                        ? const Color(0xFFDCFCE7)
                                        : const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: _textReading!.isCompleted
                                          ? const Color(0xFF86EFAC)
                                          : const Color(0xFFFDE68A),
                                    ),
                                  ),
                                  child: Text(
                                    _textReading!.isCompleted ? "COMPLETED" : "IN PROGRESS",
                                    style: TextStyle(
                                      color: _textReading!.isCompleted ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(color: Color(0xFFF1F5F9), height: 24),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildDetailTile(
                                    label: "DOB of POI",
                                    value: _textReading!.dob != null
                                        ? DateFormat('dd/MM/yyyy').format(_textReading!.dob!)
                                        : "Not provided",
                                    icon: Icons.cake_rounded,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildDetailTile(
                                    label: "Request Date",
                                    value: _textReading!.createdOn != null
                                        ? DateFormat('dd/MM/yyyy, h:mm a').format(_textReading!.createdOn!)
                                        : "Recent",
                                    icon: Icons.calendar_today_rounded,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildDetailTile(
                                    label: "Gender",
                                    value: _textReading!.gender.toUpperCase(),
                                    icon: Icons.wc_rounded,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildDetailTile(
                                    label: "Price / Earnings",
                                    value: "\$${_textReading!.price.toStringAsFixed(2)}",
                                    icon: Icons.payments_rounded,
                                    valueColor: const Color(0xFF16A34A),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Customer Question Card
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
                              "SPECIFIC QUESTION",
                              style: TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.4),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _textReading!.specQuestion != null && _textReading!.specQuestion!.isNotEmpty
                                  ? _textReading!.specQuestion!
                                  : "No specific question provided.",
                              style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13, height: 1.45),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // General Description Card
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
                              "GENERAL SITUATION & CONTEXT",
                              style: TextStyle(color: Color(0xFFB45309), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.4),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _textReading!.generalDescription,
                              style: const TextStyle(color: Color(0xFF475569), fontSize: 13, height: 1.45),
                            ),
                          ],
                        ),
                      ),

                      // Attachment if present
                      if (_textReading!.photoUrl != null && _textReading!.photoUrl!.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.attach_file_rounded, color: AppColors.primary, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  "Attachment: ${_textReading!.photoUrl!.split('/').last}",
                                  style: const TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w500),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Conversation & Clarifications thread
                      if (_conversationMessages.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Conversation & Clarifications",
                              style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            Text(
                              "${_conversationMessages.length} message${_conversationMessages.length == 1 ? '' : 's'}",
                              style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ..._conversationMessages.map((msg) {
                          final isAdv = msg.isAdvisor == true ||
                              (msg.userId == currentAdvisorId || msg.advisorLoginId == currentAdvisorId);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isAdv ? const Color(0xFFFFFBEB) : const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isAdv ? const Color(0xFFFDE68A) : const Color(0xFFBBF7D0),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              isAdv ? "You (Advisor)" : (msg.userName ?? "Customer"),
                                              style: TextStyle(
                                                color: isAdv ? const Color(0xFFB45309) : const Color(0xFF15803D),
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: isAdv ? const Color(0xFFFEF3C7) : const Color(0xFFDCFCE7),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              isAdv ? "Clarification" : "Customer Reply",
                                              style: TextStyle(
                                                color: isAdv ? const Color(0xFFB45309) : const Color(0xFF15803D),
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      DateFormat('dd/MM/yyyy, h:mm a').format(msg.createDate),
                                      style: const TextStyle(color: Color(0xFF64748B), fontSize: 10),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  msg.messageText,
                                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13, height: 1.35),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ],

                      // Completed Reading Display
                      if (_textReading!.isCompleted && _textReading!.finalReadingText != null) ...[
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: const [
                                  Icon(Icons.check_circle_rounded, color: Color(0xFF15803D), size: 20),
                                  SizedBox(width: 8),
                                  Text(
                                    "Completed Reading Delivered",
                                    style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _textReading!.finalReadingText!,
                                style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14, height: 1.5),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Action Buttons for In-Progress Reading
                      if (!_textReading!.isCompleted) ...[
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _isRaiseQueryOpen ? const Color(0xFFB45309) : Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    side: const BorderSide(color: Color(0xFFD97706)),
                                  ),
                                ),
                                onPressed: () {
                                  setState(() {
                                    _isRaiseQueryOpen = !_isRaiseQueryOpen;
                                    _isFinalSubmissionOpen = false;
                                  });
                                },
                                child: Text(
                                  "Ask Clarification Query",
                                  style: TextStyle(
                                    color: _isRaiseQueryOpen ? Colors.white : const Color(0xFFB45309),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _isFinalSubmissionOpen ? const Color(0xFF369A23) : Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    side: const BorderSide(color: Color(0xFF369A23)),
                                  ),
                                ),
                                onPressed: () {
                                  setState(() {
                                    _isFinalSubmissionOpen = !_isFinalSubmissionOpen;
                                    _isRaiseQueryOpen = false;
                                  });
                                },
                                child: Text(
                                  "Submit Final Reading",
                                  style: TextStyle(
                                    color: _isFinalSubmissionOpen ? Colors.white : const Color(0xFF15803D),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Expandable Clarification Query Box
                        if (_isRaiseQueryOpen) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFFDE68A)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      "Clarification Query to Customer",
                                      style: TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        "Keeps Reading In Progress",
                                        style: TextStyle(color: Color(0xFFB45309), fontSize: 10, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  "Ask the customer a question if you need more details. This will NOT complete the order.",
                                  style: TextStyle(color: Color(0xFF475569), fontSize: 11),
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _clarificationController,
                                  maxLines: 3,
                                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13),
                                  decoration: InputDecoration(
                                    hintText: "Write your clarification query for the customer...",
                                    hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                                    filled: true,
                                    fillColor: Colors.white,
                                    contentPadding: const EdgeInsets.all(12),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFD97706))),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFB45309),
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    onPressed: _isSubmitting ? null : _submitClarificationQuery,
                                    child: _isSubmitting
                                        ? const SizedBox(
                                            height: 16,
                                            width: 16,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                          )
                                        : const Text(
                                            "Send Query to Customer",
                                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Expandable Final Submission Box
                        if (_isFinalSubmissionOpen) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFBBF7D0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      "Final Reading Submission",
                                      style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        "Completes Order",
                                        style: TextStyle(color: Color(0xFF15803D), fontSize: 10, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  "Provide your completed reading. Submitting this delivers your answer, completes the order, and credits your account.",
                                  style: TextStyle(color: Color(0xFF475569), fontSize: 11),
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _finalReadingController,
                                  maxLines: 6,
                                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13),
                                  decoration: InputDecoration(
                                    hintText: "Write your complete final reading submission...",
                                    hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                                    filled: true,
                                    fillColor: Colors.white,
                                    contentPadding: const EdgeInsets.all(12),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF369A23))),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF369A23),
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    onPressed: _isSubmitting ? null : _submitFinalReading,
                                    child: _isSubmitting
                                        ? const SizedBox(
                                            height: 16,
                                            width: 16,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                          )
                                        : const Text(
                                            "Submit Final Reading & Complete",
                                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
    );
  }

  Widget _buildDetailTile({
    required String label,
    required String value,
    required IconData icon,
    Color? valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(color: Color(0xFF64748B), fontSize: 10)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(color: valueColor ?? const Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
