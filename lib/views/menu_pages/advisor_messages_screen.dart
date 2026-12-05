import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_styles.dart';
import '../../providers/auth_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/session_provider.dart';
import '../../providers/user_provider.dart';
import '../advisors/live_session_screen.dart';
import '../shared/app_footer_widget.dart';
import '../shared/notification_bell_button.dart';
import '../user/login_screen.dart';

class AdvisorMessagesScreen extends StatefulWidget {
  const AdvisorMessagesScreen({Key? key}) : super(key: key);

  @override
  State<AdvisorMessagesScreen> createState() => _AdvisorMessagesScreenState();
}

class _AdvisorMessagesScreenState extends State<AdvisorMessagesScreen> {
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      if (!auth.isLoggedIn) return;
      final homeProv = Provider.of<HomeProvider>(context, listen: false);
      if (homeProv.advisors.isEmpty) {
        homeProv.fetchAdvisors();
      }
      Provider.of<UserProvider>(context, listen: false).fetchReadingHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    if (!auth.isLoggedIn) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          title: const Text("Advisor Chat Messages", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)),
          actions: const [
            NotificationBellButton(onlyWhenPushed: true),
          ],
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline_rounded, color: AppColors.primary, size: 52),
                const SizedBox(height: 12),
                const Text(
                  "Sign In to View Messages",
                  style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 18),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Log in to see your advisor chat inbox and past session conversations.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF369A23),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
                  },
                  child: const Text("Sign In / Sign Up", style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final homeProv = Provider.of<HomeProvider>(context);
    final userProv = Provider.of<UserProvider>(context);
    final sessionProv = Provider.of<SessionProvider>(context, listen: false);

    // Build threads dynamically from reading history + available advisors
    final List<Map<String, dynamic>> dynamicThreads = [];
    final seenAdvisorNames = <String>{};

    for (var r in userProv.readingHistory) {
      if (!seenAdvisorNames.contains(r.advisorName)) {
        seenAdvisorNames.add(r.advisorName);
        dynamicThreads.add({
          'id': r.id,
          'name': r.advisorName,
          'specialty': r.type,
          'lastMessage': r.summary.isNotEmpty ? r.summary : 'Completed session with ${r.advisorName}',
          'time': r.date,
          'unread': 0,
          'isOnline': true,
          'photo': null,
          'avatarColor': AppColors.accentGold,
        });
      }
    }

    for (var adv in homeProv.advisors) {
      if (!seenAdvisorNames.contains(adv.name)) {
        seenAdvisorNames.add(adv.name);
        dynamicThreads.add({
          'id': adv.id,
          'name': adv.name,
          'specialty': adv.displayTitle,
          'lastMessage': (adv.bio != null && adv.bio!.isNotEmpty) ? adv.bio! : 'Available for live chat and guidance session.',
          'time': adv.status.toLowerCase() == 'online' ? 'Online Now' : 'Offline',
          'unread': 0,
          'isOnline': adv.status.toLowerCase() == 'online',
          'photo': adv.profilePhoto,
          'avatarColor': AppColors.primary,
        });
      }
    }

    final filteredThreads = dynamicThreads.where((t) {
      if (_searchQuery.isEmpty) return true;
      return t['name'].toString().toLowerCase().contains(_searchQuery.toLowerCase()) ||
          t['specialty'].toString().toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text("Advisor Chat Messages", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)),
        actions: const [
          NotificationBellButton(onlyWhenPushed: true),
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
                  // Search Box
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: TextField(
                      style: const TextStyle(color: Color(0xFF0F172A)),
                      decoration: const InputDecoration(
                        icon: Icon(Icons.search_rounded, color: Color(0xFF64748B)),
                        hintText: "Search conversations or advisor name...",
                        hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                        border: InputBorder.none,
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
                    ),
                  ),

                  const SizedBox(height: 18),

                  filteredThreads.isEmpty
                      ? Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            children: const [
                              Icon(Icons.forum_rounded, color: Color(0xFF94A3B8), size: 44),
                              SizedBox(height: 12),
                              Text("No Messages Found", style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 15)),
                              SizedBox(height: 4),
                              Text("Start a live chat with an advisor to send messages.", style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filteredThreads.length,
                          itemBuilder: (ctx, i) {
                            final thread = filteredThreads[i];
                            final unread = thread['unread'] as int;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: unread > 0 ? AppColors.primary : const Color(0xFFE2E8F0)),
                                boxShadow: [
                                  BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
                                ],
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                leading: Stack(
                                  children: [
                                    CircleAvatar(
                                      radius: 24,
                                      backgroundColor: thread['avatarColor'] as Color,
                                      backgroundImage: (thread['photo'] != null && (thread['photo'] as String).isNotEmpty)
                                          ? NetworkImage((thread['photo'] as String).startsWith('http')
                                              ? (thread['photo'] as String)
                                              : '${ApiEndpoints.imageBaseUrl}${thread['photo']}')
                                          : null,
                                      child: (thread['photo'] == null || (thread['photo'] as String).isEmpty)
                                          ? Text(
                                              (thread['name'] as String)[0],
                                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                                            )
                                          : null,
                                    ),
                                    if (thread['isOnline'] == true)
                                      Positioned(
                                        bottom: 0,
                                        right: 0,
                                        child: Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            color: AppColors.onlineGreen,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: Colors.white, width: 2),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                title: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(thread['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A))),
                                    Text(thread['time'] as String, style: const TextStyle(color: Color(0xFF64748B), fontSize: 11)),
                                  ],
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 2),
                                    Text(thread['specialty'] as String, style: const TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w600)),
                                    const SizedBox(height: 4),
                                    Text(
                                      thread['lastMessage'] as String,
                                      style: TextStyle(
                                        color: unread > 0 ? const Color(0xFF0F172A) : const Color(0xFF475569),
                                        fontWeight: unread > 0 ? FontWeight.bold : FontWeight.normal,
                                        fontSize: 12,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                                trailing: unread > 0
                                    ? CircleAvatar(
                                        radius: 10,
                                        backgroundColor: AppColors.accentGold,
                                        child: Text("$unread", style: const TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold)),
                                      )
                                    : const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondaryDark, size: 20),
                                onTap: () {
                                  sessionProv.startDemoSession(
                                    advisorId: thread['id'] as String,
                                    advisorName: thread['name'] as String,
                                  );
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => const LiveSessionScreen(isAdvisorView: false)),
                                  );
                                },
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
}

