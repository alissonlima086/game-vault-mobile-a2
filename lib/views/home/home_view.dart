import 'package:flutter/material.dart';

import '../../models/game.dart';
import '../../services/igdb_service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/discovery_viewmodel.dart';
import '../../viewmodels/library_viewmodel.dart';
import '../widgets/star_rating.dart';

class HomeView extends StatefulWidget {
  final LibraryViewModel libraryViewModel;
  final IIgdbService igdbService;
  final AuthViewModel? authViewModel;
  final VoidCallback onNavigateToSearch;
  final VoidCallback onNavigateToLibrary;
  final VoidCallback onNavigateToLogin;
  final Function(Game game)? onGameSelected;

  const HomeView({
    super.key,
    required this.libraryViewModel,
    required this.igdbService,
    this.authViewModel,
    required this.onNavigateToSearch,
    required this.onNavigateToLibrary,
    required this.onNavigateToLogin,
    this.onGameSelected,
  });

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  late final DiscoveryViewModel _discoveryViewModel;

  LibraryViewModel get libraryViewModel => widget.libraryViewModel;
  AuthViewModel? get authViewModel => widget.authViewModel;
  VoidCallback get onNavigateToSearch => widget.onNavigateToSearch;
  VoidCallback get onNavigateToLibrary => widget.onNavigateToLibrary;
  Function(Game game)? get onGameSelected => widget.onGameSelected;

  @override
  void initState() {
    super.initState();
    _discoveryViewModel = DiscoveryViewModel(service: widget.igdbService);
  }

  @override
  void dispose() {
    _discoveryViewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.videogame_asset, color: colorScheme.primary),
            const SizedBox(width: 10),
            const Text('ZVault', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          libraryViewModel,
          _discoveryViewModel,
          ?authViewModel,
        ]),
        builder: (context, _) {
          // Sem um serviço de autenticação configurado, mantém o modo local.
          final isAuthenticated =
              authViewModel == null || authViewModel?.isAuthenticated == true;
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!isAuthenticated) ...[
                      _buildGuestHero(context, colorScheme),
                      const SizedBox(height: 28),
                    ],
                    if (isAuthenticated) ...[
                      if (authViewModel != null) ...[
                        _buildAuthCard(context, colorScheme),
                        const SizedBox(height: 20),
                      ],
                      Text(
                        'Visão Geral da Biblioteca',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildStatsRow(context, colorScheme),
                      const SizedBox(height: 28),
                      _buildRecentGamesSection(context, colorScheme),
                      const SizedBox(height: 32),
                    ],
                    _buildDiscoverySection(context, colorScheme),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildGuestHero(BuildContext context, ColorScheme colorScheme) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colorScheme.primaryContainer,
            colorScheme.secondaryContainer.withAlpha(150),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Wrap(
        spacing: 24,
        runSpacing: 20,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Descubra seu próximo jogo',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Explore o catálogo livremente. Entre somente quando quiser criar logs, avaliar e sincronizar sua biblioteca.',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: widget.onNavigateToLogin,
                icon: const Icon(Icons.login),
                label: const Text('Entrar'),
              ),
              OutlinedButton.icon(
                onPressed: onNavigateToSearch,
                icon: const Icon(Icons.search),
                label: const Text('Pesquisar'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAuthCard(BuildContext context, ColorScheme colorScheme) {
    final vm = authViewModel!;
    final user = vm.currentUser;

    if (vm.isAuthenticated && user != null) {
      return Card(
        elevation: 0,
        color: colorScheme.primaryContainer.withAlpha(80),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colorScheme.primary.withAlpha(80)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: colorScheme.primary,
                backgroundImage: user.avatarUrl != null
                    ? NetworkImage(user.avatarUrl!)
                    : null,
                child: user.avatarUrl == null
                    ? Text(
                        user.displayName.isNotEmpty
                            ? user.displayName[0].toUpperCase()
                            : 'U',
                        style: TextStyle(
                          color: colorScheme.onPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Olá, ${user.displayName}!',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Sincronizado na nuvem (${user.email})',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => vm.signOut(),
                icon: const Icon(Icons.logout, size: 16),
                label: const Text('Sair'),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildDiscoverySection(BuildContext context, ColorScheme colorScheme) {
    final theme = Theme.of(context);
    final vm = _discoveryViewModel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome, color: colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Descubra novos jogos',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Atualizar sugestões',
              onPressed: vm.isLoading ? null : vm.refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (vm.isLoading && vm.games.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            ),
          )
        else if (vm.errorMessage != null && vm.games.isEmpty)
          Center(
            child: Column(
              children: [
                Text(vm.errorMessage!),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: vm.refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tentar novamente'),
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 800
                  ? 6
                  : constraints.maxWidth >= 560
                  ? 4
                  : 2;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: vm.games.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.66,
                ),
                itemBuilder: (context, index) =>
                    _buildDiscoveryCard(context, vm.games[index], colorScheme),
              );
            },
          ),
      ],
    );
  }

  Widget _buildDiscoveryCard(
    BuildContext context,
    Game game,
    ColorScheme colorScheme,
  ) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onGameSelected?.call(game),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: game.coverUrl == null
                  ? _buildPlaceholder(colorScheme)
                  : Image.network(
                      game.coverUrl!,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _buildPlaceholder(colorScheme),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    game.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    game.releaseYear == 'N/A'
                        ? 'Ano não informado'
                        : game.releaseYear,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow(BuildContext context, ColorScheme colorScheme) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 600;
        final cards = [
          _buildStatCard(
            context,
            title: 'Total',
            count: libraryViewModel.totalCount,
            icon: Icons.games,
            color: colorScheme.primary,
          ),
          _buildStatCard(
            context,
            title: GameStatus.wishlist.label,
            count: libraryViewModel.countForStatus(GameStatus.wishlist),
            icon: GameStatus.wishlist.icon,
            color: GameStatus.wishlist.color,
          ),
          _buildStatCard(
            context,
            title: GameStatus.playing.label,
            count: libraryViewModel.countForStatus(GameStatus.playing),
            icon: GameStatus.playing.icon,
            color: GameStatus.playing.color,
          ),
          _buildStatCard(
            context,
            title: GameStatus.completed.label,
            count: libraryViewModel.countForStatus(GameStatus.completed),
            icon: GameStatus.completed.icon,
            color: GameStatus.completed.color,
          ),
        ];

        if (isNarrow) {
          return GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.8,
            children: cards,
          );
        }

        return Row(
          children: cards
              .map(
                (c) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: c,
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: color.withAlpha(25),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color.withAlpha(80)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '$count',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentGamesSection(
    BuildContext context,
    ColorScheme colorScheme,
  ) {
    final theme = Theme.of(context);
    final recentEntries = libraryViewModel.recentEntries;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(Icons.history, color: colorScheme.primary, size: 22),
                const SizedBox(width: 8),
                Text(
                  'Adicionados Recentemente',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (recentEntries.isNotEmpty)
              TextButton.icon(
                onPressed: onNavigateToLibrary,
                icon: const Icon(Icons.arrow_forward, size: 16),
                label: const Text('Ver todos'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (recentEntries.isEmpty)
          Card(
            elevation: 0,
            color: colorScheme.surfaceContainerHighest.withAlpha(70),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.outlineVariant.withAlpha(70)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.videogame_asset_outlined,
                      size: 48,
                      color: colorScheme.onSurfaceVariant.withAlpha(140),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Sua biblioteca ainda está vazia',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pesquise jogos da IGDB e adicione-os para acompanhar seus status aqui.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: onNavigateToSearch,
                      icon: const Icon(Icons.search, size: 18),
                      label: const Text('Pesquisar Jogos na IGDB'),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 600;
              final crossAxisCount = isNarrow ? 2 : 4;

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: recentEntries.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: isNarrow ? 0.68 : 0.65,
                ),
                itemBuilder: (context, index) {
                  final entry = recentEntries[index];
                  return _buildRecentGameCard(context, entry, colorScheme);
                },
              );
            },
          ),
      ],
    );
  }

  Widget _buildRecentGameCard(
    BuildContext context,
    LibraryEntry entry,
    ColorScheme colorScheme,
  ) {
    final game = entry.game;

    return Card(
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colorScheme.outlineVariant.withAlpha(70)),
      ),
      child: InkWell(
        onTap: () {
          if (onGameSelected != null) {
            onGameSelected!(game);
          } else {
            onNavigateToLibrary();
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Capa do Jogo
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  game.coverUrl != null
                      ? Image.network(
                          game.coverUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              _buildPlaceholder(colorScheme),
                        )
                      : _buildPlaceholder(colorScheme),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha(180),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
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
                              color: entry.status.color,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (entry.isFavorite)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.black.withAlpha(180),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.favorite,
                          size: 15,
                          color: Colors.red,
                          semanticLabel: 'Favorito',
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Informações do Jogo
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    game.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        game.releaseYear != 'N/A' ? game.releaseYear : 'N/D',
                        style: TextStyle(
                          fontSize: 11,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (entry.userRating != null)
                        StarRatingDisplay(
                          rating: entry.userRating!,
                          iconSize: 12,
                          showValue: false,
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

  Widget _buildPlaceholder(ColorScheme colorScheme) {
    return Container(
      color: colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.videogame_asset_outlined,
          size: 36,
          color: colorScheme.onSurfaceVariant.withAlpha(100),
        ),
      ),
    );
  }
}
