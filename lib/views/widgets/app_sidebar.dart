import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/game.dart';
import '../../viewmodels/viewmodels.dart';
import 'profile_menu_button.dart';

/// Item de navegação principal do app.
typedef NavDestination = ({IconData icon, IconData selectedIcon, String label});

/// Barra lateral do desktop: navegação, atalhos da biblioteca,
/// jogos recentes e o usuário no rodapé.
class AppSidebar extends StatelessWidget {
  static const double width = 264;

  final List<NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final LibraryViewModel libraryViewModel;
  final AuthViewModel? authViewModel;
  final VoidCallback onNavigateToLogin;

  /// Abre a Biblioteca já filtrada (status ou só favoritos).
  final void Function({GameStatus? status, bool favoritesOnly})
  onOpenLibraryFilter;
  final ValueChanged<Game> onGameSelected;

  const AppSidebar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.libraryViewModel,
    required this.authViewModel,
    required this.onNavigateToLogin,
    required this.onOpenLibraryFilter,
    required this.onGameSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // A sidebar é navegação: sem seleção de texto, para o cursor do mouse
    // não virar "texto" sobre os itens (o SelectionArea das telas o impõe).
    return SelectionContainer.disabled(
      child: Container(
        width: width,
        color: colorScheme.surfaceContainer,
        child: ListenableBuilder(
          listenable: Listenable.merge([libraryViewModel, ?authViewModel]),
          builder: (context, _) {
            // Sem serviço de autenticação, o app funciona em modo local.
            final isAuthenticated =
                authViewModel == null || authViewModel!.isAuthenticated;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
                    children: [
                      for (var i = 0; i < destinations.length; i++)
                        _NavTile(
                          icon: i == selectedIndex
                              ? destinations[i].selectedIcon
                              : destinations[i].icon,
                          label: destinations[i].label,
                          selected: i == selectedIndex,
                          count: i == 2 && isAuthenticated
                              ? libraryViewModel.totalCount
                              : null,
                          onTap: () => onDestinationSelected(i),
                        ),
                      const SizedBox(height: 20),
                      if (isAuthenticated) ...[
                        const _SectionLabel('Minha coleção'),
                        for (final status in GameStatus.values)
                          _NavTile(
                            icon: status.icon,
                            iconColor: status.color,
                            label: status.label,
                            count: libraryViewModel.countForStatus(status),
                            dense: true,
                            onTap: () => onOpenLibraryFilter(status: status),
                          ),
                        _NavTile(
                          icon: Icons.favorite_border,
                          iconColor: Colors.redAccent,
                          label: 'Favoritos',
                          count: libraryViewModel.favoriteCount,
                          dense: true,
                          onTap: () => onOpenLibraryFilter(favoritesOnly: true),
                        ),
                        if (libraryViewModel.recentEntries.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          const _SectionLabel('Recentes'),
                          for (final entry in libraryViewModel.recentEntries)
                            _RecentTile(
                              entry: entry,
                              onTap: () => onGameSelected(entry.game),
                            ),
                        ],
                      ] else
                        _GuestPromo(onNavigateToLogin: onNavigateToLogin),
                    ],
                  ),
                ),
                Divider(height: 1, color: colorScheme.outlineVariant),
                _UserFooter(
                  authViewModel: authViewModel,
                  onNavigateToLogin: onNavigateToLogin,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _NavTile extends StatefulWidget {
  final IconData icon;
  final Color? iconColor;
  final String label;
  final bool selected;
  final int? count;
  final bool dense;
  final VoidCallback onTap;

  const _NavTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.selected = false,
    this.count,
    this.dense = false,
  });

  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selected = widget.selected;
    final background = selected
        ? colorScheme.primary.withAlpha(46)
        : _hovered
        ? colorScheme.onSurface.withAlpha(14)
        : Colors.transparent;

    return Semantics(
      button: true,
      selected: selected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: MediaQuery.of(context).disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 160),
            margin: const EdgeInsets.only(bottom: 2),
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: widget.dense ? 8 : 11,
            ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  widget.icon,
                  size: widget.dense ? 19 : 22,
                  color:
                      widget.iconColor ??
                      (selected
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    widget.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: widget.dense ? 13.5 : 14.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected || !widget.dense
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (widget.count != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${widget.count}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentTile extends StatelessWidget {
  final LibraryEntry entry;
  final VoidCallback onTap;

  const _RecentTile({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final game = entry.game;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 32,
                height: 44,
                child: game.coverUrl != null
                    ? Image.network(
                        game.coverUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => ColoredBox(
                          color: colorScheme.surfaceContainerHighest,
                        ),
                      )
                    : ColoredBox(color: colorScheme.surfaceContainerHighest),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    game.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        entry.status.icon,
                        size: 12,
                        color: entry.status.color,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        entry.status.label,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Convite para entrar, mostrado ao visitante no lugar da coleção.
class _GuestPromo extends StatelessWidget {
  final VoidCallback onNavigateToLogin;

  const _GuestPromo({required this.onNavigateToLogin});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    const benefits = [
      (Icons.bookmark_border, 'Monte sua lista de desejos'),
      (Icons.star_border, 'Avalie e anote o que jogou'),
      (Icons.cloud_done_outlined, 'Sincronize entre dispositivos'),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colorScheme.primary.withAlpha(50),
            AppColors.accent.withAlpha(30),
          ],
        ),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sua coleção de jogos',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontFamily: 'Poppins', fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          for (final (icon, text) in benefits)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(icon, size: 16, color: colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.onAccent,
              ),
              onPressed: onNavigateToLogin,
              child: const Text('Criar conta grátis'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rodapé com o usuário logado ou o atalho para entrar.
class _UserFooter extends StatelessWidget {
  final AuthViewModel? authViewModel;
  final VoidCallback onNavigateToLogin;

  const _UserFooter({
    required this.authViewModel,
    required this.onNavigateToLogin,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final vm = authViewModel;
    final user = vm?.currentUser;

    if (vm == null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              Icons.offline_bolt_outlined,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Text(
              'Modo local',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    if (!vm.isAuthenticated || user == null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: OutlinedButton.icon(
          onPressed: onNavigateToLogin,
          icon: const Icon(Icons.login, size: 18),
          label: const Text('Já tenho conta'),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          UserAvatar(
            url: user.avatarUrl,
            size: 30,
            initial: user.displayName.isNotEmpty
                ? user.displayName[0].toUpperCase()
                : 'U',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFF10B981),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Sincronizado',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Sair',
            onPressed: vm.signOut,
            icon: Icon(
              Icons.logout,
              size: 19,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
