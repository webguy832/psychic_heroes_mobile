import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_styles.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/user_provider.dart';
import '../../rewards/daily_rewards_screen.dart';

class HomeGamificationWidget extends StatelessWidget {
  const HomeGamificationWidget({Key? key}) : super(key: key);

  void _openTab(BuildContext context, int tabIndex) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DailyRewardsScreen(initialTab: tabIndex)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final userProv = Provider.of<UserProvider>(context);
    final isLoggedIn = auth.isLoggedIn;
    final pts = isLoggedIn ? userProv.karmaPoints : 0;
    final streak = isLoggedIn ? userProv.currentStreak : 0;
    final freeMins = isLoggedIn ? userProv.freeMinutes : 0;

    return Container(
      padding: AppStyles.paddingCard,
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        borderRadius: BorderRadius.circular(AppStyles.borderRadiusLarge),
        border: Border.all(color: AppColors.borderDark),
        boxShadow: [AppStyles.cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.accentGold,
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: Colors.black, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Cosmic Rewards & Games",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isLoggedIn
                          ? "$pts Karma Pts • $streak Day Streak • ${freeMins}m Free"
                          : "Play daily games, spin the wheel & redeem free reading minutes!",
                      style: const TextStyle(color: AppColors.textPrimaryDark, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentGold,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  icon: const Icon(Icons.rotate_right_rounded, size: 17),
                  label: const Text("Spin Wheel", style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  onPressed: () => _openTab(context, 1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  icon: const Icon(Icons.store_rounded, size: 17, color: AppColors.accentGold),
                  label: const Text("Redeem Store", style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  onPressed: () => _openTab(context, 6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildQuickChip(context, Icons.calendar_today_rounded, "Daily Streak", 0),
                const SizedBox(width: 8),
                _buildQuickChip(context, Icons.style_rounded, "Tarot Draw", 2),
                const SizedBox(width: 8),
                _buildQuickChip(context, Icons.remove_red_eye_rounded, "Crystal Ball", 3),
                const SizedBox(width: 8),
                _buildQuickChip(context, Icons.psychology_rounded, "Zodiac Match", 4),
                const SizedBox(width: 8),
                _buildQuickChip(context, Icons.confirmation_number_rounded, "My Passes", 7),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickChip(BuildContext context, IconData icon, String label, int tabIndex) {
    return InkWell(
      onTap: () => _openTab(context, tabIndex),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: AppColors.accentGold),
            const SizedBox(width: 5),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
