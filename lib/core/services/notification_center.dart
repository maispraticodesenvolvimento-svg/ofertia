import 'dart:async';

import 'package:flutter/widgets.dart';

import 'api_client.dart';
import 'session_service.dart';

/// Quantidade de notificações não lidas, conferida a cada minuto com o app visível.
class NotificationCenter extends ChangeNotifier {
  NotificationCenter._();
  static final NotificationCenter instance = NotificationCenter._();

  static const _interval = Duration(minutes: 1);

  Timer? _timer;
  String? _uid;
  int _unread = 0;

  int get unread => _unread;

  /// Chamado só em main(), para que os testes não deixem um timer aberto.
  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(_interval, (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == null || state == AppLifecycleState.resumed) refresh();
    });
    SessionService.instance.addListener(_sessionChanged);
    _sessionChanged();
  }

  void _sessionChanged() {
    final uid = SessionService.instance.currentUser?['uid']?.toString();
    if (uid == _uid) return;
    _uid = uid;
    update(const []);
    refresh();
  }

  Future<void> refresh() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final items = await ApiClient().getNotifications();
      if (uid == _uid) update(items);
    } catch (_) {
      // Tenta de novo no próximo ciclo.
    }
  }

  void update(List<Map<String, dynamic>> items) {
    final unread = items.where((item) => item['read'] != true).length;
    if (unread == _unread) return;
    _unread = unread;
    notifyListeners();
  }
}
