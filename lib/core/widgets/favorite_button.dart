import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/favorites_service.dart';
import '../services/session_service.dart';
import '../theme/app_theme.dart';

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.productId, this.size = 22, this.onImage = false});

  final String productId;
  final double size;

  /// Fundo branco para continuar legível sobre a foto do produto.
  final bool onImage;

  Future<void> _toggle(BuildContext context) async {
    if (!SessionService.instance.isAuthenticated) {
      final current = GoRouterState.of(context).uri.toString();
      context.push('/login?redirect=${Uri.encodeComponent(current)}');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      final saved = await FavoritesService.instance.toggle(productId);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(saved ? 'Salvo nos seus favoritos.' : 'Removido dos favoritos.'),
          duration: const Duration(seconds: 2),
        ));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('$error'), backgroundColor: AppColors.error));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: FavoritesService.instance,
        builder: (context, _) {
          final saved = FavoritesService.instance.contains(productId);
          return IconButton(
            tooltip: saved ? 'Remover dos favoritos' : 'Salvar nos favoritos',
            onPressed: () => _toggle(context),
            visualDensity: VisualDensity.compact,
            style: onImage ? IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.9)) : null,
            icon: Icon(
              saved ? Icons.favorite : Icons.favorite_border,
              size: size,
              color: saved ? AppColors.error : AppColors.primary,
            ),
          );
        },
      );
}
