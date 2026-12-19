import 'package:flutter/material.dart';

import '../../../core/services/notification_center.dart';
import '../../../core/theme/app_theme.dart';
import 'notifications_panel.dart';

/// Ícone com a quantidade de notificações não lidas.
class NotificationBadgeIcon extends StatelessWidget {
  const NotificationBadgeIcon({super.key, required this.color, this.size = 22});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: NotificationCenter.instance,
        builder: (context, _) {
          final unread = NotificationCenter.instance.unread;
          return Badge(
            isLabelVisible: unread > 0,
            backgroundColor: AppColors.error,
            label: Text(unread > 99 ? '99+' : '$unread'),
            child: Icon(Icons.notifications_outlined, color: color, size: size),
          );
        },
      );
}

class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key, required this.color, this.size = 22});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Notificações',
        onPressed: () => NotificationsPanel.show(context),
        icon: NotificationBadgeIcon(color: color, size: size),
      );
}
