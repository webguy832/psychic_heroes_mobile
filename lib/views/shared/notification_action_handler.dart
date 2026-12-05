import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/audio_service.dart';
import '../../models/notification_model.dart';
import '../../models/session_request_model.dart';
import '../../providers/navigation_provider.dart';
import '../../providers/session_provider.dart';
import '../../providers/user_provider.dart';
import '../advisors/advisor_premium_requests_screen.dart';
import '../advisors/advisor_text_readings_screen.dart';
import '../advisors/live_session_screen.dart';
import '../advisors/video_call_screen.dart';
import '../advisors/voice_call_screen.dart';
import '../menu_pages/customer_premium_requests_screen.dart';
import '../menu_pages/reading_history_screen.dart';
import '../menu_pages/wallet_screen.dart';
import '../user/notifications_screen.dart';

Future<void> handleNotificationAction(
  BuildContext context,
  NotificationDto n, {
  bool fromNotificationsScreen = false,
}) async {
  final userProv = Provider.of<UserProvider>(context, listen: false);
  final sessionProv = Provider.of<SessionProvider>(context, listen: false);
  final navProv = Provider.of<NavigationProvider>(context, listen: false);

  if (!n.isRead && n.id > 0) {
    userProv.markNotificationAsRead(n.id);
  }

  final isAdvisor = userProv.isAdvisor;
  final type = n.notificationType;
  final text = '${n.title} ${n.message}'.toLowerCase();

  final isTextReading = type == 2 || type == 13 || type == 8 || text.contains('text reading');
  final isLuxe = type == 3 || type == 5 || type == 6 || type == 7 || text.contains('luxe') || text.contains('premium');
  final isVideoCall = type == 17 || text.contains('video');
  final isVoiceCall = type == 16 || text.contains('voice') || (text.contains('call') && !text.contains('video'));
  final isChatRequest = type == 14 || (text.contains('chat') && !text.contains('completed'));
  final isNewMessage = type == 15 || text.contains('new message');
  final isWallet = type == 9 || text.contains('wallet') || text.contains('payment') || text.contains('recharge') || text.contains('balance') || text.contains('fund');

  if (isTextReading) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => isAdvisor ? const AdvisorTextReadingsScreen() : const ReadingHistoryScreen(),
      ),
    );
    return;
  }

  if (isLuxe) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => isAdvisor ? const AdvisorPremiumRequestsScreen() : const CustomerPremiumRequestsScreen(),
      ),
    );
    return;
  }

  if (isAdvisor && (isVideoCall || isVoiceCall || isChatRequest)) {
    final requests = await sessionProv.refreshAdvisorIncomingRequests(force: true);
    if (!context.mounted) return;

    final preferredType = isVideoCall
        ? SessionType.video
        : (isVoiceCall ? SessionType.call : SessionType.chat);

    SessionRequestItem? matched;
    for (final r in requests) {
      if (r.type == preferredType) {
        matched = r;
        break;
      }
    }
    matched ??= requests.isNotEmpty ? requests.first : null;

    if (matched != null) {
      await _showIncomingRequestActionDialog(context, sessionProv, matched);
      return;
    }

    Navigator.of(context).popUntil((route) => route.isFirst);
    navProv.setTab(0);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('No pending live request found (it may already be handled or expired).'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return;
  }

  if (isNewMessage) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    navProv.setTab(2);
    return;
  }

  if (isAdvisor && text.contains('completed')) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    navProv.setTab(3);
    return;
  }

  if (isWallet) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const WalletScreen()),
    );
    return;
  }

  if (!fromNotificationsScreen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
  }
}

Future<void> _showIncomingRequestActionDialog(
  BuildContext context,
  SessionProvider sessionProv,
  SessionRequestItem req,
) async {
  final isVideo = req.type == SessionType.video;
  final isVoice = req.type == SessionType.call;
  final typeLabel = isVideo ? 'VIDEO CALL' : (isVoice ? 'VOICE CALL' : 'CHAT');
  final typeIcon = isVideo
      ? Icons.videocam_rounded
      : (isVoice ? Icons.phone_in_talk_rounded : Icons.chat_rounded);

  await showDialog(
    context: context,
    barrierDismissible: true,
    builder: (dialogCtx) {
      return AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Color(0xFFDCFCE7),
                shape: BoxShape.circle,
              ),
              child: Icon(typeIcon, color: const Color(0xFF16A34A), size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Incoming $typeLabel',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              req.clientName,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Rate: \$${req.ratePerMinute.toStringAsFixed(2)}/min',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.errorRed),
                    foregroundColor: AppColors.errorRed,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Decline'),
                  onPressed: () {
                    AudioService.stopRingtone();
                    Navigator.of(dialogCtx).pop();
                    sessionProv.declineSessionRequest(req);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.onlineGreen,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.check_circle_rounded, size: 18),
                  label: const Text('Accept', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: () async {
                    AudioService.stopRingtone();
                    Navigator.of(dialogCtx).pop();
                    Widget targetScreen = const LiveSessionScreen(isAdvisorView: true);
                    if (req.type == SessionType.video) {
                      targetScreen = const VideoCallScreen(isAdvisorView: true);
                    } else if (req.type == SessionType.call) {
                      targetScreen = const VoiceCallScreen(isAdvisorView: true);
                    }
                    final acceptFuture = sessionProv.acceptSessionRequest(req);
                    if (context.mounted) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => targetScreen),
                      );
                    }
                    await acceptFuture;
                  },
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}
