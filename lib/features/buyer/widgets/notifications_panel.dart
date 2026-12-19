import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/notification_center.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/product_image.dart';

class NotificationsPanel extends StatefulWidget {
  const NotificationsPanel({super.key, this.api});

  final ApiClient? api;

  static void show(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar notificações',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, __, ___) => const NotificationsPanel(),
      transitionBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
            .chain(CurveTween(curve: Curves.easeOutCubic))
            .animate(animation),
        child: child,
      ),
    );
  }

  @override
  State<NotificationsPanel> createState() => _NotificationsPanelState();
}

class _NotificationsPanelState extends State<NotificationsPanel> {
  late final ApiClient _api = widget.api ?? ApiClient();
  late Future<List<Map<String, dynamic>>> _notifications;
  Map<String, String> _images = const {};

  @override
  void initState() {
    super.initState();
    _notifications = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final items = await _api.getNotifications();
    NotificationCenter.instance.update(items);
    if (items.any((item) => !_images.containsKey(item['id']))) _loadImages();
    return items;
  }

  /// Sem as fotos, a lista continua funcionando com o ícone.
  Future<void> _loadImages() async {
    try {
      final images = await _api.getNotificationImages();
      if (mounted) setState(() => _images = images);
    } catch (_) {}
  }

  void _reload() => setState(() => _notifications = _load()..ignore());

  Future<void> _open(Map<String, dynamic> item) async {
    final id = item['id'].toString();
    final link = item['link']?.toString() ?? '';
    final unread = item['read'] != true;
    if (!link.startsWith('/')) {
      if (unread) await _markRead(id);
      return;
    }
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.go(link);
    if (unread) {
      try {
        await _api.markNotificationRead(id);
      } catch (_) {}
      await NotificationCenter.instance.refresh();
    }
  }

  Future<void> _markRead(String id) async {
    try {
      await _api.markNotificationRead(id);
      _reload();
    } catch (error) {
      if (mounted) _message(error.toString());
    }
  }

  Future<void> _delete(String id) async {
    try {
      await _api.deleteNotification(id);
      _reload();
    } catch (error) {
      if (mounted) _message(error.toString());
    }
  }

  void _message(String value) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Colors.white,
          child: SizedBox(
            width: 380,
            height: double.infinity,
            child: Column(children: [
              Padding(
                padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 14, 12, 14),
                child: Row(children: [
                  const Icon(Icons.notifications_outlined, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Notificações', style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 16))),
                  IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
                ]),
              ),
              const Divider(height: 1),
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _notifications,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                    if (snapshot.hasError) return _empty(snapshot.error.toString(), Icons.cloud_off_outlined);
                    final items = snapshot.data ?? const <Map<String, dynamic>>[];
                    if (items.isEmpty) return _empty('Nenhuma notificação.', Icons.notifications_none);
                    return ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final id = item['id'].toString();
                        final read = item['read'] == true;
                        return Dismissible(
                          key: ValueKey(id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => _delete(id),
                          background: Container(alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), color: AppColors.error.withValues(alpha: 0.1), child: const Icon(Icons.delete_outline, color: AppColors.error)),
                          child: ListTile(
                            tileColor: read ? Colors.white : AppColors.primarySurface.withValues(alpha: 0.5),
                            leading: SizedBox.square(
                              dimension: 48,
                              child: _images[id] == null
                                  ? Icon(read ? Icons.notifications_none : Icons.notifications_active_outlined, color: AppColors.primary)
                                  : ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: ColoredBox(
                                        color: Colors.white,
                                        child: ProductImage(dataUrl: _images[id], fit: BoxFit.contain),
                                      ),
                                    ),
                            ),
                            title: Text(item['title']?.toString() ?? '', style: GoogleFonts.inter(fontWeight: read ? FontWeight.w500 : FontWeight.w700, fontSize: 13)),
                            subtitle: Text(item['body']?.toString() ?? '', style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600)),
                            trailing: item['link'] == null ? null : const Icon(Icons.chevron_right, size: 18, color: AppColors.grey500),
                            onTap: () => _open(item),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _empty(String text, IconData icon) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 38, color: AppColors.grey400),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: GoogleFonts.inter(color: AppColors.grey600)),
          ]),
        ),
      );
}
