import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/network/api_exception.dart';
import '../../core/services/audio_service.dart';
import '../../core/utils/file_picker_helper.dart';
import '../../models/advisor_model.dart';
import '../../models/text_reading_model.dart';
import '../../providers/user_provider.dart';
import '../../services/advisor_service.dart';
import '../../services/text_reading_service.dart';
import '../menu_pages/add_funds_screen.dart';
import '../menu_pages/reading_history_screen.dart';
import '../rewards/daily_rewards_screen.dart';
import '../shared/notification_bell_button.dart';

class CustomerTextReadingScreen extends StatefulWidget {
  final AdvisorDto advisor;

  const CustomerTextReadingScreen({
    Key? key,
    required this.advisor,
  }) : super(key: key);

  @override
  State<CustomerTextReadingScreen> createState() => _CustomerTextReadingScreenState();
}

class _CustomerTextReadingScreenState extends State<CustomerTextReadingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = TextReadingService();
  final _advisorService = AdvisorService();
  AdvisorDto? _loadedAdvisor;

  double get _regularPrice =>
      _loadedAdvisor?.textReadingFee ?? widget.advisor.textReadingFee ?? 0.0;

  double get _fastPrice =>
      _loadedAdvisor?.speedupTextReadingFee ?? widget.advisor.speedupTextReadingFee ?? 0.0;

  // Controllers
  final _customerNameController = TextEditingController();
  final _situationController = TextEditingController();
  final _specQuestionController = TextEditingController();
  final _queryReplyController = TextEditingController();

  DateTime? _selectedDob;
  String _selectedGender = 'female';
  PickedFileData? _selectedFile;

  bool _isLoading = true;
  String? _submittingType; // 'regular', 'fast', 'reply', null

  // Existing / Active Text Reading state
  bool _isExistingResponse = false;
  bool _hasAdvisorResponse = false;
  bool _isAdvisorResponded = false;
  bool _hasCompletedReadings = false;
  int _readingId = 0;
  String? _finalReadingText;
  DateTime? _quesDate;
  DateTime? _resDate;
  List<ServiceMessageModel> _conversationMessages = [];
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadAdvisorDetails();
    _loadTextReadings();
    _startPolling();
  }

  Future<void> _loadAdvisorDetails() async {
    try {
      final adv = await _advisorService.getAdvisorById(_getAdvisorId());
      if (mounted) {
        setState(() => _loadedAdvisor = adv);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _customerNameController.dispose();
    _situationController.dispose();
    _specQuestionController.dispose();
    _queryReplyController.dispose();
    super.dispose();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _silentPollReading());
  }

  Future<void> _silentPollReading() async {
    if (!mounted || !_isExistingResponse || _readingId <= 0) return;
    try {
      final messages = await _service.getServiceMessages(_readingId, entityType: 2);
      if (!mounted) return;
      if (messages.length > _conversationMessages.length) {
        final hasNewAdv = messages.skip(_conversationMessages.length).any((m) => m.isAdvisor == true);
        if (hasNewAdv) {
          AudioService.playMessageChime();
        }
        setState(() {
          _conversationMessages = messages;
          _hasAdvisorResponse = true;
          _isAdvisorResponded = messages.isNotEmpty && (messages.last.isAdvisor == true);
        });
      }
    } catch (_) {}
  }

  String _getAdvisorId() {
    final adv = widget.advisor;
    if (adv.loginId != null && adv.loginId!.isNotEmpty) return adv.loginId!;
    if (adv.advisorId != null && adv.advisorId!.isNotEmpty) return adv.advisorId!;
    return adv.id;
  }

  Future<void> _loadTextReadings() async {
    setState(() => _isLoading = true);
    try {
      final userProv = Provider.of<UserProvider>(context, listen: false);
      userProv.fetchUserProfile();

      final readings = await _service.getCustomerTextReadings();
      final advId = _getAdvisorId();

      final advisorReadings = readings.where((r) {
        final rAdvId = r.advisorId;
        final rProfileId = r.advisorProfileId ?? '';
        return rAdvId == advId ||
            rProfileId == advId ||
            rAdvId == widget.advisor.id ||
            rProfileId == widget.advisor.id;
      }).toList();

      _hasCompletedReadings = advisorReadings.any((r) {
        final st = (r.status ?? '').toLowerCase().trim();
        return r.isCompleted || r.completedOn != null || st == 'completed' || st == 'cancelled';
      });

      final pendingReadings = advisorReadings.where((r) {
        final st = (r.status ?? '').toLowerCase().trim();
        final isFinished = r.isCompleted || r.completedOn != null || st == 'completed' || st == 'cancelled';
        return !isFinished;
      }).toList();

      pendingReadings.sort((a, b) {
        final tA = a.createdOn?.millisecondsSinceEpoch ?? 0;
        final tB = b.createdOn?.millisecondsSinceEpoch ?? 0;
        return tB.compareTo(tA);
      });

      if (pendingReadings.isNotEmpty) {
        final activeReading = pendingReadings.first;
        _isExistingResponse = true;
        _readingId = activeReading.id;
        _customerNameController.text = activeReading.customerName;
        _selectedDob = activeReading.dob;

        String genderVal = activeReading.gender.toLowerCase().trim();
        if (genderVal == 'na' || genderVal == 'other' || genderVal == 'prefer_not_to_say') {
          genderVal = 'prefer_not_say';
        }
        _selectedGender = genderVal.isNotEmpty ? genderVal : 'prefer_not_say';

        _situationController.text = activeReading.generalDescription;
        _specQuestionController.text = activeReading.specQuestion ?? '';
        _quesDate = activeReading.createdOn;

        final hasFinalText = activeReading.finalReadingText != null &&
            activeReading.finalReadingText!.trim().isNotEmpty;
        _finalReadingText = hasFinalText ? activeReading.finalReadingText : null;
        _resDate = activeReading.completedOn ?? activeReading.createdOn;

        final messages = await _service.getServiceMessages(_readingId, entityType: 2);
        _conversationMessages = messages;

        final hasMessages = messages.isNotEmpty;
        _hasAdvisorResponse = hasFinalText || hasMessages;

        if (hasMessages) {
          final lastMsg = messages.last;
          final isLastFromAdv = lastMsg.isAdvisor != null
              ? lastMsg.isAdvisor!
              : (lastMsg.userId == advId || lastMsg.advisorLoginId == advId);

          _isAdvisorResponded = !activeReading.isCompleted &&
              activeReading.status != 'Completed' &&
              activeReading.status != 'Cancelled' &&
              isLastFromAdv;
        } else {
          _isAdvisorResponded = false;
        }
      } else {
        _isExistingResponse = false;
        _readingId = 0;
        _finalReadingText = null;
        _conversationMessages = [];
        _hasAdvisorResponse = false;
        _isAdvisorResponded = false;
      }
    } catch (e) {
      debugPrint("Error loading text readings: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickFile() async {
    final picked = await FilePickerHelper.pickFile(
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf', 'doc', 'docx'],
    );
    if (picked != null) {
      setState(() => _selectedFile = picked);
    }
  }

  Future<void> _submitRequest({required bool isFastTrack}) async {
    if (_submittingType != null) return;
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDob == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFDC2626),
          content: Text("Date of Birth is required."),
        ),
      );
      return;
    }

    final situationText = _situationController.text.trim();
    if (situationText.length < 150 || situationText.length > 3000) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFB45309),
          content: Text("Must be between 150 and 3000 characters (currently ${situationText.length})."),
        ),
      );
      return;
    }

    final userProv = Provider.of<UserProvider>(context, listen: false);
    final userScreenName = userProv.user?.screenName ?? userProv.user?.displayName ?? '';
    final price = isFastTrack ? _fastPrice : _regularPrice;

    if (price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This text reading tier is not configured for this advisor.'),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }

    if (userProv.userBalance < price) {
      _showRechargeDialog(price);
      return;
    }

    setState(() => _submittingType = isFastTrack ? 'fast' : 'regular');

    final payload = {
      'customerName': _customerNameController.text.trim(),
      'dob': DateFormat('yyyy-MM-dd').format(_selectedDob!),
      'gender': _selectedGender,
      'generalDescription': situationText,
      'specQuestion': _specQuestionController.text.trim(),
      'advisorId': _getAdvisorId(),
      'price': price,
      'userScreenName': userScreenName,
      'readingType': isFastTrack,
    };

    try {
      final res = await _service.createTextReading(payload);

      if (res is Map && res['message'] == "Prev Text Reading is not completed yet") {
        if (!mounted) return;
        _showAlertDialog(
          title: "Active Request Pending",
          message: "Your previous Text Reading request with this advisor is still in progress.",
        );
        setState(() => _submittingType = null);
        return;
      }

      int newId = 0;
      if (res is Map) {
        newId = res['id'] ?? res['Id'] ?? 0;
      }

      if (_selectedFile != null && newId > 0) {
        try {
          await _service.uploadTextReadingFile(newId, _selectedFile!.bytes, _selectedFile!.name);
        } catch (uploadErr) {
          debugPrint("File upload warning: $uploadErr");
        }
      }

      userProv.fetchUserProfile();

      if (!mounted) return;
      _showSubmissionSuccessDialog(isFastTrack: isFastTrack);
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.statusCode == 400) {
        _showRechargeDialog(price);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Submission failed: ${e.toString()}")),
        );
      }
    } finally {
      if (mounted) setState(() => _submittingType = null);
    }
  }

  Future<void> _submitCustomerReply() async {
    final queryText = _queryReplyController.text.trim();
    if (queryText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please type your reply before sending.")),
      );
      return;
    }

    final userProv = Provider.of<UserProvider>(context, listen: false);
    final userName = userProv.user?.displayName ?? userProv.user?.screenName ?? "Customer";

    final localMsg = ServiceMessageModel(
      messageId: DateTime.now().millisecondsSinceEpoch,
      entityId: _readingId,
      entityTypeId: 2,
      messageText: queryText,
      userId: userProv.user?.id ?? "",
      userName: userName,
      isAdvisor: false,
      createDate: DateTime.now(),
    );

    setState(() {
      _conversationMessages.add(localMsg);
      _submittingType = 'reply';
    });
    _queryReplyController.clear();

    final payload = {
      'MessageText': queryText,
      'EntityTypeId': 2,
      'EntityId': _readingId,
      'ClientId': userProv.user?.id ?? "",
      'advisorLoginId': _getAdvisorId(),
      'UserName': userName,
    };

    try {
      await _service.createServiceMessage(payload);
      if (!mounted) return;
      _showReplySuccessDialog();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to send reply: ${e.toString()}")),
      );
    } finally {
      if (mounted) setState(() => _submittingType = null);
    }
  }

  void _showSubmissionSuccessDialog({required bool isFastTrack}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(color: Color(0xFFDCFCE7), shape: BoxShape.circle),
              child: const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 46),
            ),
            const SizedBox(height: 16),
            const Text(
              "Request Submitted!",
              style: TextStyle(color: Color(0xFF0F172A), fontSize: 19, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isFastTrack
                  ? "Your Fast Service reading request has been delivered to ${widget.advisor.name}. Expected reply within 1 hour."
                  : "Your Regular Service reading request has been delivered to ${widget.advisor.name}. Expected reply within 24 hours.",
              style: const TextStyle(color: Color(0xFF475569), fontSize: 13, height: 1.4),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _loadTextReadings();
                },
                child: const Text("Track My Reading", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
              },
              child: const Text("Return to Advisor Profile", style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }

  void _showReplySuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(color: Color(0xFFDCFCE7), shape: BoxShape.circle),
              child: const Icon(Icons.send_rounded, color: Color(0xFF16A34A), size: 42),
            ),
            const SizedBox(height: 16),
            const Text(
              "Reply Delivered!",
              style: TextStyle(color: Color(0xFF0F172A), fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              "Your clarification has been submitted to ${widget.advisor.name}.",
              style: const TextStyle(color: Color(0xFF475569), fontSize: 13, height: 1.4),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _loadTextReadings();
                },
                child: const Text("View Conversation", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRechargeDialog(double requiredAmount) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: const [
            Icon(Icons.account_balance_wallet_rounded, color: Color(0xFFD97706), size: 24),
            SizedBox(width: 8),
            Text("Insufficient Balance", style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 17)),
          ],
        ),
        content: Text(
          "This reading requires \$${requiredAmount.toStringAsFixed(2)}. Please add funds to your wallet to continue.",
          style: const TextStyle(color: Color(0xFF475569), fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel", style: TextStyle(color: Color(0xFF64748B))),
          ),
          TextButton.icon(
            icon: const Icon(Icons.auto_awesome_rounded, size: 16, color: AppColors.primary),
            label: const Text("Redeem Points", style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
            onPressed: () async {
              Navigator.pop(ctx);
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DailyRewardsScreen(initialTab: 6)),
              );
              _loadTextReadings();
            },
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF369A23),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text("Add Funds", style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () async {
              Navigator.pop(ctx);
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddFundsScreen()));
              _loadTextReadings();
            },
          ),
        ],
      ),
    );
  }

  void _showAlertDialog({required String title, required String message}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title, style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold)),
        content: Text(message, style: const TextStyle(color: Color(0xFF475569), fontSize: 14)),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx),
            child: const Text("OK", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration({String? hintText, Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userProv = Provider.of<UserProvider>(context);
    final userScreenName = userProv.user?.screenName ?? userProv.user?.displayName ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Text Reading • ${widget.advisor.name}",
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
        ),
        actions: const [
          NotificationBellButton(),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.03),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Info banner when past readings are completed (matching web)
                          if (_hasCompletedReadings && !_isExistingResponse) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFBFDBFE)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: const [
                                      Icon(Icons.check_circle_outline_rounded, color: Color(0xFF2563EB), size: 20),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          "Your previous reading with this advisor is completed. Completed & cancelled readings can be viewed in Reading History.",
                                          style: TextStyle(color: Color(0xFF1E3A8A), fontSize: 12.5, height: 1.4),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: InkWell(
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(builder: (_) => const ReadingHistoryScreen()),
                                        );
                                      },
                                      child: const Text(
                                        "View Reading History →",
                                        style: TextStyle(
                                          color: Color(0xFF1D4ED8),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],

                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Display Name & POI Name
                                const Text("Display Name", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF334155))),
                                const SizedBox(height: 6),
                                TextFormField(
                                  initialValue: userScreenName,
                                  enabled: false,
                                  style: const TextStyle(color: Color(0xFF475569), fontSize: 14),
                                  decoration: _fieldDecoration().copyWith(fillColor: const Color(0xFFF8FAFC)),
                                ),
                                const SizedBox(height: 16),

                                const Text("POI Name *", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF334155))),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _customerNameController,
                                  enabled: !_isExistingResponse,
                                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14),
                                  decoration: _fieldDecoration(hintText: "Enter your POI name"),
                                  validator: (val) => (val == null || val.trim().isEmpty) ? "POI Name is required." : null,
                                ),
                                const SizedBox(height: 16),

                                // DOB of POI
                                RichText(
                                  text: const TextSpan(
                                    style: TextStyle(fontSize: 13, color: Color(0xFF334155)),
                                    children: [
                                      TextSpan(text: "DOB of POI ", style: TextStyle(fontWeight: FontWeight.w600)),
                                      TextSpan(text: "(Person of interest related to reading)", style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.normal)),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                InkWell(
                                  onTap: _isExistingResponse
                                      ? null
                                      : () async {
                                          final now = DateTime.now();
                                          final picked = await showDatePicker(
                                            context: context,
                                            initialDate: _selectedDob ?? DateTime(now.year - 25, 1, 1),
                                            firstDate: DateTime(1900),
                                            lastDate: now,
                                            builder: (context, child) {
                                              return Theme(
                                                data: Theme.of(context).copyWith(
                                                  colorScheme: const ColorScheme.light(
                                                    primary: AppColors.primary,
                                                    onPrimary: Colors.white,
                                                    onSurface: Color(0xFF0F172A),
                                                  ),
                                                ),
                                                child: child!,
                                              );
                                            },
                                          );
                                          if (picked != null) setState(() => _selectedDob = picked);
                                        },
                                  borderRadius: BorderRadius.circular(10),
                                  child: InputDecorator(
                                    decoration: _fieldDecoration(
                                      suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18, color: Color(0xFF64748B)),
                                    ).copyWith(fillColor: _isExistingResponse ? const Color(0xFFF8FAFC) : Colors.white),
                                    child: Text(
                                      _selectedDob != null ? DateFormat('yyyy-MM-dd').format(_selectedDob!) : "Select date",
                                      style: TextStyle(
                                        color: _selectedDob != null ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Gender *
                                const Text("Gender *", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF334155))),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 16,
                                  runSpacing: 4,
                                  children: [
                                    _buildGenderRadio('male', 'Male'),
                                    _buildGenderRadio('female', 'Female'),
                                    _buildGenderRadio('prefer_not_say', 'Prefer not to say'),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                // General Situation *
                                const Text("General Situation *", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF334155))),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _situationController,
                                  enabled: !_isExistingResponse,
                                  maxLines: 5,
                                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14),
                                  decoration: _fieldDecoration(hintText: "Please enter a description between 150 and 3000 characters")
                                      .copyWith(fillColor: _isExistingResponse ? const Color(0xFFF8FAFC) : Colors.white),
                                ),
                                const SizedBox(height: 16),

                                // Specific Questions & File Upload (only for new request, matching web)
                                if (!_isExistingResponse) ...[
                                  const Text("Specific Questions", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF334155))),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: _specQuestionController,
                                    maxLines: 3,
                                    style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14),
                                    decoration: _fieldDecoration(hintText: "You can ask specific questions here"),
                                  ),
                                  const SizedBox(height: 16),

                                  const Text("Upload POI Photos", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF334155))),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(0xFF1D4ED8),
                                          backgroundColor: const Color(0xFFEFF6FF),
                                          side: const BorderSide(color: Color(0xFFBFDBFE)),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                        ),
                                        icon: const Icon(Icons.upload_file_rounded, size: 18),
                                        label: const Text("Choose File", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                        onPressed: _pickFile,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          _selectedFile != null ? _selectedFile!.name : "No file chosen",
                                          style: TextStyle(
                                            color: _selectedFile != null ? const Color(0xFF15803D) : const Color(0xFF64748B),
                                            fontSize: 12.5,
                                            fontWeight: _selectedFile != null ? FontWeight.w600 : FontWeight.normal,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    "Please make sure the document does not contain any contact information.",
                                    style: TextStyle(color: Color(0xFF64748B), fontSize: 11.5),
                                  ),
                                ],

                                // Existing Request Status, Clarifications & Final Reading (matching web)
                                if (_isExistingResponse) ...[
                                  const SizedBox(height: 8),
                                  _buildExistingReadingSection(),
                                ],

                                // Reply to Advisor (when advisor responded with clarification)
                                if (_isAdvisorResponded) ...[
                                  const SizedBox(height: 20),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text("Reply to Advisor", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Color(0xFF1E293B))),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFAF5FF),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: const Color(0xFFE9D5FF)),
                                        ),
                                        child: const Text("Clarification requested", style: TextStyle(color: Color(0xFF7E22CE), fontSize: 11, fontWeight: FontWeight.w600)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    "The advisor has asked a question regarding your reading. Please provide your reply below:",
                                    style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _queryReplyController,
                                    maxLines: 3,
                                    style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14),
                                    decoration: _fieldDecoration(hintText: "Type your reply here..."),
                                  ),
                                ],

                                // Action Buttons (matching web Regular $9.99 / Fast $19.99 or Send Reply)
                                const SizedBox(height: 24),
                                const Divider(color: Color(0xFFF1F5F9)),
                                const SizedBox(height: 16),

                                if (!_isExistingResponse)
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      final isWide = constraints.maxWidth > 460;
                                      final regLabel = _regularPrice > 0
                                          ? "Regular Service \$${_regularPrice.toStringAsFixed(2)}"
                                          : "Regular Service (N/A)";
                                      final fastLabel = _fastPrice > 0
                                          ? "Fast Service \$${_fastPrice.toStringAsFixed(2)}"
                                          : "Fast Service (N/A)";
                                      final regularBtn = _buildSubmitTierButton(
                                        title: regLabel,
                                        subtitle: "WITHIN 24 HRS",
                                        color: const Color(0xFF2563EB),
                                        isLoading: _submittingType == 'regular',
                                        onPressed: (_submittingType != null || _regularPrice <= 0)
                                            ? null
                                            : () => _submitRequest(isFastTrack: false),
                                      );
                                      final fastBtn = _buildSubmitTierButton(
                                        title: fastLabel,
                                        subtitle: "WITHIN 1 HR",
                                        color: const Color(0xFF9333EA),
                                        isLoading: _submittingType == 'fast',
                                        onPressed: (_submittingType != null || _fastPrice <= 0)
                                            ? null
                                            : () => _submitRequest(isFastTrack: true),
                                      );

                                      if (isWide) {
                                        return Row(
                                          children: [
                                            Expanded(child: regularBtn),
                                            const SizedBox(width: 12),
                                            Expanded(child: fastBtn),
                                          ],
                                        );
                                      }
                                      return Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          regularBtn,
                                          const SizedBox(height: 12),
                                          fastBtn,
                                        ],
                                      );
                                    },
                                  ),

                                if (_isAdvisorResponded)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF2563EB),
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                      onPressed: _submittingType != null ? null : _submitCustomerReply,
                                      child: _submittingType == 'reply'
                                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                          : const Text("Send Reply", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildGenderRadio(String value, String label) {
    return InkWell(
      onTap: _isExistingResponse ? null : () => setState(() => _selectedGender = value),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Radio<String>(
            value: value,
            groupValue: _selectedGender,
            activeColor: AppColors.primary,
            fillColor: WidgetStateProperty.resolveWith<Color>((states) {
              if (states.contains(WidgetState.selected)) return AppColors.primary;
              return const Color(0xFF64748B);
            }),
            onChanged: _isExistingResponse ? null : (v) => setState(() => _selectedGender = v ?? value),
          ),
          Text(label, style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13.5, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _buildSubmitTierButton({
    required String title,
    required String subtitle,
    required Color color,
    required bool isLoading,
    required VoidCallback? onPressed,
  }) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: onPressed,
      child: isLoading
          ? const SizedBox(
              height: 22,
              width: 22,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white70, letterSpacing: 0.6)),
              ],
            ),
    );
  }

  Widget _buildExistingReadingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Status Header
        Container(
          padding: const EdgeInsets.only(bottom: 12),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0)))),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Reading Request Status", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: Color(0xFF1E293B))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _hasAdvisorResponse ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _hasAdvisorResponse ? const Color(0xFFBBF7D0) : const Color(0xFFFDE68A)),
                ),
                child: Text(
                  _hasAdvisorResponse ? "Response Received" : "Awaiting Advisor",
                  style: TextStyle(
                    color: _hasAdvisorResponse ? const Color(0xFF15803D) : const Color(0xFFB45309),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Q&A Container
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Your Question
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF1F5F9)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("YOUR QUESTION", style: TextStyle(color: Color(0xFF2563EB), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                        if (_quesDate != null)
                          Text(DateFormat('MMM d, yyyy').format(_quesDate!), style: const TextStyle(color: Color(0xFF64748B), fontSize: 11)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _specQuestionController.text.trim().isNotEmpty
                          ? _specQuestionController.text.trim()
                          : "No specific question provided.",
                      style: const TextStyle(color: Color(0xFF1E293B), fontSize: 13.5, height: 1.45),
                    ),
                  ],
                ),
              ),

              if (!_hasAdvisorResponse) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.access_time_rounded, color: Color(0xFFD97706), size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Waiting for Advisor Response", style: TextStyle(color: Color(0xFF78350F), fontWeight: FontWeight.w600, fontSize: 13.5)),
                            const SizedBox(height: 4),
                            Text(
                              "Your reading request is currently with ${widget.advisor.name}. You will see their reading and any clarification messages here once they respond.",
                              style: const TextStyle(color: Color(0xFF92400E), fontSize: 12, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_conversationMessages.isNotEmpty) ...[
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Clarifications & Queries", style: TextStyle(color: Color(0xFF334155), fontSize: 12, fontWeight: FontWeight.bold)),
                    Text("${_conversationMessages.length} message${_conversationMessages.length == 1 ? '' : 's'}",
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 8),
                ..._conversationMessages.map((item) {
                  final isAdv = item.isAdvisor == true;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isAdv ? const Color(0xFFFFFBEB) : const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: isAdv ? const Color(0xFFFDE68A) : const Color(0xFFA7F3D0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isAdv ? "${widget.advisor.name} (Clarification)" : "You (Reply)",
                              style: TextStyle(
                                color: isAdv ? const Color(0xFF92400E) : const Color(0xFF065F46),
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              DateFormat('dd/MM/yyyy, h:mm a').format(item.createDate),
                              style: TextStyle(color: isAdv ? const Color(0xFFB45309) : const Color(0xFF047857), fontSize: 10.5),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.messageText,
                          style: TextStyle(
                            color: isAdv ? const Color(0xFF451A03) : const Color(0xFF064E3B),
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ],

              if (_finalReadingText != null && _finalReadingText!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("ADVISOR'S FINAL READING", style: TextStyle(color: Color(0xFF065F46), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                          if (_resDate != null)
                            Text(DateFormat('MMM d, yyyy').format(_resDate!), style: const TextStyle(color: Color(0xFF047857), fontSize: 11)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _finalReadingText!.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
                        style: const TextStyle(color: Color(0xFF1E293B), fontSize: 13.5, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
