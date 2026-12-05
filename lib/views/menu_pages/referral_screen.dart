import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_styles.dart';
import '../../providers/user_provider.dart';
import '../shared/custom_button.dart';
import '../shared/app_footer_widget.dart';
import '../shared/notification_bell_button.dart';

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({Key? key}) : super(key: key);

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  final List<Map<String, dynamic>> _rewardItems = [
    {'title': '5 Free Reading Minutes', 'points': 250, 'icon': Icons.timer_rounded, 'badge': 'Popular'},
    {'title': '\$10 Wallet Top-Up Credit', 'points': 500, 'icon': Icons.account_balance_wallet_rounded, 'badge': 'Best Value'},
    {'title': 'Tarot Card 3-Spread Deck', 'points': 150, 'icon': Icons.style_rounded, 'badge': 'Bonus'},
    {'title': 'VIP Gold Advisor Badge', 'points': 800, 'icon': Icons.workspace_premium_rounded, 'badge': 'Exclusive'},
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userProv = Provider.of<UserProvider>(context, listen: false);
      userProv.fetchUserProfile();
      userProv.fetchTransactions();
    });
  }

  void _claimReward(Map<String, dynamic> item, UserProvider userProv) {
    final pointsNeeded = item['points'] as int;
    if (userProv.karmaPoints < pointsNeeded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("You need $pointsNeeded Karma Points to claim this reward. You have ${userProv.karmaPoints} pts."),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }

    userProv.addKarmaPoints(-pointsNeeded);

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
          "Successfully redeemed '${item['title']}' for $pointsNeeded Karma Points! Your reward bonus has been added to your profile.",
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
  }

  @override
  Widget build(BuildContext context) {
    final userProv = Provider.of<UserProvider>(context);
    final u = userProv.user;

    final referralCode = (u?.screenName != null && u!.screenName!.isNotEmpty)
        ? u.screenName!
        : (u?.id != null && u!.id.isNotEmpty
            ? (u.id.length > 8 ? u.id.substring(0, 8).toUpperCase() : u.id.toUpperCase())
            : "HERO10");

    final referralLink = (u?.affiliateLink != null && u!.affiliateLink!.isNotEmpty)
        ? u.affiliateLink!
        : "https://psychicheroes.com/register?ref=$referralCode";

    double referralEarned = 0.0;
    int referralCount = 0;
    for (var t in userProv.transactions) {
      if (t.transactionType.toLowerCase().contains("referral") || t.description.toLowerCase().contains("referral")) {
        referralEarned += t.credit;
        referralCount += 1;
      }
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
                      children: const [
                        Icon(Icons.card_giftcard_rounded, size: 58, color: AppColors.accentGold),
                        SizedBox(height: 12),
                        Text(
                          "Invite Friends & Earn \$10 Credit!",
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 8),
                        Text(
                          "Share your personal invite link. When your friends complete their first reading, both of you earn 250 Karma Points + \$10 bonus credit!",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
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
                        child: _buildStatTile("Karma Points", "${userProv.karmaPoints} Pts", Icons.stars_rounded, const Color(0xFFD97706)),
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
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _rewardItems.length,
                    itemBuilder: (ctx, i) {
                      final item = _rewardItems[i];
                      final canClaim = userProv.karmaPoints >= (item['points'] as int);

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
                              child: Icon(item['icon'] as IconData, color: AppColors.primary, size: 24),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(item['title'] as String, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)), overflow: TextOverflow.ellipsis),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(color: const Color(0xFFEEF2FF), borderRadius: BorderRadius.circular(6)),
                                        child: Text(item['badge'] as String, style: const TextStyle(color: Color(0xFF4F46E5), fontSize: 8.5, fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.stars_rounded, color: Color(0xFFD97706), size: 14),
                                      const SizedBox(width: 4),
                                      Text("${item['points']} Points Required", style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5)),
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
                              onPressed: () => _claimReward(item, userProv),
                              child: Text(canClaim ? "Redeem" : "Locked", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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

