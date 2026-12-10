import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../providers/auth_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/user_provider.dart';
import 'menu/app_drawer_menu.dart';
import 'home/home_screen.dart';
import 'advisors/advisor_dashboard_screen.dart';
import 'user/login_screen.dart';
import 'user/profile_screen.dart';
import 'user/notifications_screen.dart';
import 'menu_pages/advisor_messages_screen.dart';
import 'menu_pages/reading_history_screen.dart';
import 'menu_pages/wallet_screen.dart';
import 'advisors/premium_services_browse_screen.dart';
import 'advisors/advisor_premium_requests_screen.dart';
import 'advisors/advisor_text_readings_screen.dart';
import 'shared/app_logo.dart';
import 'shared/notification_bell_button.dart';
import 'rewards/daily_rewards_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({Key? key}) : super(key: key);

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  bool _requestedInitialProfile = false;

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final nav = Provider.of<NavigationProvider>(context);
    final userProv = Provider.of<UserProvider>(context);
    final isLoggedIn = auth.isLoggedIn;

    if (isLoggedIn && userProv.user == null && !userProv.isLoading && !_requestedInitialProfile) {
      _requestedInitialProfile = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Provider.of<UserProvider>(context, listen: false).fetchUserProfile();
        }
      });
    } else if (!isLoggedIn && _requestedInitialProfile) {
      _requestedInitialProfile = false;
    }

    final isAdvisor = isLoggedIn && userProv.isAdvisor;

    final List<Widget> screens = !isLoggedIn
        ? const [
            HomeScreen(),
            PremiumServicesBrowseScreen(),
            ProfileScreen(),
          ]
        : (isAdvisor
            ? const [
                AdvisorDashboardScreen(),
                AdvisorPremiumRequestsScreen(),
                AdvisorTextReadingsScreen(),
                ReadingHistoryScreen(),
                ProfileScreen(),
              ]
            : const [
                HomeScreen(),
                PremiumServicesBrowseScreen(),
                AdvisorMessagesScreen(),
                ReadingHistoryScreen(),
                ProfileScreen(),
              ]);

    final List<BottomNavigationBarItem> navItems = !isLoggedIn
        ? const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: "Home",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.diamond_outlined),
              activeIcon: Icon(Icons.diamond_rounded),
              label: "Services",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person_rounded),
              label: "Sign In",
            ),
          ]
        : [
            BottomNavigationBarItem(
              icon: Icon(isAdvisor ? Icons.dashboard_outlined : Icons.auto_awesome_outlined),
              activeIcon: Icon(isAdvisor ? Icons.dashboard_rounded : Icons.auto_awesome_rounded),
              label: isAdvisor ? "Dashboard" : "Insight",
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.diamond_outlined),
              activeIcon: const Icon(Icons.diamond_rounded),
              label: isAdvisor ? "Requests" : "Service",
            ),
            BottomNavigationBarItem(
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(isAdvisor ? Icons.mail_outline_rounded : Icons.chat_bubble_outline_rounded),
                  if (userProv.unreadNotificationsCount > 0)
                    Positioned(
                      top: -2,
                      right: -3,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.errorRed,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              activeIcon: Icon(isAdvisor ? Icons.mail_rounded : Icons.chat_bubble_rounded),
              label: isAdvisor ? "Texts" : "Inbox",
            ),
            BottomNavigationBarItem(
              icon: Icon(isAdvisor ? Icons.history_outlined : Icons.style_outlined),
              activeIcon: Icon(isAdvisor ? Icons.history_rounded : Icons.style_rounded),
              label: isAdvisor ? "History" : "Prediction",
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.person_outline_rounded),
              activeIcon: const Icon(Icons.person_rounded),
              label: isAdvisor ? "Profile" : "Mine",
            ),
          ];

    final safeIndex = nav.currentIndex.clamp(0, screens.length - 1);

    return Scaffold(
      drawer: const AppDrawerMenu(),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: const AppLogo(iconSize: 22, fontSize: 18),
        actions: [
          if (!isLoggedIn) ...[
            const NotificationBellButton(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentGold,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                icon: const Icon(Icons.login_rounded, size: 15),
                label: const Text("Sign In", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
                },
              ),
            ),
          ] else ...[
            if (!isAdvisor) ...[
              // Karma Points Chip (customers only, matching web header)
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DailyRewardsScreen(initialTab: 6)),
                  );
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white30, width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.auto_awesome_rounded, color: AppColors.accentGold, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        "${userProv.karmaPoints} Pts",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),

              // Wallet Balance Badge (customers only)
              InkWell(
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()));
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.accentGold.withOpacity(0.6), width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.monetization_on_rounded, color: AppColors.accentGold, size: 17),
                      const SizedBox(width: 4),
                      Text(
                        userProv.userBalance > 0 ? "\$${userProv.userBalance.toStringAsFixed(2)}" : "0",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],

            // Notification Bell
            const NotificationBellButton(),
            const SizedBox(width: 4),
          ],
        ],
      ),
      body: IndexedStack(
        index: safeIndex,
        children: screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: safeIndex,
        onTap: (idx) => nav.setTab(idx),
        items: navItems,
        backgroundColor: Colors.white,
        selectedItemColor: AppColors.accentGoldDark,
        unselectedItemColor: const Color(0xFF9CA3AF),
        selectedFontSize: 11,
        unselectedFontSize: 11,
        type: BottomNavigationBarType.fixed,
        elevation: 10,
      ),
    );
  }
}
