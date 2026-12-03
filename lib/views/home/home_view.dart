import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../models/game.dart';
import '../../services/igdb_service.dart';
import '../../services/personalized_recommendations_service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/discovery_viewmodel.dart';
import '../../viewmodels/library_viewmodel.dart';
import '../../viewmodels/personalized_recommendations_viewmodel.dart';
import '../../app/theme.dart';
import '../widgets/game_cards.dart';
import '../widgets/star_rating.dart';

class HomeView extends StatefulWidget {
  final LibraryViewModel libraryViewModel;
  final IIgdbService igdbService;
  final AuthViewModel? authViewModel;
  final IPersonalizedRecommendationsService? recommendationsService;
  final VoidCallback onNavigateToSearch;
  final VoidCallback onNavigateToLibrary;
  final VoidCallback onNavigateToLogin;
  final Function(Game game)? onGameSelected;

  const HomeView({
    super.key,
    required this.libraryViewModel,
    required this.igdbService,
    this.authViewModel,
    this.recommendationsService,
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
  late final PersonalizedRecommendationsViewModel _recommendationsViewModel;

  LibraryViewModel get libraryViewModel => widget.libraryViewModel;
  AuthViewModel? get authViewModel => widget.authViewModel;
  VoidCallback get onNavigateToSearch => widget.onNavigateToSearch;
  VoidCallback get onNavigateToLibrary => widget.onNavigateToLibrary;
  Function(Game game)? get onGameSelected => widget.onGameSelected;

  @override
  void initState() {
    super.initState();
    _discoveryViewModel = DiscoveryViewModel(service: widget.igdbService);
    _recommendationsViewModel = PersonalizedRecommendationsViewModel(
      service:
          widget.recommendationsService ?? PersonalizedRecommendationsService(),
    );
    widget.libraryViewModel.addListener(_syncRecommendationContext);
    widget.authViewModel?.addListener(_syncRecommendationContext);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncRecommendationContext();
    });
  }

  void _syncRecommendationContext() {
    final entries = widget.libraryViewModel.allEntries.toList()
      ..sort((a, b) => a.game.id.compareTo(b.game.id));
    final signature = entries
        .map((entry) => '${entry.game.id}:${entry.isFavorite}')
        .join(',');
    unawaited(
      _recommendationsViewModel.sync(
        userId: widget.authViewModel?.currentUser?.id,
        favoriteCount: widget.libraryViewModel.favoriteCount,
        librarySignature: signature,
      ),
    );
  }

  @override
  void dispose() {
    widget.libraryViewModel.removeListener(_syncRecommendationContext);
    widget.authViewModel?.removeListener(_syncRecommendationContext);
    _discoveryViewModel.dispose();
    _recommendationsViewModel.dispose();
    super.dispose();
  }

  /// Largura a partir da qual a Home usa duas colunas.
  static const double _twoColumnBreakpoint = 1100;
  static const double _sidePanelWidth = 340;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: Listenable.merge([
          libraryViewModel,
          _discoveryViewModel,
          _recommendationsViewModel,
          ?authViewModel,
        ]),
        builder: (context, _) {
          // Sem um serviço de autenticação configurado, mantém o modo local.
          final isAuthenticated =
              authViewModel == null || authViewModel?.isAuthenticated == true;
          final personalized =
              authViewModel?.isAuthenticated == true &&
              libraryViewModel.favoriteCount > 0;

          return LayoutBuilder(
            builder: (context, constraints) {
              final twoColumns = constraints.maxWidth >= _twoColumnBreakpoint;
              final hero = _HeroCarousel(
                slides: isAuthenticated ? _memberSlides() : _guestSlides(),
              );
              final suggestions = _buildSuggestionsSection(
                context,
                personalized: personalized,
              );

              final Widget body;
              if (twoColumns) {
                body = Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          hero,
                          const SizedBox(height: 32),
                          if (isAuthenticated) ...[
                            _buildRecentGamesSection(context),
                            const SizedBox(height: 32),
                          ],
                          suggestions,
                        ],
                      ),
                    ),
                    const SizedBox(width: 28),
                    SizedBox(
                      width: _sidePanelWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isAuthenticated)
                            _LibraryStatsPanel(
                              libraryViewModel: libraryViewModel,
                              onOpenLibrary: onNavigateToLibrary,
                            )
                          else
                            _GuestBenefitsPanel(
                              onNavigateToLogin: widget.onNavigateToLogin,
                            ),
                          const SizedBox(height: 20),
                          _TrendingPanel(
                            games: _discoveryViewModel.games,
                            isLoading: _discoveryViewModel.isLoading,
                            onGameSelected: onGameSelected,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              } else {
                body = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    hero,
                    const SizedBox(height: 32),
                    if (isAuthenticated) ...[
                      const _SectionHeader(
                        icon: Icons.insights,
                        title: 'Visão Geral da Biblioteca',
                      ),
                      const SizedBox(height: 12),
                      _buildStatsRow(context),
                      const SizedBox(height: 32),
                      _buildRecentGamesSection(context),
                      const SizedBox(height: 32),
                    ],
                    suggestions,
                  ],
                );
              }

              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  twoColumns ? 32 : 20,
                  24,
                  twoColumns ? 32 : 20,
                  40,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1640),
                    child: body,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// Quantidade máxima de destaques no carrossel do topo.
  static const int _maxHeroSlides = 5;

  /// Jogos populares que têm capa, na ordem do ranking.
  Iterable<Game> get _popularWithCover =>
      _discoveryViewModel.games.where((game) => game.coverUrl != null);

  /// Destaques do visitante: o convite fica fixo e a capa gira entre os
  /// jogos populares.
  List<_FeaturedHero> _guestSlides() {
    _FeaturedHero slide({String? coverUrl, String? gameName}) => _FeaturedHero(
      coverUrl: coverUrl,
      badgeIcon: Icons.local_fire_department,
      badgeLabel: gameName == null ? 'Em alta agora' : 'Em alta · $gameName',
      title: 'Descubra seu próximo jogo',
      description: 'Explore o catálogo livremente. Entre somente quando quiser criar logs, avaliar e sincronizar sua biblioteca.',
      primaryAction: _HeroAction(
        label: 'Entrar',
        icon: Icons.login,
        onPressed: widget.onNavigateToLogin,
      ),
      secondaryAction: _HeroAction(
        label: 'Pesquisar',
        icon: Icons.search,
        onPressed: onNavigateToSearch,
      ),
    );

    final slides = [
      for (final game in _popularWithCover.take(_maxHeroSlides))
        slide(coverUrl: game.coverUrl, gameName: game.name),
    ];
    return slides.isEmpty ? [slide()] : slides;
  }

  /// Destaques de quem está logado: jogos em andamento primeiro, depois os
  /// adicionados mais recentemente. Com a coleção vazia, sugestões populares.
  List<_FeaturedHero> _memberSlides() {
    DateTime touched(LibraryEntry e) => e.updatedAt ?? e.addedAt;
    final entries = libraryViewModel.allEntries.toList()
      ..sort((a, b) {
        final aPlaying = a.status == GameStatus.playing ? 0 : 1;
        final bPlaying = b.status == GameStatus.playing ? 0 : 1;
        if (aPlaying != bPlaying) return aPlaying - bPlaying;
        return touched(b).compareTo(touched(a));
      });

    if (entries.isNotEmpty) {
      return [
        for (final entry in entries.take(_maxHeroSlides))
          _FeaturedHero(
            coverUrl: entry.game.coverUrl,
            badgeIcon: entry.status == GameStatus.playing
                ? Icons.play_circle_outline
                : entry.status.icon,
            badgeLabel: entry.status == GameStatus.playing
                ? 'Continue jogando'
                : 'Na sua coleção · ${entry.status.label}',
            title: entry.game.name,
            description: entry.game.shortDescription,
            primaryAction: _HeroAction(
              label: 'Ver detalhes',
              icon: Icons.arrow_forward,
              onPressed: () => onGameSelected?.call(entry.game),
            ),
            secondaryAction: _HeroAction(
              label: 'Minha biblioteca',
              icon: Icons.collections_bookmark_outlined,
              onPressed: onNavigateToLibrary,
            ),
          ),
      ];
    }

    final suggestions = _popularWithCover.take(_maxHeroSlides).toList();
    if (suggestions.isNotEmpty) {
      return [
        for (final game in suggestions)
          _FeaturedHero(
            coverUrl: game.coverUrl,
            badgeIcon: Icons.auto_awesome,
            badgeLabel: 'Sugestão para você',
            title: game.name,
            description: game.shortDescription,
            primaryAction: _HeroAction(
              label: 'Ver detalhes',
              icon: Icons.arrow_forward,
              onPressed: () => onGameSelected?.call(game),
            ),
            secondaryAction: _HeroAction(
              label: 'Explorar jogos',
              icon: Icons.search,
              onPressed: onNavigateToSearch,
            ),
          ),
      ];
    }

    return [
      _FeaturedHero(
        coverUrl: null,
        badgeIcon: Icons.waving_hand_outlined,
        badgeLabel: 'Bem-vindo de volta',
        title: 'Monte sua coleção',
        description: 'Busque jogos, marque o que quer jogar e acompanhe o que já terminou.',
        primaryAction: _HeroAction(
          label: 'Explorar jogos',
          icon: Icons.search,
          onPressed: onNavigateToSearch,
        ),
      ),
    ];
  }

  Widget _buildSuggestionsSection(
    BuildContext context, {
    required bool personalized,
  }) {
    final games = personalized
        ? _recommendationsViewModel.games
        : _discoveryViewModel.games;
    final isLoading = personalized
        ? _recommendationsViewModel.isLoading
        : _discoveryViewModel.isLoading;
    final errorMessage = personalized
        ? _recommendationsViewModel.errorMessage
        : _discoveryViewModel.errorMessage;
    final refresh = personalized
        ? _recommendationsViewModel.refresh
        : _discoveryViewModel.refresh;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          icon: Icons.auto_awesome,
          title: personalized ? 'Recomendados para você' : 'Jogos populares',
          trailing: IconButton(
            tooltip: 'Atualizar sugestões',
            onPressed: isLoading ? null : refresh,
            icon: const Icon(Icons.refresh),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: MediaQuery.of(context).disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 300),
          child: isLoading && games.isEmpty
              ? const SkeletonCarousel(key: ValueKey('loading'))
              : errorMessage != null && games.isEmpty
              ? _MessageCard(
                  key: const ValueKey('error'),
                  icon: Icons.cloud_off_outlined,
                  message: errorMessage,
                  action: OutlinedButton.icon(
                    onPressed: refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tentar novamente'),
                  ),
                )
              : personalized && games.isEmpty
              ? _MessageCard(
                  key: const ValueKey('empty'),
                  icon: Icons.recommend_outlined,
                  message: 'Ainda não encontramos recomendações para seus favoritos.',
                  action: OutlinedButton.icon(
                    onPressed: refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Atualizar recomendações'),
                  ),
                )
              : GameCarousel(
                  key: const ValueKey('games'),
                  itemCount: games.length,
                  itemBuilder: (context, index) {
                    final game = games[index];
                    return GamePosterCard(
                      game: game,
                      subtitle: _subtitleFor(game),
                      onTap: () => onGameSelected?.call(game),
                    );
                  },
                ),
        ),
      ],
    );
  }

  /// Ano de lançamento e primeiro gênero, ex.: "2020 · RPG".
  String _subtitleFor(Game game) {
    final year = game.releaseYear == 'N/A'
        ? 'Ano não informado'
        : game.releaseYear;
    return game.genres.isEmpty ? year : '$year · ${game.genres.first}';
  }

  Widget _buildStatsRow(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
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
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: color.withAlpha(40),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 14, color: color),
                ),
                const SizedBox(width: 8),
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
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentGamesSection(BuildContext context) {
    final recentEntries = libraryViewModel.recentEntries;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          icon: Icons.history,
          title: 'Adicionados Recentemente',
          trailing: recentEntries.isNotEmpty
              ? TextButton.icon(
                  onPressed: onNavigateToLibrary,
                  icon: const Icon(Icons.arrow_forward, size: 16),
                  label: const Text('Ver todos'),
                )
              : null,
        ),
        const SizedBox(height: 12),
        if (recentEntries.isEmpty)
          _MessageCard(
            icon: Icons.videogame_asset_outlined,
            title: 'Sua biblioteca ainda está vazia',
            message: 'Pesquise jogos da IGDB e adicione-os para acompanhar seus status aqui.',
            action: FilledButton.icon(
              onPressed: onNavigateToSearch,
              icon: const Icon(Icons.search, size: 18),
              label: const Text('Pesquisar Jogos na IGDB'),
            ),
          )
        else
          GameCarousel(
            // Com poucos jogos, um cartão de ação evita a linha vazia.
            itemCount:
                recentEntries.length + (recentEntries.length < 4 ? 1 : 0),
            itemBuilder: (context, index) => index < recentEntries.length
                ? _buildRecentGameCard(recentEntries[index])
                : AddGameCard(onTap: onNavigateToSearch),
          ),
      ],
    );
  }

  Widget _buildRecentGameCard(LibraryEntry entry) {
    final game = entry.game;

    return GamePosterCard(
      game: game,
      subtitle: game.releaseYear != 'N/A' ? game.releaseYear : 'N/D',
      onTap: () {
        if (onGameSelected != null) {
          onGameSelected!(game);
        } else {
          onNavigateToLibrary();
        }
      },
      topLeft: entry.isFavorite
          ? const CoverBadge(
              child: Icon(
                Icons.favorite,
                size: 14,
                color: Colors.redAccent,
                semanticLabel: 'Favorito',
              ),
            )
          : null,
      topRight: CoverBadge(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(entry.status.icon, size: 12, color: entry.status.color),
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
      trailing: entry.userRating != null
          ? StarRatingDisplay(
              rating: entry.userRating!,
              iconSize: 12,
              showValue: false,
            )
          : null,
    );
  }
}

/// Título de seção com ícone e ação opcional à direita.
class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;

  const _SectionHeader({
    required this.icon,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Cartão para estados vazios e de erro.
class _MessageCard extends StatelessWidget {
  final IconData icon;
  final String? title;
  final String message;
  final Widget? action;

  const _MessageCard({
    super.key,
    required this.icon,
    required this.message,
    this.title,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          children: [
            Icon(icon, size: 44, color: colorScheme.onSurfaceVariant),
            const SizedBox(height: 12),
            if (title != null) ...[
              Text(
                title!,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

/// Carrossel do topo da Home.
///
/// Troca de destaque a cada [_HeroCarousel.interval], com fade e leve deslize. Pausa com o
/// mouse em cima, reinicia a contagem após interação, não gira quando a tela
/// está coberta por outra rota e não gira com "reduzir movimento" ativo.
class _HeroCarousel extends StatefulWidget {
  final List<_FeaturedHero> slides;

  const _HeroCarousel({required this.slides});

  static const Duration interval = Duration(seconds: 6);

  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> {
  int _index = 0;
  int _direction = 1;
  bool _hovered = false;
  Timer? _timer;

  int get _count => widget.slides.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restartTimer();
  }

  @override
  void didUpdateWidget(_HeroCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index >= _count) _index = 0;
    if (oldWidget.slides.length != _count) _restartTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = null;
    if (_count < 2 || MediaQuery.of(context).disableAnimations) return;
    _timer = Timer.periodic(_HeroCarousel.interval, (_) {
      // Não gira com o mouse em cima nem quando outra tela cobre a Home.
      if (!mounted || _hovered || !TickerMode.of(context)) return;
      _go(_index + 1, restart: false);
    });
  }

  void _go(int target, {bool restart = true}) {
    if (_count < 2) return;
    setState(() {
      _direction = target >= _index ? 1 : -1;
      _index = target % _count;
      if (_index < 0) _index += _count;
    });
    if (restart) _restartTimer();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final index = _index.clamp(0, _count - 1);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final slide = widget.slides[index];

    final switcher = AnimatedSwitcher(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 450),
      // O destaque que sai some rápido para os textos não se sobreporem.
      reverseDuration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 160),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) {
        final isIncoming = child.key == ValueKey(index);
        final dx = 0.04 * _direction * (isIncoming ? 1 : -1);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(dx, 0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: KeyedSubtree(key: ValueKey(index), child: slide),
    );

    if (_count < 2) return switcher;

    return MouseRegion(
      onEnter: (_) => _hovered = true,
      onExit: (_) => _hovered = false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            // Arrastar para os lados troca o destaque no celular.
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity.abs() < 200) return;
              _go(velocity < 0 ? _index + 1 : _index - 1);
            },
            child: switcher,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < _count; i++)
                Semantics(
                  button: true,
                  selected: i == index,
                  label: 'Destaque ${i + 1} de $_count',
                  child: GestureDetector(
                    onTap: () => _go(i),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 8,
                        ),
                        child: AnimatedContainer(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 250),
                          width: i == index ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == index
                                ? AppColors.accent
                                : colorScheme.onSurfaceVariant.withAlpha(90),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              IconButton(
                tooltip: 'Destaque anterior',
                onPressed: () => _go(_index - 1),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Próximo destaque',
                onPressed: () => _go(_index + 1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ação de botão do hero.
class _HeroAction {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  const _HeroAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });
}

/// Destaque do topo da Home.
///
/// No celular a capa preenche o fundo. Em telas largas a capa vertical
/// ficaria esticada e borrada, então ela vai desfocada para o fundo e
/// aparece inteira como pôster à direita.
class _FeaturedHero extends StatelessWidget {
  final String? coverUrl;
  final IconData badgeIcon;
  final String badgeLabel;
  final String title;
  final String description;
  final _HeroAction primaryAction;
  final _HeroAction? secondaryAction;

  const _FeaturedHero({
    required this.coverUrl,
    required this.badgeIcon,
    required this.badgeLabel,
    required this.title,
    required this.description,
    required this.primaryAction,
    this.secondaryAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final cover = coverUrl;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;
        final Widget background;
        if (cover == null) {
          background = const SizedBox.shrink();
        } else if (isWide) {
          background = ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: Image.network(
              cover,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          );
        } else {
          background = Image.network(
            cover.replaceFirst('/t_cover_big/', '/t_1080p/'),
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.4),
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          );
        }

        final content = Padding(
          padding: EdgeInsets.fromLTRB(isWide ? 36 : 24, 28, 24, 26),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: isWide ? 260 : 230),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _HeroBadge(icon: badgeIcon, label: badgeLabel),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        (isWide
                                ? theme.textTheme.headlineLarge
                                : theme.textTheme.headlineMedium)
                            ?.copyWith(color: Colors.white, height: 1.15),
                  ),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Text(
                    description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFFDADAE6),
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: AppColors.onAccent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                      ),
                      onPressed: primaryAction.onPressed,
                      icon: Icon(primaryAction.icon),
                      label: Text(primaryAction.label),
                    ),
                    if (secondaryAction != null)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Color(0x99FFFFFF)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 14,
                          ),
                        ),
                        onPressed: secondaryAction!.onPressed,
                        icon: Icon(secondaryAction!.icon),
                        label: Text(secondaryAction!.label),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );

        return ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: MediaQuery.of(context).disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 500),
                  child: KeyedSubtree(
                    key: ValueKey('$cover-$isWide'),
                    child: SizedBox.expand(child: background),
                  ),
                ),
              ),
              // Gradiente escuro para manter o texto legível sobre qualquer capa.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomLeft,
                      end: Alignment.topRight,
                      colors: [
                        const Color(0xF20B0B12),
                        cover != null
                            ? const Color(0x990B0B12)
                            : colorScheme.primary.withAlpha(90),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(child: content),
                  if (isWide && cover != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 24, 40, 24),
                      child: _HeroPoster(url: cover),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeroBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeroBadge({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.accent.withAlpha(40),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.accent.withAlpha(120)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.accent),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFFFD2B0),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pôster do jogo em destaque, exibido no hero em telas largas.
class _HeroPoster extends StatelessWidget {
  final String url;

  const _HeroPoster({required this.url});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 172,
      height: 258,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x33FFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const CoverPlaceholder(),
      ),
    );
  }
}

/// Painel lateral com a distribuição da biblioteca por status.
class _LibraryStatsPanel extends StatelessWidget {
  final LibraryViewModel libraryViewModel;
  final VoidCallback onOpenLibrary;

  const _LibraryStatsPanel({
    required this.libraryViewModel,
    required this.onOpenLibrary,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = libraryViewModel.totalCount;
    final counts = {
      for (final status in GameStatus.values)
        status: libraryViewModel.countForStatus(status),
    };

    return _PanelCard(
      title: 'Visão Geral da Biblioteca',
      icon: Icons.insights,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$total',
                style: theme.textTheme.displaySmall?.copyWith(
                  color: colorScheme.onSurface,
                  height: 1,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  total == 1 ? 'jogo na coleção' : 'jogos na coleção',
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Barra segmentada com a proporção de cada status.
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 10,
              child: total == 0
                  ? ColoredBox(color: colorScheme.surfaceContainerHighest)
                  : TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: MediaQuery.of(context).disableAnimations
                          ? Duration.zero
                          : const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      builder: (context, t, _) => Row(
                        children: [
                          for (final status in GameStatus.values)
                            if (counts[status]! > 0)
                              Expanded(
                                flex: (counts[status]! * 1000 * t).round() + 1,
                                child: ColoredBox(color: status.color),
                              ),
                          Expanded(
                            flex: ((1 - t) * total * 1000).round() + 1,
                            child: ColoredBox(
                              color: colorScheme.surfaceContainerHighest,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          for (final status in GameStatus.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(status.icon, size: 17, color: status.color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      status.label,
                      style: TextStyle(color: colorScheme.onSurfaceVariant),
                    ),
                  ),
                  Text(
                    '${counts[status]}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      total == 0
                          ? '–'
                          : '${(counts[status]! * 100 / total).round()}%',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              const Icon(Icons.favorite, size: 17, color: Colors.redAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Favoritos',
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
              ),
              Text(
                '${libraryViewModel.favoriteCount}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onOpenLibrary,
            icon: const Icon(Icons.collections_bookmark_outlined, size: 18),
            label: const Text('Abrir biblioteca'),
          ),
        ],
      ),
    );
  }
}

/// Painel lateral do visitante com as vantagens de ter conta.
class _GuestBenefitsPanel extends StatelessWidget {
  final VoidCallback onNavigateToLogin;

  const _GuestBenefitsPanel({required this.onNavigateToLogin});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    const benefits = [
      (Icons.bookmark_border, 'Lista de desejos', 'Guarde o que quer jogar.'),
      (Icons.star_border, 'Avaliações e notas', 'Registre o que achou.'),
      (Icons.cloud_done_outlined, 'Na nuvem', 'Acesse do celular ou do PC.'),
    ];

    return _PanelCard(
      title: 'Com uma conta você pode',
      icon: Icons.person_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (icon, title, subtitle) in benefits)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withAlpha(40),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 18, color: colorScheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.onAccent,
            ),
            onPressed: onNavigateToLogin,
            child: const Text('Entrar com Google'),
          ),
        ],
      ),
    );
  }
}

/// Ranking numerado dos jogos populares.
class _TrendingPanel extends StatelessWidget {
  final List<Game> games;
  final bool isLoading;
  final Function(Game game)? onGameSelected;

  const _TrendingPanel({
    required this.games,
    required this.isLoading,
    required this.onGameSelected,
  });

  static const int _maxItems = 6;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final items = games.take(_maxItems).toList();

    return _PanelCard(
      title: 'Top da semana',
      icon: Icons.leaderboard_outlined,
      child: items.isEmpty
          ? Column(
              children: [
                for (var i = 0; i < (isLoading ? 4 : 0); i++)
                  Container(
                    height: 52,
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                if (!isLoading)
                  Text(
                    'Ranking indisponível no momento.',
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
              ],
            )
          : Column(
              children: [
                for (var i = 0; i < items.length; i++)
                  StaggeredEntrance(
                    index: i,
                    child: _TrendingTile(
                      rank: i + 1,
                      game: items[i],
                      onTap: () => onGameSelected?.call(items[i]),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _TrendingTile extends StatelessWidget {
  final int rank;
  final Game game;
  final VoidCallback onTap;

  const _TrendingTile({
    required this.rank,
    required this.game,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final meta = [
      if (game.releaseYear != 'N/A') game.releaseYear,
      if (game.genres.isNotEmpty) game.genres.first,
    ].join(' · ');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(
                '$rank',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: rank <= 3
                      ? AppColors.accent
                      : colorScheme.onSurfaceVariant.withAlpha(150),
                ),
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 40,
                height: 54,
                child: game.coverUrl != null
                    ? Image.network(
                        game.coverUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const CoverPlaceholder(),
                      )
                    : const CoverPlaceholder(),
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
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (meta.isNotEmpty)
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// Moldura comum dos painéis laterais.
class _PanelCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _PanelCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}
