import 'package:flutter/material.dart';

import '../../viewmodels/viewmodels.dart';

/// Ícone de perfil exibido no canto da AppBar.
///
/// Sem sessão, abre o login. Com sessão, mostra o avatar e um menu com
/// nome, e-mail e a opção de sair.
class ProfileMenuButton extends StatelessWidget {
  final AuthViewModel? authViewModel;
  final VoidCallback onNavigateToLogin;

  const ProfileMenuButton({
    super.key,
    required this.authViewModel,
    required this.onNavigateToLogin,
  });

  @override
  Widget build(BuildContext context) {
    final vm = authViewModel;
    if (vm == null) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final user = vm.currentUser;
        if (!vm.isAuthenticated || user == null) {
          return IconButton(
            tooltip: 'Perfil',
            icon: const Icon(Icons.account_circle_outlined, size: 28),
            onPressed: onNavigateToLogin,
          );
        }

        final colorScheme = Theme.of(context).colorScheme;
        return PopupMenuButton<String>(
          tooltip: 'Perfil',
          offset: const Offset(0, 48),
          onSelected: (value) {
            if (value == 'logout') vm.signOut();
          },
          itemBuilder: (context) => [
            PopupMenuItem<String>(
              enabled: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.displayName,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    user.email,
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem<String>(
              value: 'logout',
              child: Row(
                children: [
                  Icon(Icons.logout, size: 18),
                  SizedBox(width: 12),
                  Text('Sair'),
                ],
              ),
            ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: UserAvatar(
              url: user.avatarUrl,
              initial: user.displayName.isNotEmpty
                  ? user.displayName[0].toUpperCase()
                  : 'U',
            ),
          ),
        );
      },
    );
  }
}

/// Avatar circular com a inicial do nome como fallback.
///
/// No Flutter Web, fotos do Google costumam falhar no carregamento via
/// canvas por CORS. `WebHtmlElementStrategy.fallback` usa um `<img>` nesses
/// casos, e o `errorBuilder` mostra a inicial se mesmo assim falhar.
class UserAvatar extends StatelessWidget {
  final String? url;
  final String initial;
  final double size;

  const UserAvatar({
    super.key,
    required this.url,
    required this.initial,
    this.size = 34,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: colorScheme.primary,
      child: Text(
        initial,
        style: TextStyle(
          color: colorScheme.onPrimary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: colorScheme.primary, width: 1.5),
      ),
      child: ClipOval(
        child: url == null
            ? fallback
            : Image.network(
                url!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
