import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/api_endpoints.dart';
import '../../providers/session_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/user_provider.dart';
import '../../services/advisor_service.dart';
import 'live_session_screen.dart';
import 'video_call_screen.dart';
import 'voice_call_screen.dart';
import 'advisor_text_readings_screen.dart';
import 'advisor_premium_requests_screen.dart';
import 'advisor_profile_setup_screen.dart';
import '../../core/services/audio_service.dart';

class AdvisorDashboardScreen extends StatefulWidget {
  const AdvisorDashboardScreen({Key? key}) : super(key: key);

  @override
  State<AdvisorDashboardScreen> createState() => _AdvisorDashboardScreenState();
}

class _AdvisorDashboardScreenState extends State<AdvisorDashboardScreen> {
  final AdvisorService _advisorService = AdvisorService();
  bool _isDialogShowing = false;
  String? _currentShowingDialogRequestId;

  bool _isLoadingStats = true;
  Map<String, dynamic>? _advisorProfile;
  double _earningsToday = 0.0;
  double _earningsThisWeek = 0.0;
  double _liveBalance = 0.0;
  int _totalSessions = 0;
  int _totalReviews = 0;
  double _rating = 0.0;
  int _missedOrCancelled = 0;
  int _pendingTextReadings = 0;
  List<Map<String, dynamic>> _recentBookings = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final userProv = Provider.of<UserProvider>(context, listen: false);
      final sessionProv = Provider.of<SessionProvider>(context, listen: false);
      final user = userProv.user;
      if (user != null && user.id.isNotEmpty) {
        userProv.pollNotificationsSilently();
        final profileId = await userProv.getOrFetchAdvisorProfileId();
        final effectiveId = (profileId != null && profileId.isNotEmpty) ? profileId : user.id;
        sessionProv.startAdvisorPolling(effectiveId, advisorName: user.displayName, userId: user.id);
        await _loadDashboardData(advisorProfileId: profileId);
      } else {
        if (mounted) setState(() => _isLoadingStats = false);
      }
    });
  }

  Future<void> _loadDashboardData({String? advisorProfileId, bool silent = false}) async {
    if (!silent && mounted) {
      setState(() => _isLoadingStats = true);
    }
    try {
      final userProv = Provider.of<UserProvider>(context, listen: false);
      final profileId = advisorProfileId ?? await userProv.getOrFetchAdvisorProfileId();

      final results = await Future.wait([
        _advisorService.getAdvisorDashboard(advisorProfileId: profileId),
        _advisorService.getAdvisorProfileDetails(),
        _advisorService.getAdvisorBookingsHistory(page: 1, pageSize: 5),
      ]);

      if (!mounted) return;

      final dashboard = results[0] as Map<String, dynamic>?;
      final profile = results[1] as Map<String, dynamic>?;
      final bookings = (results[2] as List<Map<String, dynamic>>?) ?? [];

      double earningsToday = _earningsToday;
      double earningsThisWeek = _earningsThisWeek;
      double liveBalance = _liveBalance;
      int totalSessions = _totalSessions;
      int totalReviews = _totalReviews;
      double rating = _rating;
      int missed = _missedOrCancelled;
      int pendingText = _pendingTextReadings;

      if (dashboard != null) {
        final quickStats = dashboard['quickStats'] as Map<String, dynamic>?;
        if (quickStats != null) {
          earningsToday = (quickStats['earningsToday'] as num?)?.toDouble() ?? 0.0;
          earningsThisWeek = (quickStats['earningsThisWeek'] as num?)?.toDouble() ?? 0.0;
          liveBalance = (quickStats['liveBalance'] as num?)?.toDouble() ?? 0.0;
          totalSessions = (quickStats['totalSessions'] as num?)?.toInt() ?? 0;
          totalReviews = (quickStats['totalReviews'] as num?)?.toInt() ?? 0;
          rating = (quickStats['rating'] as num?)?.toDouble() ?? 0.0;
        }
        final sessionsSummary = dashboard['sessionsSummary'] as Map<String, dynamic>?;
        if (sessionsSummary != null) {
          pendingText = (sessionsSummary['pendingTextReadings'] as num?)?.toInt() ?? 0;
          missed = (sessionsSummary['missedOrCancelled'] as num?)?.toInt() ?? 0;
        }
      }

      if (mounted) {
        if (liveBalance > 0 && userProv.walletSummary == null) {
          userProv.updateWalletBalance(liveBalance);
        }
        final sessionProv = Provider.of<SessionProvider>(context, listen: false);
        sessionProv.syncAdvisorStats(
          earningsToday: earningsToday,
          completedSessions: totalSessions,
        );
        setState(() {
          _advisorProfile = profile;
          _earningsToday = earningsToday;
          _earningsThisWeek = earningsThisWeek;
          _liveBalance = liveBalance;
          _totalSessions = totalSessions;
          _totalReviews = totalReviews;
          _rating = rating;
          _missedOrCancelled = missed;
          _pendingTextReadings = pendingText;
          _recentBookings = bookings;
          _isLoadingStats = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingStats = false);
      }
    }
  }

  @override
  void dispose() {
    try {
      Provider.of<SessionProvider>(context, listen: false).stopAdvisorPolling();
    } catch (_) {}
    super.dispose();
  }

  void _checkAndShowIncomingRequestDialog(BuildContext context, SessionProvider sessionProv) {
    // If this screen is NOT the topmost active route, NEVER show incoming request dialogs!
    // (Prevents dialogs popping up over LiveSessionScreen, VideoCallScreen, VoiceCallScreen, etc.)
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return;
    }

    // If advisor is currently in an active or on-hold session, NEVER show incoming request dialogs
    if (sessionProv.sessionState == SessionState.active ||
        sessionProv.sessionState == SessionState.hold ||
        sessionProv.activeRequest != null) {
      return;
    }

    if (sessionProv.incomingRequests.isEmpty || _isDialogShowing) {
      return;
    }

    final req = sessionProv.incomingRequests.first;
    if (_currentShowingDialogRequestId == req.id) {
      return;
    }

    _isDialogShowing = true;
    _currentShowingDialogRequestId = req.id;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final currentRoute = ModalRoute.of(context);
      if (!mounted ||
          (currentRoute != null && !currentRoute.isCurrent) ||
          sessionProv.sessionState == SessionState.active ||
          sessionProv.sessionState == SessionState.hold ||
          sessionProv.activeRequest != null) {
        _isDialogShowing = false;
        _currentShowingDialogRequestId = null;
        return;
      }

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) {
          return _IncomingRequestDialogModal(
            req: req,
            onAccept: () async {
              AudioService.stopRingtone();
              _isDialogShowing = false;
              _currentShowingDialogRequestId = null;
              if (Navigator.of(dialogCtx).canPop()) {
                Navigator.of(dialogCtx).pop();
              }
              Widget targetScreen = const LiveSessionScreen(isAdvisorView: true);
              if (req.type == SessionType.video) {
                targetScreen = const VideoCallScreen(isAdvisorView: true);
              } else if (req.type == SessionType.call) {
                targetScreen = const VoiceCallScreen(isAdvisorView: true);
              }

              final acceptFuture = sessionProv.acceptSessionRequest(req);

              if (mounted) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => targetScreen),
                ).then((_) {
                  _isDialogShowing = false;
                  _currentShowingDialogRequestId = null;
                });
              }
              await acceptFuture;
            },
            onDecline: (r) {
              AudioService.stopRingtone();
              _isDialogShowing = false;
              _currentShowingDialogRequestId = null;
              if (Navigator.of(dialogCtx).canPop()) {
                Navigator.of(dialogCtx).pop();
              }
              sessionProv.declineSessionRequest(r);
            },
          );
        },
      ).then((_) {
        AudioService.stopRingtone();
        if (mounted && sessionProv.sessionState != SessionState.active && sessionProv.sessionState != SessionState.hold) {
          _isDialogShowing = false;
          _currentShowingDialogRequestId = null;
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final sessionProv = Provider.of<SessionProvider>(context);
    final user = Provider.of<UserProvider>(context).user;

    _checkAndShowIncomingRequestDialog(context, sessionProv);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          "Advisor Dashboard",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
        ),
        actions: [
          // Online / Offline Status Toggle
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: sessionProv.isAdvisorOnline
                        ? AppColors.onlineGreen.withOpacity(0.2)
                        : Colors.white12,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    sessionProv.isAdvisorOnline ? "ONLINE" : "OFFLINE",
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: sessionProv.isAdvisorOnline ? const Color(0xFF4ADE80) : Colors.white70,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Switch(
                  value: sessionProv.isAdvisorOnline,
                  activeColor: const Color(0xFF4ADE80),
                  onChanged: (_) => sessionProv.toggleAdvisorOnline(),
                ),
              ],
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: Colors.white,
        onRefresh: () => _loadDashboardData(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Advisor Profile Header Card
              _buildProfileHeaderCard(sessionProv, user),

              const SizedBox(height: 16),

              // Incoming Call / Chat Request Section (Notification Banner)
              _buildIncomingRequestsSection(context, sessionProv),

              const SizedBox(height: 20),

              // Overview Metrics Grid (only shown when loading or when non-empty metrics exist)
              _buildMetricsSection(sessionProv),

              const SizedBox(height: 22),

              // Quick Actions Section
              const Text(
                "Advisor Quick Tools",
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 10),
              _buildQuickToolsGrid(context, sessionProv),

              if (_isLoadingStats || _recentBookings.isNotEmpty) ...[
                const SizedBox(height: 22),
                const Text(
                  "Recent Client Sessions",
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 10),
                _buildRecentSessionsList(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _stripHtml(String raw) {
    if (raw.isEmpty) return '';
    return raw
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Widget _buildProfileHeaderCard(SessionProvider sessionProv, dynamic user) {
    final profileName = _advisorProfile?['displayName']?.toString();
    final name = (profileName != null && profileName.isNotEmpty)
        ? profileName
        : ((user != null && user.displayName != null && user.displayName.isNotEmpty)
            ? user.displayName
            : (user?.screenName != null && user.screenName.isNotEmpty ? user.screenName : (user?.email ?? "Advisor")));
    final initial = (name != null && name.isNotEmpty) ? name[0].toUpperCase() : 'A';
    final rawPhoto = (_advisorProfile?['profileImage']?.toString().isNotEmpty == true)
        ? _advisorProfile!['profileImage'].toString()
        : user?.profilePhoto?.toString();
    final photoUrl = (rawPhoto != null && rawPhoto.isNotEmpty) ? ApiEndpoints.resolveImageUrl(rawPhoto) : '';
    final rawBio = (_advisorProfile?['briefDescription']?.toString().isNotEmpty == true)
        ? _advisorProfile!['briefDescription'].toString()
        : (_advisorProfile?['aboutMyServices']?.toString().isNotEmpty == true)
            ? _advisorProfile!['aboutMyServices'].toString()
            : (user?.userDescription != null && user.userDescription.isNotEmpty)
                ? user.userDescription.toString()
                : "";
    final profileBio = _stripHtml(rawBio);
    final isVerified = _advisorProfile?['emailVerified'] == true ||
        _advisorProfile?['profileStatus']?.toString().toLowerCase() == 'approved';
    final ratingLabel = _rating > 0 ? "${_rating.toStringAsFixed(1)} ★" : "No ratings yet";
    final reviewsSuffix = _totalReviews > 0 ? " ($_totalReviews)" : "";

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: AppColors.primary.withOpacity(0.18), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: Colors.white.withOpacity(0.14),
            backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
            child: photoUrl.isEmpty
                ? Text(
                    initial,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.accentGold),
                  )
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name ?? "Advisor",
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isVerified) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.verified_rounded, color: AppColors.accentGold, size: 18),
                    ],
                  ],
                ),
                if (profileBio.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    profileBio,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFFE2E8F0), height: 1.35),
                  ),
                ],
                if (!_isLoadingStats && _rating > 0) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.star_rounded, color: AppColors.accentGold, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              "$ratingLabel$reviewsSuffix${isVerified ? ' • Verified' : ''}",
                              style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomingRequestsSection(BuildContext context, SessionProvider sessionProv) {
    if (sessionProv.incomingRequests.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      children: sessionProv.incomingRequests.map((req) {
        final isCall = req.type == SessionType.call || req.type == SessionType.video;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF16A34A), width: 1.5),
            boxShadow: [
              BoxShadow(color: const Color(0xFF16A34A).withOpacity(0.12), blurRadius: 10, offset: const Offset(0, 3)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: const Color(0xFFDCFCE7),
                    radius: 18,
                    child: Icon(
                      isCall ? Icons.phone_in_talk_rounded : Icons.chat_rounded,
                      color: const Color(0xFF16A34A),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "INCOMING ${isCall ? 'CALL' : 'CHAT'} REQUEST",
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                        ),
                        Text(
                          req.clientName,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    "\$${req.ratePerMinute}/min",
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primary),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.errorRed),
                        foregroundColor: AppColors.errorRed,
                      ),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text("Decline"),
                      onPressed: () => sessionProv.declineSessionRequest(req),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.onlineGreen),
                      icon: const Icon(Icons.check_circle_rounded, color: Colors.black, size: 18),
                      label: const Text("ACCEPT SESSION", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                      onPressed: () async {
                        _isDialogShowing = true;
                        _currentShowingDialogRequestId = req.id;
                        Widget targetScreen = const LiveSessionScreen(isAdvisorView: true);
                        if (req.type == SessionType.video) {
                          targetScreen = const VideoCallScreen(isAdvisorView: true);
                        } else if (req.type == SessionType.call) {
                          targetScreen = const VoiceCallScreen(isAdvisorView: true);
                        }
                        final acceptFuture = sessionProv.acceptSessionRequest(req);
                        if (mounted) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => targetScreen),
                          ).then((_) {
                            _isDialogShowing = false;
                            _currentShowingDialogRequestId = null;
                          });
                        }
                        await acceptFuture;
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMetricsSection(SessionProvider sessionProv) {
    if (_isLoadingStats) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    final cards = <Widget>[];
    final double todayVal = sessionProv.totalEarningsToday;
    if (todayVal > 0) {
      cards.add(_buildMetricCard(
        "Today Earnings",
        "\$${todayVal.toStringAsFixed(2)}",
        Icons.account_balance_wallet_rounded,
        const Color(0xFF16A34A),
        const Color(0xFFDCFCE7),
      ));
    } else if (_earningsThisWeek > 0) {
      cards.add(_buildMetricCard(
        "This Week Earnings",
        "\$${_earningsThisWeek.toStringAsFixed(2)}",
        Icons.account_balance_wallet_rounded,
        const Color(0xFF16A34A),
        const Color(0xFFDCFCE7),
      ));
    } else if (_liveBalance > 0) {
      cards.add(_buildMetricCard(
        "Available Balance",
        "\$${_liveBalance.toStringAsFixed(2)}",
        Icons.account_balance_wallet_rounded,
        const Color(0xFF16A34A),
        const Color(0xFFDCFCE7),
      ));
    }

    if (sessionProv.completedSessionsToday > 0) {
      cards.add(_buildMetricCard(
        "Readings Done",
        "${sessionProv.completedSessionsToday}",
        Icons.auto_stories_rounded,
        const Color(0xFFD97706),
        const Color(0xFFFEF3C7),
      ));
    }

    if (_rating > 0) {
      cards.add(_buildMetricCard(
        "Rating",
        "${_rating.toStringAsFixed(1)} ★",
        Icons.star_rounded,
        const Color(0xFF0284C7),
        const Color(0xFFE0F2FE),
      ));
    }

    final totalAttempts = _totalSessions + _missedOrCancelled;
    if (_totalSessions > 0 && totalAttempts > 0) {
      cards.add(_buildMetricCard(
        "Response Rate",
        "${((_totalSessions / totalAttempts) * 100).round()}%",
        Icons.bolt_rounded,
        AppColors.primary,
        const Color(0xFFF3E8FF),
      ));
    }

    if (cards.isEmpty) {
      return const SizedBox.shrink();
    }

    final rows = <Widget>[];
    for (int i = 0; i < cards.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 10));
      if (i + 1 < cards.length) {
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cards[i]),
                const SizedBox(width: 10),
                Expanded(child: cards[i + 1]),
              ],
            ),
          ),
        );
      } else {
        rows.add(cards[i]);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Earnings & Metrics Overview",
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 10),
        ...rows,
      ],
    );
  }

  Widget _buildMetricCard(String label, String value, IconData icon, Color color, Color bgTint) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: bgTint, borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, color: color, size: 17),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _buildQuickToolsGrid(BuildContext context, SessionProvider sessionProv) {
    return Column(
      children: [
        _buildQuickToolCard(
          icon: Icons.mail_rounded,
          iconColor: const Color(0xFFB45309),
          iconBg: const Color(0xFFFEF3C7),
          title: "Text Reading Requests",
          badgeCount: _pendingTextReadings,
          subtitle: "Manage pending customer text questions, clarifications & replies",
          buttonLabel: "View Requests",
          buttonColor: const Color(0xFFB45309),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdvisorTextReadingsScreen()),
            ).then((_) => _loadDashboardData(silent: true));
          },
        ),
        const SizedBox(height: 10),
        _buildQuickToolCard(
          icon: Icons.diamond_rounded,
          iconColor: const Color(0xFF2E7D32),
          iconBg: const Color(0xFFDCFCE7),
          title: "Luxe Requests",
          subtitle: "Accept and manage high-value luxe customer service orders",
          buttonLabel: "View Orders",
          buttonColor: const Color(0xFF2E7D32),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdvisorPremiumRequestsScreen()),
            ).then((_) => _loadDashboardData(silent: true));
          },
        ),
        const SizedBox(height: 10),
        _buildQuickToolCard(
          icon: Icons.manage_accounts_rounded,
          iconColor: AppColors.primary,
          iconBg: const Color(0xFFF3E8FF),
          title: "Profile & Rate Setup",
          subtitle: "Update your advisor bio, qualifications & service pricing",
          buttonLabel: "Edit Setup",
          buttonColor: AppColors.primary,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdvisorProfileSetupScreen()),
            ).then((_) => _loadDashboardData(silent: true));
          },
        ),
      ],
    );
  }

  Widget _buildQuickToolCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    int badgeCount = 0,
    required String subtitle,
    required String buttonLabel,
    required Color buttonColor,
    required VoidCallback onPressed,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                    if (badgeCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: buttonColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          "$badgeCount",
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5, height: 1.3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: buttonColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: onPressed,
            child: Text(buttonLabel, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  String _mapRequestType(int? reqType) {
    switch (reqType) {
      case 1:
        return "Live Chat";
      case 2:
        return "Voice Call";
      case 3:
        return "Video Call";
      case 4:
        return "Text Reading";
      default:
        return "Reading";
    }
  }

  String _formatDuration(dynamic durationVal) {
    final mins = (durationVal is num) ? durationVal.toDouble() : (double.tryParse(durationVal?.toString() ?? '') ?? 0.0);
    if (mins <= 0) return "0m";
    final wholeMins = mins.floor();
    final secs = ((mins - wholeMins) * 60).round();
    if (wholeMins == 0) return "${secs}s";
    return secs > 0 ? "${wholeMins}m ${secs}s" : "${wholeMins}m";
  }

  String _formatRequestDate(dynamic dateVal) {
    if (dateVal == null) return "";
    try {
      final dt = DateTime.parse(dateVal.toString()).toLocal();
      return DateFormat('MMM d, h:mm a').format(dt);
    } catch (_) {
      return dateVal.toString();
    }
  }

  Widget _buildRecentSessionsList() {
    if (_isLoadingStats) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    if (_recentBookings.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: const [
            Icon(Icons.history_edu_rounded, color: Color(0xFF94A3B8), size: 36),
            SizedBox(height: 8),
            Text("No Client Sessions Yet", style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 14)),
            SizedBox(height: 4),
            Text("Completed readings will be recorded here automatically.", style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
          ],
        ),
      );
    }

    return Column(
      children: _recentBookings.take(5).map((b) {
        final clientName = (b['clientDisplayName']?.toString().isNotEmpty == true)
            ? b['clientDisplayName'].toString()
            : "Client";
        final typeLabel = _mapRequestType((b['requestType'] as num?)?.toInt());
        final durationLabel = _formatDuration(b['duration']);
        final status = b['status']?.toString() ?? '';
        final amount = ((b['chargedAmount'] as num?) ?? (b['advisorFee'] as num?) ?? 0).toDouble();
        final dateStr = _formatRequestDate(b['requestOn']);

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 6, offset: const Offset(0, 2)),
            ],
          ),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFFF3E8FF),
                radius: 18,
                child: Icon(Icons.person_outline_rounded, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(clientName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A))),
                    Text(
                      "$typeLabel • $durationLabel${status.isNotEmpty ? ' • $status' : ''}",
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text("\$${amount.toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF16A34A))),
                  if (dateStr.isNotEmpty)
                    Text(dateStr, style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

// Automatic Popup Dialog Component (Matching Web App IncomingRequestDialogComponent)
class _IncomingRequestDialogModal extends StatefulWidget {
  final SessionRequestItem req;
  final VoidCallback onAccept;
  final Function(SessionRequestItem) onDecline;

  const _IncomingRequestDialogModal({
    Key? key,
    required this.req,
    required this.onAccept,
    required this.onDecline,
  }) : super(key: key);

  @override
  State<_IncomingRequestDialogModal> createState() => _IncomingRequestDialogModalState();
}

class _IncomingRequestDialogModalState extends State<_IncomingRequestDialogModal> {
  int _remainingSeconds = 60; // 60s parity with Angular expiresInSeconds || 60
  Timer? _timer;
  bool _actionTaken = false;
  String _selectedReason = "Busy";

  @override
  void initState() {
    super.initState();
    AudioService.playRingtone();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        _timer = null;
        return;
      }
      final sessionProv = Provider.of<SessionProvider>(context, listen: false);
      if (sessionProv.sessionState == SessionState.active ||
          sessionProv.sessionState == SessionState.hold ||
          sessionProv.activeRequest?.id == widget.req.id) {
        timer.cancel();
        _timer = null;
        _actionTaken = true;
        AudioService.stopRingtone();
        return;
      }
      if (_actionTaken) {
        timer.cancel();
        _timer = null;
        AudioService.stopRingtone();
        return;
      }
      if (_remainingSeconds > 1) {
        if (mounted) {
          setState(() => _remainingSeconds--);
        }
      } else {
        timer.cancel();
        _timer = null;
        AudioService.stopRingtone();
        if (!_actionTaken && mounted) {
          _actionTaken = true;
          widget.onDecline(widget.req);
        }
      }
    });
  }

  @override
  void dispose() {
    AudioService.stopRingtone();
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = widget.req.type == SessionType.video;
    final isCall = widget.req.type == SessionType.call || isVideo;
    final serviceTitle = isVideo ? "Video Call" : (isCall ? "Voice Call" : "Chat Session");

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      child: Container(
        width: 340,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Ringing Icon
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 70,
                  height: 70,
                  child: CircularProgressIndicator(
                    value: _remainingSeconds / 60,
                    strokeWidth: 4,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.onlineGreen),
                    backgroundColor: Colors.black12,
                  ),
                ),
                CircleAvatar(
                  radius: 28,
                  backgroundColor: isVideo ? AppColors.accentCyan : (isCall ? AppColors.onlineGreen : AppColors.accentPurple),
                  child: Icon(
                    isVideo ? Icons.videocam_rounded : (isCall ? Icons.phone_in_talk_rounded : Icons.chat_rounded),
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Header Title
            Text(
              "Incoming $serviceTitle Request",
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimaryLight),
            ),
            const SizedBox(height: 10),

            // Client & Service Details
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bgLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Client:", style: TextStyle(color: AppColors.textSecondaryLight, fontSize: 13)),
                      Text(widget.req.clientName, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimaryLight, fontSize: 14)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Service:", style: TextStyle(color: AppColors.textSecondaryLight, fontSize: 13)),
                      Text(serviceTitle, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentPurple, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Rate:", style: TextStyle(color: AppColors.textSecondaryLight, fontSize: 13)),
                      Text("\$${widget.req.ratePerMinute.toStringAsFixed(2)} / min", style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.ctaGreen, fontSize: 13)),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Auto expire countdown text
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                "Auto-expire in $_remainingSeconds sec",
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFD97706)),
              ),
            ),

            const SizedBox(height: 20),

            // Approve / Reject Buttons (Web App Style)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.ctaGreen, width: 2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: _actionTaken
                        ? null
                        : () {
                            _actionTaken = true;
                            AudioService.stopRingtone();
                            _timer?.cancel();
                            _timer = null;
                            widget.onDecline(widget.req);
                          },
                    child: const Text("REJECT", style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.ctaGreen)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF369A23), Color(0xFF2E5626)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: _actionTaken
                          ? null
                          : () {
                              _actionTaken = true;
                              AudioService.stopRingtone();
                              _timer?.cancel();
                              _timer = null;
                              widget.onAccept();
                            },
                      child: const Text("APPROVE", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

