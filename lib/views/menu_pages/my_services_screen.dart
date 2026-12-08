import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_styles.dart';
import '../../providers/home_provider.dart';
import '../../providers/user_provider.dart';
import '../../services/advisor_service.dart';
import '../shared/app_footer_widget.dart';
import '../shared/custom_button.dart';
import '../shared/custom_text_field.dart';
import '../shared/notification_bell_button.dart';

class MyServicesScreen extends StatefulWidget {
  const MyServicesScreen({Key? key}) : super(key: key);

  @override
  State<MyServicesScreen> createState() => _MyServicesScreenState();
}

class _MyServicesScreenState extends State<MyServicesScreen> {
  final AdvisorService _advisorService = AdvisorService();
  final TextEditingController _liveRateController = TextEditingController();
  final TextEditingController _textReadingRateController = TextEditingController();
  final TextEditingController _expressTextRateController = TextEditingController();

  bool _chatEnabled = false;
  bool _voiceEnabled = false;
  bool _videoEnabled = false;
  bool _textReadingEnabled = false;
  String _phone1 = '';
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void dispose() {
    _liveRateController.dispose();
    _textReadingRateController.dispose();
    _expressTextRateController.dispose();
    super.dispose();
  }

  double _parseDouble(dynamic val) {
    if (val is num) return val.toDouble();
    if (val != null) return double.tryParse(val.toString()) ?? 0.0;
    return 0.0;
  }

  Future<void> _loadData() async {
    final userProv = Provider.of<UserProvider>(context, listen: false);
    final isAdvisor = userProv.isAdvisor;

    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }

    if (!isAdvisor) {
      final homeProv = Provider.of<HomeProvider>(context, listen: false);
      if (homeProv.advisors.isEmpty) {
        await homeProv.initHomeData();
      }
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    try {
      final details = await _advisorService.getAdvisorProfileDetails();
      if (!mounted) return;

      if (details == null) {
        setState(() {
          _isLoading = false;
          _loadError = "Unable to load advisor pricing from server.";
        });
        return;
      }

      final profile = (details['userProfile'] is Map<String, dynamic>)
          ? details['userProfile'] as Map<String, dynamic>
          : details;

      final fee = _parseDouble(details['fee'] ?? details['Fee'] ?? profile['fee'] ?? profile['Fee']);
      final offeredFee = _parseDouble(details['offeredFee'] ?? details['OfferedFee'] ?? profile['offeredFee']);
      final effectiveLiveFee = fee > 0 ? fee : offeredFee;

      final textFee = _parseDouble(details['textReadingFee'] ?? details['TextReadingFee'] ?? profile['textReadingFee']);
      final speedupFee = _parseDouble(
        details['speedupTextReadingFee'] ??
            details['SpeedupTextReadingFee'] ??
            details['hourFee'] ??
            details['HourFee'] ??
            profile['speedupTextReadingFee'],
      );

      final commRaw = (details['commStyles'] ?? details['CommStyles'] ?? profile['commStyles'] ?? '').toString();
      final commParts = commRaw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();

      _liveRateController.text = effectiveLiveFee > 0 ? effectiveLiveFee.toStringAsFixed(2) : '';
      _textReadingRateController.text = textFee > 0 ? textFee.toStringAsFixed(2) : '';
      _expressTextRateController.text = speedupFee > 0 ? speedupFee.toStringAsFixed(2) : '';
      _phone1 = (details['phone1'] ?? details['Phone1'] ?? profile['phone1'] ?? '').toString();

      setState(() {
        _chatEnabled = commParts.contains('1');
        _videoEnabled = commParts.contains('2');
        _voiceEnabled = commParts.contains('3');
        _textReadingEnabled = commParts.contains('4') || textFee > 0;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError = "Error loading advisor pricing.";
        });
      }
    }
  }

  Future<void> _saveServices() async {
    final liveFee = double.tryParse(_liveRateController.text.trim()) ?? 0.0;
    final textFee = double.tryParse(_textReadingRateController.text.trim()) ?? 0.0;
    final expressFee = double.tryParse(_expressTextRateController.text.trim()) ?? 0.0;

    if ((_chatEnabled || _voiceEnabled || _videoEnabled) && liveFee <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter a valid per-minute rate greater than \$0."),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }

    if (_textReadingEnabled && textFee <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter a valid Text Reading fee greater than \$0."),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }

    final userProv = Provider.of<UserProvider>(context, listen: false);
    final selectedStyles = <String>[];
    if (_chatEnabled) selectedStyles.add('1');
    if (_videoEnabled) selectedStyles.add('2');
    if (_voiceEnabled) selectedStyles.add('3');
    if (_textReadingEnabled) selectedStyles.add('4');

    setState(() => _isSaving = true);
    final success = await _advisorService.updateAdvisorPricing({
      'advisorLoginId': userProv.user?.id ?? '',
      'fee': liveFee,
      'textReadingFee': textFee,
      'speedupTextReadingFee': expressFee,
      'commStyles': selectedStyles.join(','),
      'phone1': _phone1,
      'acceptTextReading': _textReadingEnabled,
    });

    if (success) {
      await userProv.fetchWalletSummary();
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? "Services & Pricing rates saved successfully!"
              : "Failed to save pricing rates. Please try again.",
        ),
        backgroundColor: success ? AppColors.successGreen : AppColors.errorRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdvisor = Provider.of<UserProvider>(context).isAdvisor;
    final homeProv = Provider.of<HomeProvider>(context);

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: Text(
          isAdvisor ? "My Services & Pricing Rates" : "Psychic Services & Options",
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
        ),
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
                    // Top Banner
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2B0844), Color(0xFF4C1D95)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2B0844).withOpacity(0.12),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.workspace_premium_rounded, color: AppColors.accentGold, size: 40),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAdvisor ? "Advisor Service Settings" : "Spiritual Reading Offerings",
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isAdvisor
                                      ? "Manage your live session rate, text reading pricing, and enabled communication channels."
                                      : "Browse live chat, voice call, video call, and text reading offerings from verified advisors.",
                                  style: const TextStyle(color: Color(0xFFE9D5FF), fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                      )
                    else if (_loadError != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Column(
                          children: [
                            const Icon(Icons.error_outline_rounded, color: AppColors.errorRed, size: 32),
                            const SizedBox(height: 8),
                            Text(
                              _loadError!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFF334155), fontSize: 13),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _loadData,
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text("Retry"),
                            ),
                          ],
                        ),
                      )
                    else if (isAdvisor) ...[
                      _buildAdvisorPricingBody(),
                    ] else ...[
                      _buildCustomerServicesBody(homeProv),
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

  Widget _buildAdvisorPricingBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Live Sessions Rate Card (Chat, Voice, Video share AdvisorProfile.Fee in backend)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFEADBFF)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2B0844).withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Live Session Rate (\$/min)",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.primary),
                        ),
                        SizedBox(height: 2),
                        Text(
                          "Applies to Live Chat, Voice Call, and Video Call",
                          style: TextStyle(color: AppColors.textSecondaryLight, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 110,
                    height: 42,
                    child: CustomTextField(
                      controller: _liveRateController,
                      hintText: "0.00",
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(color: Color(0xFFF3E8FF), height: 1),
              const SizedBox(height: 8),
              _buildChannelToggleRow(
                title: "Live Psychic Chat",
                subtitle: "SignalR real-time instant messaging",
                icon: Icons.chat_bubble_rounded,
                color: AppColors.accentGold,
                value: _chatEnabled,
                onChanged: (v) => setState(() => _chatEnabled = v),
              ),
              _buildChannelToggleRow(
                title: "Live Voice Call",
                subtitle: "HD voice call consultation",
                icon: Icons.phone_in_talk_rounded,
                color: AppColors.onlineGreen,
                value: _voiceEnabled,
                onChanged: (v) => setState(() => _voiceEnabled = v),
              ),
              _buildChannelToggleRow(
                title: "Live Video Call",
                subtitle: "Face-to-face video consultation",
                icon: Icons.videocam_rounded,
                color: AppColors.accentPurple,
                value: _videoEnabled,
                onChanged: (v) => setState(() => _videoEnabled = v),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Text Reading Pricing Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _textReadingEnabled ? const Color(0xFFEADBFF) : AppColors.errorRed.withOpacity(0.3),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2B0844).withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.mail_outline_rounded, color: AppColors.primary, size: 22),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Text Reading Requests",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.primary),
                        ),
                        SizedBox(height: 2),
                        Text(
                          "Detailed written reading delivered to client inbox",
                          style: TextStyle(color: AppColors.textSecondaryLight, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _textReadingEnabled,
                    activeColor: AppColors.accentGold,
                    onChanged: (v) => setState(() => _textReadingEnabled = v),
                  ),
                ],
              ),
              if (_textReadingEnabled) ...[
                const SizedBox(height: 12),
                const Divider(color: Color(0xFFF3E8FF), height: 1),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Standard Text Reading (\$)",
                      style: TextStyle(color: AppColors.textPrimaryLight, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(
                      width: 110,
                      height: 40,
                      child: CustomTextField(
                        controller: _textReadingRateController,
                        hintText: "0.00",
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Express Text Reading (\$)",
                      style: TextStyle(color: AppColors.textPrimaryLight, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(
                      width: 110,
                      height: 40,
                      child: CustomTextField(
                        controller: _expressTextRateController,
                        hintText: "0.00",
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 24),

        CustomButton(
          text: _isSaving ? "Saving Settings..." : "Save Pricing & Rates",
          icon: Icons.save_rounded,
          isLoading: _isSaving,
          onPressed: _saveServices,
        ),
      ],
    );
  }

  Widget _buildChannelToggleRow({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.14), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: Color(0xFF0F172A))),
                Text(subtitle, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
              ],
            ),
          ),
          Switch(
            value: value,
            activeColor: AppColors.accentGold,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerServicesBody(HomeProvider homeProv) {
    final advisors = homeProv.advisors;
    double? minLiveRate;
    double? minTextRate;
    for (final adv in advisors) {
      final liveRate = adv.offeredFee > 0 ? adv.offeredFee : (adv.fee > 0 ? adv.fee : adv.pricePerMinute);
      if (liveRate > 0 && (minLiveRate == null || liveRate < minLiveRate)) {
        minLiveRate = liveRate;
      }
      final tFee = adv.textReadingFee ?? 0.0;
      if (tFee > 0 && (minTextRate == null || tFee < minTextRate)) {
        minTextRate = tFee;
      }
    }

    final liveBadge = minLiveRate != null ? "From \$${minLiveRate.toStringAsFixed(2)}/min" : "By advisor";
    final textBadge = minTextRate != null ? "From \$${minTextRate.toStringAsFixed(2)}" : "By advisor";

    return Column(
      children: [
        _buildCustomerServiceCard(
          "Live Psychic Chat",
          "Real-time instant messaging with verified advisors",
          Icons.chat_bubble_rounded,
          AppColors.accentGold,
          liveBadge,
        ),
        _buildCustomerServiceCard(
          "Live Voice Call",
          "HD voice call consultation with clear audio",
          Icons.phone_in_talk_rounded,
          AppColors.onlineGreen,
          liveBadge,
        ),
        _buildCustomerServiceCard(
          "Live Video Call",
          "Face-to-face HD video psychic consultation",
          Icons.videocam_rounded,
          AppColors.accentPurple,
          liveBadge,
        ),
        _buildCustomerServiceCard(
          "Text Reading",
          "Written spiritual reading delivered to your inbox",
          Icons.mail_outline_rounded,
          AppColors.primary,
          textBadge,
        ),
      ],
    );
  }

  Widget _buildCustomerServiceCard(
    String title,
    String description,
    IconData icon,
    Color color,
    String priceBadge,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEADBFF)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B0844).withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withOpacity(0.12), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.primary)),
                const SizedBox(height: 2),
                Text(description, style: const TextStyle(color: AppColors.textSecondaryLight, fontSize: 11.5)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF5FF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.accentGold.withOpacity(0.5)),
            ),
            child: Text(
              priceBadge,
              style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
