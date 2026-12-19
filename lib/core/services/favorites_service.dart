import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'session_service.dart';

/// Favoritos da conta, compartilhados por todos os corações da tela.
class FavoritesService extends ChangeNotifier {
  FavoritesService({ApiClient? api}) : _api = api ?? ApiClient() {
    SessionService.instance.addListener(_sessionChanged);
    _sessionChanged();
  }

  static FavoritesService instance = FavoritesService();

  final ApiClient _api;
  final _ids = <String>{};
  final _saving = <String>{};
  String? _uid;

  bool contains(String productId) => _ids.contains(productId);

  void _sessionChanged() {
    final uid = SessionService.instance.currentUser?['uid']?.toString();
    if (uid == _uid) return;
    _uid = uid;
    _ids.clear();
    notifyListeners();
    if (uid != null) _load(uid);
  }

  Future<void> _load(String uid) async {
    try {
      final ids = await _api.getFavoriteIds();
      if (uid != _uid) return;
      // Um toque feito durante a carga vale mais que a resposta dela.
      _ids.addAll(ids.where((id) => !_saving.contains(id)));
      notifyListeners();
    } catch (_) {
      // Sem a lista, os corações aparecem vazios; marcar continua funcionando.
    }
  }

  /// Muda na hora e desfaz se o servidor recusar. Devolve o novo estado.
  Future<bool> toggle(String productId) async {
    if (!_saving.add(productId)) return contains(productId);
    final uid = _uid;
    final favorite = !contains(productId);
    _set(productId, favorite);
    try {
      await _api.setFavorite(productId, favorite);
      return favorite;
    } catch (_) {
      if (uid == _uid) _set(productId, !favorite);
      rethrow;
    } finally {
      _saving.remove(productId);
    }
  }

  void _set(String productId, bool favorite) {
    favorite ? _ids.add(productId) : _ids.remove(productId);
    notifyListeners();
  }
}
