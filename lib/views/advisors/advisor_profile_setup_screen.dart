import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_styles.dart';
import '../../providers/user_provider.dart';
import '../../services/advisor_service.dart';
import '../shared/app_footer_widget.dart';
import '../shared/custom_button.dart';
import '../shared/custom_text_field.dart';
import '../shared/notification_bell_button.dart';

class AdvisorProfileSetupScreen extends StatefulWidget {
  const AdvisorProfileSetupScreen({Key? key}) : super(key: key);

  @override
  State<AdvisorProfileSetupScreen> createState() => _AdvisorProfileSetupScreenState();
}

class _AdvisorProfileSetupScreenState extends State<AdvisorProfileSetupScreen> {
  final AdvisorService _advisorService = AdvisorService();
  final _formKey = GlobalKey<FormState>();

  Map<String, dynamic>? _rawProfile;
  String _profileId = '';

  final TextEditingController _displayNameCtrl = TextEditingController();
  final TextEditingController _briefDescCtrl = TextEditingController();
  final TextEditingController _aboutServicesCtrl = TextEditingController();
  final TextEditingController _experienceCtrl = TextEditingController();
  final TextEditingController _degreesCtrl = TextEditingController();
  final TextEditingController _languageCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();

  final TextEditingController _liveRateCtrl = TextEditingController();
  final TextEditingController _textReadingRateCtrl = TextEditingController();
  final TextEditingController _expressTextRateCtrl = TextEditingController();

  bool _chatEnabled = false;
  bool _voiceEnabled = false;
  bool _videoEnabled = false;
  bool _textReadingEnabled = false;

  bool _isLoading = true;
  bool _isSavingProfile = false;
  bool _isSavingRates = false;
  String? _loadError;
  String _selectedDialCode = '+1';
  static const List<String> _dialCodes = [
    '+1',
    '+91',
    '+44',
    '+61',
    '+971',
    '+65',
    '+49',
    '+33',
    '+27',
    '+64',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void dispose() {
    _displayNameCtrl.dispose();
    _briefDescCtrl.dispose();
    _aboutServicesCtrl.dispose();
    _experienceCtrl.dispose();
    _degreesCtrl.dispose();
    _languageCtrl.dispose();
    _phoneCtrl.dispose();
    _liveRateCtrl.dispose();
    _textReadingRateCtrl.dispose();
    _expressTextRateCtrl.dispose();
    super.dispose();
  }

  double _parseDouble(dynamic val) {
    if (val is num) return val.toDouble();
    if (val != null) return double.tryParse(val.toString()) ?? 0.0;
    return 0.0;
  }

  String _stripHtml(String raw) {
    if (raw.isEmpty) return '';
    return raw
        .replaceAll(RegExp(r'</p>|</div>|<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final details = await _advisorService.getAdvisorProfileDetails();
      if (!mounted) return;

      if (details == null) {
        setState(() {
          _isLoading = false;
          _loadError = "Unable to load advisor profile details from server.";
        });
        return;
      }

      _rawProfile = Map<String, dynamic>.from(details);
      _profileId = (details['id'] ?? details['Id'] ?? '').toString();

      _displayNameCtrl.text = _stripHtml((details['displayName'] ?? details['DisplayName'] ?? '').toString());
      _briefDescCtrl.text = _stripHtml((details['briefDescription'] ?? details['BriefDescription'] ?? '').toString());
      _aboutServicesCtrl.text = _stripHtml((details['aboutMyServices'] ?? details['AboutMyServices'] ?? '').toString());
      _experienceCtrl.text = _stripHtml((details['experienceAndQualifications'] ?? details['ExperienceAndQualifications'] ?? '').toString());
      _degreesCtrl.text = _stripHtml((details['degrees'] ?? details['Degrees'] ?? '').toString());
      _languageCtrl.text = _stripHtml((details['language'] ?? details['Language'] ?? '').toString());
      final userProv = Provider.of<UserProvider>(context, listen: false);
      final phoneCandidates = [
        details['phone1'],
        details['Phone1'],
        details['phone2'],
        details['Phone2'],
        details['phoneNumber'],
        details['PhoneNumber'],
        userProv.user?.phoneNumber,
        userProv.user?.addressPhone,
      ];
      final rawPhone = phoneCandidates
          .map((e) => (e ?? '').toString().trim())
          .firstWhere((s) => s.isNotEmpty && s != 'Not set', orElse: () => '');
      _bindPhoneWithDialCode(rawPhone);

      final fee = _parseDouble(details['fee'] ?? details['Fee']);
      final offeredFee = _parseDouble(details['offeredFee'] ?? details['OfferedFee']);
      final effectiveLiveFee = fee > 0 ? fee : offeredFee;
      final textFee = _parseDouble(details['textReadingFee'] ?? details['TextReadingFee']);
      final speedupFee = _parseDouble(
        details['speedupTextReadingFee'] ?? details['SpeedupTextReadingFee'] ?? details['hourFee'] ?? details['HourFee'],
      );

      final commRaw = (details['commStyles'] ?? details['CommStyles'] ?? '').toString();
      final commParts = commRaw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();

      _liveRateCtrl.text = effectiveLiveFee > 0 ? effectiveLiveFee.toStringAsFixed(2) : '';
      _textReadingRateCtrl.text = textFee > 0 ? textFee.toStringAsFixed(2) : '';
      _expressTextRateCtrl.text = speedupFee > 0 ? speedupFee.toStringAsFixed(2) : '';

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
          _loadError = "Error loading advisor profile setup.";
        });
      }
    }
  }

  void _bindPhoneWithDialCode(String rawPhone) {
    final cleaned = rawPhone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.isEmpty) {
      _phoneCtrl.text = '';
      return;
    }
    final sorted = List<String>.from(_dialCodes)..sort((a, b) => b.length.compareTo(a.length));
    for (final code in sorted) {
      final bare = code.substring(1);
      if (cleaned.startsWith(code) && cleaned.length > code.length + 5) {
        _selectedDialCode = code;
        _phoneCtrl.text = cleaned.substring(code.length);
        return;
      }
      if (cleaned.startsWith(bare) && cleaned.length >= bare.length + 10) {
        _selectedDialCode = code;
        _phoneCtrl.text = cleaned.substring(bare.length);
        return;
      }
    }
    _phoneCtrl.text = cleaned;
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_profileId.isEmpty || _rawProfile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Advisor profile ID not found."), backgroundColor: AppColors.errorRed),
      );
      return;
    }

    setState(() => _isSavingProfile = true);

    final payload = Map<String, dynamic>.from(_rawProfile!);
    payload['id'] = _profileId;
    payload['displayName'] = _stripHtml(_displayNameCtrl.text);
    payload['briefDescription'] = _stripHtml(_briefDescCtrl.text);
    payload['aboutMyServices'] = _stripHtml(_aboutServicesCtrl.text);
    payload['experienceAndQualifications'] = _stripHtml(_experienceCtrl.text);
    payload['degrees'] = _stripHtml(_degreesCtrl.text);
    payload['language'] = _stripHtml(_languageCtrl.text);
    final localPhone = _phoneCtrl.text.trim();
    payload['phone1'] = localPhone.isEmpty
        ? ''
        : (localPhone.startsWith('+') ? localPhone : '$_selectedDialCode$localPhone');

    final userEmail = Provider.of<UserProvider>(context, listen: false).user?.email ?? '';
    if ((payload['email'] ?? '').toString().trim().isEmpty) {
      payload['email'] = userEmail;
    }
    if ((payload['photo'] ?? '').toString().trim().isEmpty) {
      payload['photo'] = (payload['profileImageURL'] ?? '').toString();
    }

    const nonNullStringKeys = [
      'email',
      'photo',
      'phone1',
      'phone2',
      'phone3',
      'videoUrl',
      'experience',
      'subCategory',
      'advisorTitle',
      'testimonials',
      'readingStyles',
      'categoryName',
      'degrees',
      'specialities',
      'category',
      'commStyles',
      'language',
      'briefDescription',
      'aboutMyServices',
      'experienceAndQualifications',
      'displayName',
      'profileImageURL',
    ];
    for (final k in nonNullStringKeys) {
      payload[k] = (payload[k] ?? '').toString();
    }
    if (payload['specialization'] is! List) {
      payload['specialization'] = [];
    }
    if (payload['selectCategories'] is! Map) {
      payload['selectCategories'] = {
        'psychicCategories': [],
        'psychicServices': [],
        'psychicTitles': [],
        'psychicLanguages': [],
        'selectedCategories': [],
        'selectedServices': [],
        'selectedTitles': [],
        'selectedLanguages': [],
      };
    }

    final success = await _advisorService.updateAdvisorProfile(_profileId, payload);
    if (success && mounted) {
      await Provider.of<UserProvider>(context, listen: false).fetchUserProfile();
    }

    if (!mounted) return;
    setState(() => _isSavingProfile = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(success ? "Advisor profile saved successfully!" : "Failed to save advisor profile."),
        backgroundColor: success ? AppColors.successGreen : AppColors.errorRed,
      ),
    );
  }

  Future<void> _saveRates() async {
    final liveFee = double.tryParse(_liveRateCtrl.text.trim()) ?? 0.0;
    final textFee = double.tryParse(_textReadingRateCtrl.text.trim()) ?? 0.0;
    final expressFee = double.tryParse(_expressTextRateCtrl.text.trim()) ?? 0.0;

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

    setState(() => _isSavingRates = true);
    final success = await _advisorService.updateAdvisorPricing({
      'advisorLoginId': userProv.user?.id ?? '',
      'fee': liveFee,
      'textReadingFee': textFee,
      'speedupTextReadingFee': expressFee,
      'commStyles': selectedStyles.join(','),
      'phone1': _phoneCtrl.text.trim(),
      'acceptTextReading': _textReadingEnabled,
    });

    if (success && mounted) {
      await userProv.fetchWalletSummary();
    }

    if (!mounted) return;
    setState(() => _isSavingRates = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(success ? "Advisor rates saved successfully!" : "Failed to save advisor rates."),
        backgroundColor: success ? AppColors.successGreen : AppColors.errorRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text(
          "Advisor Profile & Rate Setup",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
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
                child: _isLoading
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 60),
                        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                      )
                    : _loadError != null
                        ? Container(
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
                                Text(_loadError!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF334155))),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: _loadData,
                                  icon: const Icon(Icons.refresh_rounded, size: 16),
                                  label: const Text("Retry"),
                                ),
                              ],
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildProfileFormCard(),
                              const SizedBox(height: 20),
                              _buildRatesFormCard(),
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

  Widget _buildProfileFormCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEADBFF)),
        boxShadow: [
          BoxShadow(color: const Color(0xFF2B0844).withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Advisor Public Profile",
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.primary),
            ),
            const SizedBox(height: 4),
            const Text(
              "Update how clients see your profile, introduction, and qualifications.",
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 16),
            _fieldLabel("Display Name"),
            CustomTextField(
              controller: _displayNameCtrl,
              hintText: "Your advisor display name",
              validator: (v) => (v == null || v.trim().isEmpty) ? "Display name is required." : null,
            ),
            const SizedBox(height: 12),
            _fieldLabel("Short Introduction"),
            CustomTextField(
              controller: _briefDescCtrl,
              hintText: "Brief introduction shown on your card",
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            _fieldLabel("About My Services"),
            CustomTextField(
              controller: _aboutServicesCtrl,
              hintText: "Describe your reading style & specialties",
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            _fieldLabel("Experience & Qualifications"),
            CustomTextField(
              controller: _experienceCtrl,
              hintText: "Years of experience & spiritual background",
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            _fieldLabel("Degrees / Certifications"),
            CustomTextField(
              controller: _degreesCtrl,
              hintText: "Certifications or training",
            ),
            const SizedBox(height: 12),
            _fieldLabel("Languages"),
            CustomTextField(
              controller: _languageCtrl,
              hintText: "e.g. English, Spanish",
            ),
            const SizedBox(height: 12),
            _fieldLabel("Voice Call Phone Number"),
            Row(
              children: [
                Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedDialCode,
                      items: _dialCodes
                          .map((code) => DropdownMenuItem<String>(
                                value: code,
                                child: Text(
                                  code,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF0F172A)),
                                ),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedDialCode = val);
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CustomTextField(
                    controller: _phoneCtrl,
                    hintText: "Phone number",
                    keyboardType: TextInputType.phone,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            CustomButton(
              text: _isSavingProfile ? "Saving Profile..." : "Save Advisor Profile",
              icon: Icons.person_outline_rounded,
              isLoading: _isSavingProfile,
              onPressed: _saveProfile,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRatesFormCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEADBFF)),
        boxShadow: [
          BoxShadow(color: const Color(0xFF2B0844).withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Pricing & Communication Rates",
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.primary),
          ),
          const SizedBox(height: 4),
          const Text(
            "Configure your per-minute live rate, text reading prices, and active channels.",
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  "Live Session Rate (\$/min)",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF0F172A)),
                ),
              ),
              SizedBox(
                width: 110,
                height: 40,
                child: CustomTextField(
                  controller: _liveRateCtrl,
                  hintText: "0.00",
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text("Live Psychic Chat", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF0F172A))),
            value: _chatEnabled,
            activeColor: AppColors.accentGold,
            onChanged: (v) => setState(() => _chatEnabled = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text("Live Voice Call", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF0F172A))),
            value: _voiceEnabled,
            activeColor: AppColors.accentGold,
            onChanged: (v) => setState(() => _voiceEnabled = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text("Live Video Call", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF0F172A))),
            value: _videoEnabled,
            activeColor: AppColors.accentGold,
            onChanged: (v) => setState(() => _videoEnabled = v),
          ),
          const Divider(color: Color(0xFFF3E8FF)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text("Accept Text Readings", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF0F172A))),
            value: _textReadingEnabled,
            activeColor: AppColors.accentGold,
            onChanged: (v) => setState(() => _textReadingEnabled = v),
          ),
          if (_textReadingEnabled) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Standard Text Reading (\$)", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0F172A))),
                SizedBox(
                  width: 110,
                  height: 40,
                  child: CustomTextField(
                    controller: _textReadingRateCtrl,
                    hintText: "0.00",
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Express Text Reading (\$)", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0F172A))),
                SizedBox(
                  width: 110,
                  height: 40,
                  child: CustomTextField(
                    controller: _expressTextRateCtrl,
                    hintText: "0.00",
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          CustomButton(
            text: _isSavingRates ? "Saving Rates..." : "Save Pricing & Rates",
            icon: Icons.save_rounded,
            isLoading: _isSavingRates,
            onPressed: _saveRates,
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
      ),
    );
  }
}
