import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/user_provider.dart';
import '../user/login_screen.dart';
import '../user/notifications_screen.dart';

class NotificationBellButton extends StatelessWidget {
  final Color iconColor;
  final bool onlyWhenPushed;

  const NotificationBellButton({
    Key? key,
    this.iconColor = Colors.white,
    this.onlyWhenPushed = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (onlyWhenPushed && !Navigator.canPop(context)) {
      return const SizedBox.shrink();
    }
    final auth = Provider.of<AuthProvider>(context);
    final userProv = Provider.of<UserProvider>(context);
    final unread = auth.isLoggedIn ? userProv.unreadNotificationsCount : 0;

    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          tooltip: 'Notifications',
          icon: Icon(Icons.notifications_none_rounded, color: iconColor),
          onPressed: () {
            if (auth.isLoggedIn) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              );
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            }
          },
        ),
        if (unread > 0)
          Positioned(
            right: 8,
            top: 8,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                decoration: BoxDecoration(
                  color: AppColors.errorRed,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  unread > 99 ? '99+' : '$unread',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
