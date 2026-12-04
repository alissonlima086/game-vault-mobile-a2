import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../models/game.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/game_details_viewmodel.dart';
import '../widgets/star_rating.dart';
import 'details_sections.dart';

class GameDetailsView extends StatefulWidget {
  final GameDetailsViewModel viewModel;
  final AuthViewModel? authViewModel;
  final Function(Game game)? onSelectSimilarGame;
  final VoidCallback? onNavigateToLogin;

  const GameDetailsView({
    super.key,
    required this.viewModel,
    this.authViewModel,
    this.onSelectSimilarGame,
    this.onNavigateToLogin,
  });

  @override
  State<GameDetailsView> createState() => _GameDetailsViewState();
}

class _GameDetailsViewState extends State<GameDetailsView> {
  bool get _isAuthRequired =>
      widget.authViewModel != null && !widget.authViewModel!.isAuthenticated;

  Future<void> _showLoginRequiredDialog() async {
    final goToLogin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          Icons.lock_outline,
          size: 32,
          color: Theme.of(ctx).colorScheme.primary,
        ),
        title: const Text('Login necessário'),
        content: const Text(
          'Você precisa estar logado para adicionar jogos à sua biblioteca. Deseja ir para a tela de login?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.login, size: 18),
            label: const Text('Ir para Login'),
          ),
        ],
      ),
    );

    if (goToLogin == true && mounted) {
      if (widget.onNavigateToLogin != null) {
        widget.onNavigateToLogin!();
      } else {
        Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
      }
    }
  }

  Future<void> _openLogEditor() async {
    if (_isAuthRequired) {
      await _showLoginRequiredDialog();
      return;
    }

    final result = await showModalBottomSheet<_LogEditorResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (context) => _LogEditorSheet(viewModel: widget.viewModel),
    );

    if (!mounted || result == null) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.viewModel.feedbackMessage ??
              (result == _LogEditorResult.removed
                  ? 'Jogo removido da biblioteca.'
                  : 'Avaliação salva com sucesso.'),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: result == _LogEditorResult.saved
            ? widget.viewModel.selectedStatus.color
            : null,
      ),
    );
  }

  void _openGame(Game game) {
    if (widget.onSelectSimilarGame != null) {
      widget.onSelectSimilarGame!(game);
    } else {
      Navigator.of(context)
          .pushNamed('/details?id=${game.id}', arguments: game);
    }
  }

  Future<void> _addToWishlist() async {
    if (_isAuthRequired) {
      await _showLoginRequiredDialog();
      return;
    }
    widget.viewModel.setSelectedStatus(GameStatus.wishlist);
    final saved = await widget.viewModel.saveToLibrary();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved
              ? '${widget.viewModel.game.name} foi para sua lista de desejos.'
              : widget.viewModel.feedbackMessage ?? 'Erro ao salvar.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final game = widget.viewModel.game;
    final extras = widget.viewModel.extras;

    return Scaffold(
      appBar: AppBar(
        title: Text(game.name),
        leading: Navigator.canPop(context)
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Voltar',
                onPressed: () =>
                    Navigator.of(context).pushReplacementNamed('/'),
              ),
      ),
      body: ListenableBuilder(
        listenable: widget.authViewModel != null
            ? Listenable.merge([widget.viewModel, widget.authViewModel!])
            : widget.viewModel,
        builder: (context, _) {
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Cabeçalho: Capa + Metadados Principais
                    _buildHeaderSection(context, game, colorScheme),
                    const SizedBox(height: 24),

                    // Números da IGDB e da comunidade
                    StatsRow(
                      game: game,
                      stats: widget.viewModel.communityStats,
                    ),
                    const SizedBox(height: 20),

                    // Desenvolvedora e publicadora
                    if (extras != null &&
                        (extras.developers.isNotEmpty ||
                            extras.publishers.isNotEmpty)) ...[
                      CompaniesCard(
                        developers: extras.developers,
                        publishers: extras.publishers,
                      ),
                      const SizedBox(height: 24),
                    ],

                    if (extras != null && extras.tags.isNotEmpty) ...[
                      TagsSection(tags: extras.tags),
                      const SizedBox(height: 24),
                    ],

                    if (extras?.timeToBeat != null) ...[
                      TimeToBeatCard(timeToBeat: extras!.timeToBeat!),
                      const SizedBox(height: 24),
                    ],

                    // Sinopse / Descrição
                    if (game.summary != null &&
                        game.summary!.trim().isNotEmpty) ...[
                      Text(
                        'Sinopse',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        game.summary!,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // Enredo (Storyline)
                    if (game.storyline != null &&
                        game.storyline!.trim().isNotEmpty) ...[
                      Text(
                        'Enredo',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        game.storyline!,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // Plataformas Disponíveis
                    if (game.platforms.isNotEmpty) ...[
                      Text(
                        'Plataformas',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: game.platforms.map((platform) {
                          return Chip(
                            avatar: const Icon(Icons.devices, size: 16),
                            label: Text(platform),
                            visualDensity: VisualDensity.compact,
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Capturas de tela e vídeos
                    if (extras != null &&
                        (extras.screenshots.isNotEmpty ||
                            extras.videos.isNotEmpty)) ...[
                      MediaSection(
                        screenshots: extras.screenshots,
                        videos: extras.videos,
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Lojas e série
                    if (extras != null) ...[
                      StoresAndSeries(
                        stores: extras.stores,
                        series: extras.series,
                        seriesGames: widget.viewModel.seriesGames,
                        onGameSelected: _openGame,
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Avaliações da comunidade
                    ReviewsSection(
                      reviews: widget.viewModel.reviews,
                      loading: widget.viewModel.loadingCommunity,
                    ),
                    const SizedBox(height: 24),

                    // Recomendações: Jogos Semelhantes (IGDB)
                    _buildSimilarGamesSection(context, colorScheme),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSimilarGamesSection(
    BuildContext context,
    ColorScheme colorScheme,
  ) {
    final vm = widget.viewModel;

    if (vm.loadingSimilar) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withAlpha(50),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text(
              'Buscando recomendações na IGDB...',
              style: TextStyle(fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (vm.similarGames.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome, size: 20, color: colorScheme.primary),
            const SizedBox(width: 8),
            Text(
              'Jogos Semelhantes Recomendados',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 190,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: vm.similarGames.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final simGame = vm.similarGames[index];
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  if (widget.onSelectSimilarGame != null) {
                    widget.onSelectSimilarGame!(simGame);
                  } else {
                    Navigator.of(context).pushNamed(
                      '/details?id=${simGame.id}',
                      arguments: simGame,
                    );
                  }
                },
                child: Container(
                  width: 115,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withAlpha(70),
                    ),
                    color: colorScheme.surfaceContainerHighest.withAlpha(40),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: simGame.coverUrl != null
                            ? Image.network(
                                simGame.coverUrl!,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    _buildCoverPlaceholder(colorScheme),
                              )
                            : _buildCoverPlaceholder(colorScheme),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: Text(
                          simGame.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildHeaderSection(
    BuildContext context,
    Game game,
    ColorScheme colorScheme,
  ) {
    final dateFormat = DateFormat('dd/MM/yyyy');
    final formattedDate = game.firstReleaseDate != null
        ? dateFormat.format(game.firstReleaseDate!)
        : 'Data desconhecida';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 500;

        final coverWidget = Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 180, maxHeight: 250),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(60),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: game.coverUrl != null
                  ? Image.network(
                      game.coverUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          _buildCoverPlaceholder(colorScheme),
                    )
                  : _buildCoverPlaceholder(colorScheme),
            ),
          ),
        );

        final detailsWidget = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              game.name,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            // Avaliação e Lançamento
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 16,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      formattedDate,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Gêneros
            if (game.genres.isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: game.genres.map((genre) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: colorScheme.outlineVariant.withAlpha(80),
                      ),
                    ),
                    child: Text(
                      genre,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],

            // Ações do registro pessoal, logo abaixo do título
            const SizedBox(height: 20),
            _buildActionButtons(context),
          ],
        );

        if (isNarrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [coverWidget, const SizedBox(height: 16), detailsWidget],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            coverWidget,
            const SizedBox(width: 20),
            Expanded(child: detailsWidget),
          ],
        );
      },
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    final vm = widget.viewModel;
    final busy = vm.isLoading || vm.isSaving;

    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: [
        if (!vm.isInLibrary)
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.onAccent,
            ),
            onPressed: busy ? null : _addToWishlist,
            icon: const Icon(Icons.add),
            label: const Text('Adicionar à lista de desejos'),
          ),
        FilledButton.icon(
          onPressed: busy ? null : _openLogEditor,
          icon: Icon(
            vm.isInLibrary ? Icons.edit_note : Icons.rate_review_outlined,
          ),
          label: Text(vm.isInLibrary ? 'Editar avaliação' : 'Avaliar jogo'),
        ),
      ],
    );
  }

  Widget _buildCoverPlaceholder(ColorScheme colorScheme) {
    return Center(
      child: Icon(
        Icons.sports_esports,
        size: 48,
        color: colorScheme.onSurfaceVariant.withAlpha(120),
      ),
    );
  }
}

enum _LogEditorResult { saved, removed }

class _LogEditorSheet extends StatefulWidget {
  final GameDetailsViewModel viewModel;

  const _LogEditorSheet({required this.viewModel});

  @override
  State<_LogEditorSheet> createState() => _LogEditorSheetState();
}

class _LogEditorSheetState extends State<_LogEditorSheet> {
  late final TextEditingController _notesController;
  late GameStatus _status;
  int? _rating;
  late bool _isFavorite;
  late bool _isPublic;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(
      text: widget.viewModel.entry?.notes,
    );
    _status = widget.viewModel.selectedStatus;
    _rating = widget.viewModel.selectedRating;
    _isFavorite = widget.viewModel.isFavorite;
    _isPublic = widget.viewModel.isPublic;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    widget.viewModel.setSelectedStatus(_status);
    widget.viewModel.setSelectedRating(_rating);
    final notes = _notesController.text.trim();
    final success = await widget.viewModel.saveToLibrary(
      notes: notes.isEmpty ? null : notes,
      rating: _rating,
      isFavorite: _isFavorite,
      isPublic: _isPublic,
    );
    if (success && mounted) {
      Navigator.of(context).pop(_LogEditorResult.saved);
    }
  }

  Future<void> _remove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remover da biblioteca'),
        content: Text(
          'Deseja remover o registro de "${widget.viewModel.game.name}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final success = await widget.viewModel.removeFromLibrary();
    if (success && mounted) {
      Navigator.of(context).pop(_LogEditorResult.removed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) => AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.viewModel.isInLibrary ? 'Editar avaliação' : 'Avaliar jogo',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                widget.viewModel.game.name,
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              Text('Status', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: GameStatus.values.map((status) {
                  final selected = _status == status;
                  return ChoiceChip(
                    avatar: Icon(
                      status.icon,
                      size: 16,
                      color: selected ? Colors.white : status.color,
                    ),
                    label: Text(status.label),
                    selected: selected,
                    selectedColor: status.color,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : colorScheme.onSurface,
                    ),
                    onSelected: widget.viewModel.isSaving
                        ? null
                        : (value) {
                            if (value) setState(() => _status = status);
                          },
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              FilterChip(
                avatar: Icon(
                  _isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: _isFavorite ? Colors.white : Colors.red,
                ),
                label: const Text('Favorito'),
                selected: _isFavorite,
                selectedColor: Colors.red,
                labelStyle: TextStyle(
                  color: _isFavorite ? Colors.white : colorScheme.onSurface,
                  fontWeight: _isFavorite ? FontWeight.bold : FontWeight.normal,
                ),
                onSelected: widget.viewModel.isSaving
                    ? null
                    : (value) => setState(() => _isFavorite = value),
              ),
              const SizedBox(height: 20),
              Text(
                'Minha avaliação (opcional)',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              StarRatingInput(
                rating: _rating,
                onChanged: widget.viewModel.isSaving
                    ? (_) {}
                    : (value) => setState(() => _rating = value),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _notesController,
                maxLines: 3,
                enabled: !widget.viewModel.isSaving,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Anotações ou comentário (opcional)',
                  hintText: 'Ex: Joguei no PC com amigos...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Publicar minha avaliação'),
                subtitle: const Text(
                  'Sua nota e suas anotações aparecem para outros usuários, '
                  'com seu nome de perfil. Desligado, ficam só com você.',
                ),
                value: _isPublic,
                onChanged: widget.viewModel.isSaving
                    ? null
                    : (value) => setState(() => _isPublic = value),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (widget.viewModel.isInLibrary) ...[
                    IconButton.outlined(
                      tooltip: 'Remover da biblioteca',
                      onPressed: widget.viewModel.isSaving ? null : _remove,
                      color: colorScheme.error,
                      icon: const Icon(Icons.delete_outline),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: widget.viewModel.isSaving ? null : _save,
                      icon: widget.viewModel.isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_outlined),
                      label: const Text('Salvar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
