import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_styles.dart';
import '../../providers/user_provider.dart';
import '../../services/rewards_service.dart';
import '../shared/custom_button.dart';
import '../shared/app_footer_widget.dart';
import '../shared/notification_bell_button.dart';

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({Key? key}) : super(key: key);

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  final RewardsService _rewardsService = RewardsService();

  bool _isLoadingCatalog = true;
  String? _redeemingId;
  List<Map<String, dynamic>> _catalogItems = [];
  List<Map<String, dynamic>> _referralOffers = [];
  Map<String, dynamic>? _referralProgram;
  Map<String, dynamic>? _rewardsSummary;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userProv = Provider.of<UserProvider>(context, listen: false);
      userProv.fetchUserProfile();
      userProv.fetchTransactions();
      _loadDynamicReferralData();
    });
  }

  Future<void> _loadDynamicReferralData() async {
    if (mounted) setState(() => _isLoadingCatalog = true);
    try {
      final results = await Future.wait([
        _rewardsService.getRewardCatalog().catchError((_) => <Map<String, dynamic>>[]),
        _rewardsService.getReferralOffers().catchError((_) => <Map<String, dynamic>>[]),
        _rewardsService.getReferralProgram().catchError((_) => null),
        _rewardsService.getRewardsSummary().catchError((_) => null),
      ]);
      if (!mounted) return;
      setState(() {
        _catalogItems = (results[0] as List<Map<String, dynamic>>);
        _referralOffers = (results[1] as List<Map<String, dynamic>>);
        _referralProgram = results[2] as Map<String, dynamic>?;
        _rewardsSummary = results[3] as Map<String, dynamic>?;
        _isLoadingCatalog = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingCatalog = false);
    }
  }

  double? _resolveReferralRewardAmount() {
    if (_referralOffers.isEmpty) return null;
    final selectedId = _referralProgram?['selectedOffer'];
    Map<String, dynamic>? offer;
    if (selectedId != null) {
      for (final o in _referralOffers) {
        if (o['id'] == selectedId) {
          offer = o;
          break;
        }
      }
    }
    offer ??= _referralOffers.first;
    final raw = offer['rewardAmount'];
    final amount = raw is num ? raw.toDouble() : double.tryParse(raw?.toString() ?? '');
    if (amount != null && amount > 0) return amount;
    return null;
  }

  String _formatDollar(double amount) {
    if (amount == amount.roundToDouble()) {
      return '\$${amount.toInt()}';
    }
    return '\$${amount.toStringAsFixed(2)}';
  }

  IconData _iconForCatalog(String iconName) {
    switch (iconName.toLowerCase()) {
      case 'chat':
        return Icons.chat_bubble_rounded;
      case 'local_offer':
        return Icons.local_offer_rounded;
      case 'account_balance_wallet':
        return Icons.account_balance_wallet_rounded;
      case 'videocam':
        return Icons.videocam_rounded;
      case 'call':
        return Icons.call_rounded;
      default:
        return Icons.card_giftcard_rounded;
    }
  }

  Future<void> _claimReward(Map<String, dynamic> item, int currentKarmaPoints) async {
    final catalogId = (item['catalogId'] ?? '').toString();
    final title = (item['title'] ?? 'Reward').toString();
    final rawPts = item['pointsCost'] ?? item['points'] ?? 0;
    final pointsNeeded = rawPts is num ? rawPts.toInt() : (int.tryParse(rawPts.toString()) ?? 0);

    if (currentKarmaPoints < pointsNeeded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("You need $pointsNeeded Karma Points to claim this reward. You have $currentKarmaPoints pts."),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }
    if (catalogId.isEmpty || _redeemingId != null) return;

    setState(() => _redeemingId = catalogId);
    try {
      final res = await _rewardsService.redeemReward(catalogId);
      if (!mounted) return;
      final success = res['success'] == true;
      final msg = (res['message'] ?? (success ? "Redeemed '$title'!" : 'Unable to redeem reward.')).toString();
      setState(() => _redeemingId = null);

      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.errorRed),
        );
        return;
      }

      await _loadDynamicReferralData();
      if (!mounted) return;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: const [
              Icon(Icons.stars_rounded, color: Color(0xFFD97706), size: 28),
              SizedBox(width: 8),
              Text("Reward Redeemed!", style: TextStyle(color: Color(0xFF0F172A), fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(
            msg,
            style: const TextStyle(color: Color(0xFF475569), fontSize: 14),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Awesome!", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _redeemingId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Redeem failed: $e"), backgroundColor: AppColors.errorRed),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userProv = Provider.of<UserProvider>(context);
    final u = userProv.user;

    final apiReferralCode = (_rewardsSummary?['referralCode'] ?? '').toString().trim();
    final referralCode = apiReferralCode.isNotEmpty
        ? apiReferralCode
        : ((u?.screenName != null && u!.screenName!.isNotEmpty)
            ? u.screenName!
            : (u?.id != null && u!.id.isNotEmpty
                ? (u.id.length > 8 ? u.id.substring(0, 8).toUpperCase() : u.id.toUpperCase())
                : "HERO"));

    final apiReferralLink = (_referralProgram?['referralLink'] ?? '').toString().trim();
    final referralLink = apiReferralLink.isNotEmpty
        ? apiReferralLink
        : ((u?.affiliateLink != null && u!.affiliateLink!.isNotEmpty)
            ? u.affiliateLink!
            : "https://psychicheroes.online/register?ref=$referralCode");

    final rawPts = _rewardsSummary?['pointsBalance'];
    final karmaPoints = rawPts is num ? rawPts.toInt() : userProv.karmaPoints;

    final dynamicRewardAmount = _resolveReferralRewardAmount();
    final rewardLabel = dynamicRewardAmount != null ? _formatDollar(dynamicRewardAmount) : null;
    final heroTitle = rewardLabel != null
        ? "Invite Friends & Earn $rewardLabel Credit!"
        : "Invite Friends & Earn Referral Credit!";
    final heroSubtitle = rewardLabel != null
        ? "Share your personal invite link. When your friend completes their first reading, you earn $rewardLabel bonus credit!"
        : "Share your personal invite link. When your friend completes their first reading, you earn a bonus referral credit!";

    double referralEarned = 0.0;
    int referralCount = 0;
    for (var t in userProv.transactions) {
      if (t.transactionType.toLowerCase().contains("referral") || t.description.toLowerCase().contains("referral")) {
        referralEarned += t.credit;
        referralCount += 1;
      }
    }
    final inviteHistory = _referralProgram?['inviteHistory'];
    if (inviteHistory is List && inviteHistory.length > referralCount) {
      referralCount = inviteHistory.length;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text("Referrals & Karma Rewards", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)),
        actions: const [
          NotificationBellButton(),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Padding(
              padding: AppStyles.paddingPage,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Hero Referral Card
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(color: AppColors.primary.withOpacity(0.22), blurRadius: 16, offset: const Offset(0, 4)),
                      ],
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.card_giftcard_rounded, size: 58, color: AppColors.accentGold),
                        const SizedBox(height: 12),
                        Text(
                          heroTitle,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          heroSubtitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Referral Stats Grid
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatTile("Total Earned", "\$${referralEarned.toStringAsFixed(2)}", Icons.payments_rounded, const Color(0xFF16A34A)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatTile("Friends Joined", "$referralCount ${referralCount == 1 ? 'Friend' : 'Friends'}", Icons.people_alt_rounded, const Color(0xFF4F46E5)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatTile("Karma Points", "$karmaPoints Pts", Icons.stars_rounded, const Color(0xFFD97706)),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Referral Code Box
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Column(
                      children: [
                        const Text("Your Unique Referral Code", style: TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3E8FF),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.primary.withOpacity(0.25)),
                          ),
                          child: SelectableText(
                            referralCode,
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.primary, letterSpacing: 2),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: CustomButton(
                                text: "Copy Code",
                                icon: Icons.copy_rounded,
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: referralCode));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text("Referral code '$referralCode' copied to clipboard!"), backgroundColor: AppColors.successGreen),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: CustomButton(
                                text: "Share Link",
                                icon: Icons.share_rounded,
                                backgroundColor: AppColors.primary,
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: referralLink));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text("Referral link copied to clipboard: $referralLink"), backgroundColor: AppColors.primary),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  const Text("Redeem Karma Rewards Catalog", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                  const SizedBox(height: 12),

                  // Rewards Catalog Grid
                  if (_isLoadingCatalog)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_catalogItems.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        "No rewards currently available in catalog.",
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                      ),
                    )
                  else
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _catalogItems.length,
                      itemBuilder: (ctx, i) {
                        final item = _catalogItems[i];
                        final catalogId = (item['catalogId'] ?? '').toString();
                        final title = (item['title'] ?? 'Reward').toString();
                        final tag = (item['tag'] ?? '').toString();
                        final iconName = (item['icon'] ?? '').toString();
                        final rawPts = item['pointsCost'] ?? 0;
                        final ptsCost = rawPts is num ? rawPts.toInt() : (int.tryParse(rawPts.toString()) ?? 0);
                        final canClaim = karmaPoints >= ptsCost;
                        final isRedeeming = _redeemingId == catalogId;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: const BoxDecoration(color: Color(0xFFF3E8FF), shape: BoxShape.circle),
                                child: Icon(_iconForCatalog(iconName), color: AppColors.primary, size: 24),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)), overflow: TextOverflow.ellipsis),
                                        ),
                                        if (tag.isNotEmpty) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(color: const Color(0xFFEEF2FF), borderRadius: BorderRadius.circular(6)),
                                            child: Text(tag, style: const TextStyle(color: Color(0xFF4F46E5), fontSize: 8.5, fontWeight: FontWeight.bold)),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(Icons.stars_rounded, color: Color(0xFFD97706), size: 14),
                                        const SizedBox(width: 4),
                                        Text("$ptsCost Points Required", style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: canClaim ? const Color(0xFF369A23) : const Color(0xFFE2E8F0),
                                  foregroundColor: canClaim ? Colors.white : const Color(0xFF64748B),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: isRedeeming ? null : () => _claimReward(item, karmaPoints),
                                child: isRedeeming
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : Text(canClaim ? "Redeem" : "Locked", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            const AppFooterWidget(),
          ],
        ),
      ),
    );
  }

  Widget _buildStatTile(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Color(0xFF64748B), fontSize: 10), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

