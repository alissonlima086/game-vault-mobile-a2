import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/catalog.dart';
import '../../models/game.dart';
import '../../viewmodels/catalog_viewmodel.dart';
import '../widgets/game_cards.dart';

/// Largura mínima para exibir o painel de filtros ao lado da grade.
const double _kSidePanelBreakpoint = 760;
const double _kUltraWideBreakpoint = 1680;
const double _kPanelWidth = 312;
const double _kCollapsedPanelWidth = 64;
const double _kResultsMaxWidth = 1240;

/// Catálogo completo de jogos, com filtros e grade de capas.
class CatalogView extends StatefulWidget {
  final CatalogViewModel viewModel;
  final ValueChanged<Game> onGameSelected;

  const CatalogView({
    super.key,
    required this.viewModel,
    required this.onGameSelected,
  });

  @override
  State<CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends State<CatalogView> {
  bool _showFilters = false;

  @override
  void initState() {
    super.initState();
    widget.viewModel.start();
  }

  Future<void> _openFiltersSheet() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: CatalogFiltersPanel(
          viewModel: widget.viewModel,
          onApplied: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  void _toggleFilters() => setState(() => _showFilters = !_showFilters);

  Widget _buildDesktopFilters(BuildContext context) {
    if (!_showFilters) {
      return Padding(
        padding: const EdgeInsets.only(left: 16, top: 16),
        child: ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) {
            final count = widget.viewModel.activeFilterCount;
            return Badge(
              isLabelVisible: count > 0,
              label: Text('$count'),
              child: IconButton.outlined(
                tooltip: 'Mostrar filtros',
                onPressed: _toggleFilters,
                icon: const Icon(Icons.tune),
              ),
            );
          },
        ),
      );
    }

    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 0, 24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Filtros', style: theme.textTheme.titleSmall),
                  ),
                  IconButton(
                    tooltip: 'Ocultar filtros',
                    onPressed: _toggleFilters,
                    icon: const Icon(Icons.chevron_left),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: CatalogFiltersPanel(viewModel: widget.viewModel),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useSidePanel = constraints.maxWidth >= _kSidePanelBreakpoint;
        final isUltraWide = constraints.maxWidth >= _kUltraWideBreakpoint;
        final resultsWidth = isUltraWide
            ? (_showFilters ? 1480.0 : 1680.0)
            : _kResultsMaxWidth;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (useSidePanel)
              SizedBox(
                width: _showFilters ? _kPanelWidth : _kCollapsedPanelWidth,
                child: _buildDesktopFilters(context),
              ),
            Expanded(
              child: Align(
                alignment: isUltraWide
                    ? Alignment.topLeft
                    : Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: resultsWidth),
                  child: _CatalogResults(
                    viewModel: widget.viewModel,
                    onGameSelected: widget.onGameSelected,
                    onOpenFilters: useSidePanel ? null : _openFiltersSheet,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CatalogResults extends StatelessWidget {
  final CatalogViewModel viewModel;
  final ValueChanged<Game> onGameSelected;
  final VoidCallback? onOpenFilters;

  const _CatalogResults({
    required this.viewModel,
    required this.onGameSelected,
    required this.onOpenFilters,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final state = viewModel.state;

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Catálogo completo',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (onOpenFilters != null) ...[
                      const SizedBox(width: 12),
                      Badge(
                        isLabelVisible: viewModel.activeFilterCount > 0,
                        label: Text('${viewModel.activeFilterCount}'),
                        child: OutlinedButton.icon(
                          onPressed: onOpenFilters,
                          icon: const Icon(Icons.tune, size: 18),
                          label: const Text('Filtros'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (viewModel.optionsFailed)
              SliverToBoxAdapter(
                child: ListTile(
                  title: const Text('Não foi possível carregar os filtros.'),
                  trailing: TextButton(
                    onPressed: viewModel.loadingOptions
                        ? null
                        : viewModel.loadOptions,
                    child: const Text('Tentar novamente'),
                  ),
                ),
              ),
            if (state == CatalogState.loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state == CatalogState.error)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _CenteredMessage(
                  icon: Icons.error_outline,
                  title: 'Não foi possível carregar o catálogo',
                  message: viewModel.errorMessage,
                  actionLabel: 'Tentar novamente',
                  onAction: viewModel.retry,
                ),
              )
            else if (state == CatalogState.empty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _CenteredMessage(
                  icon: Icons.search_off,
                  title: 'Nenhum jogo encontrado',
                  message: 'Tente remover alguns filtros.',
                  actionLabel: 'Limpar filtros',
                  onAction: viewModel.clearFilters,
                ),
              )
            else ...[
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 210,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: kPosterWidth / kPosterHeight,
                  ),
                  itemCount: viewModel.games.length,
                  itemBuilder: (context, index) {
                    final game = viewModel.games[index];
                    final badge = game.typeBadge;
                    return GamePosterCard(
                      key: ValueKey(game.id),
                      game: game,
                      width: double.infinity,
                      revealOnHover: true,
                      subtitle: game.firstReleaseDate != null
                          ? DateFormat('dd/MM/yyyy')
                                .format(game.firstReleaseDate!)
                          : null,
                      topLeft: badge == null ? null : _TypeBadge(badge),
                      onTap: () => onGameSelected(game),
                    );
                  },
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: viewModel.isLoadingMore
                        ? const CircularProgressIndicator()
                        : viewModel.hasMore
                        ? OutlinedButton(
                            onPressed: viewModel.loadMore,
                            child: Text(
                              viewModel.loadMoreFailed
                                  ? 'Tentar carregar mais novamente'
                                  : 'Carregar mais',
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _TypeBadge extends StatelessWidget {
  final String label;

  const _TypeBadge(this.label);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(150),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String actionLabel;
  final VoidCallback onAction;

  const _CenteredMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: colorScheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}

/// Painel com ordenação, filtros e o botão "Aplicar".
class CatalogFiltersPanel extends StatelessWidget {
  final CatalogViewModel viewModel;

  /// Chamado depois de aplicar (ex.: para fechar o painel em tela pequena).
  final VoidCallback? onApplied;

  const CatalogFiltersPanel({
    super.key,
    required this.viewModel,
    this.onApplied,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final filters = viewModel.filters;
        final options = viewModel.options;
        final maxYear = viewModel.maxYear;

        void update(CatalogFilters next) => viewModel.updateFilters(next);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FieldLabel('Ordenar por'),
            DropdownButtonFormField<CatalogSort>(
              initialValue: filters.sort,
              isExpanded: true,
              decoration: _fieldDecoration(context),
              items: [
                for (final sort in CatalogSort.values)
                  DropdownMenuItem(value: sort, child: Text(sort.label)),
              ],
              onChanged: (sort) {
                if (sort != null) viewModel.setSort(sort);
              },
            ),
            _MultiSelectField(
              label: 'Plataforma',
              options: options.platforms,
              selected: filters.platforms,
              onChanged: (ids) => update(filters.copyWith(platforms: ids)),
            ),
            _MultiSelectField(
              label: 'Gênero',
              options: options.genres,
              selected: filters.genres,
              onChanged: (ids) => update(filters.copyWith(genres: ids)),
            ),
            _MultiSelectField(
              label: 'Tema',
              options: options.themes,
              selected: filters.themes,
              onChanged: (ids) => update(filters.copyWith(themes: ids)),
            ),
            _MultiSelectField(
              label: 'Modo de jogo',
              options: options.gameModes,
              selected: filters.gameModes,
              onChanged: (ids) => update(filters.copyWith(gameModes: ids)),
            ),
            _MultiSelectField(
              label: 'Perspectiva do jogador',
              options: options.perspectives,
              selected: filters.perspectives,
              onChanged: (ids) => update(filters.copyWith(perspectives: ids)),
            ),
            _MultiSelectField(
              label: 'Idiomas suportados',
              options: options.languages,
              selected: filters.languages,
              onChanged: (ids) => update(filters.copyWith(languages: ids)),
            ),
            _FieldLabel('Ano de lançamento'),
            RangeSlider(
              values: RangeValues(
                filters.yearFrom.toDouble(),
                filters.yearTo.toDouble(),
              ),
              min: catalogMinYear.toDouble(),
              max: maxYear.toDouble(),
              divisions: maxYear - catalogMinYear,
              labels: RangeLabels('${filters.yearFrom}', '${filters.yearTo}'),
              onChanged: (range) => update(
                filters.copyWith(
                  yearFrom: range.start.round(),
                  yearTo: range.end.round(),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('${filters.yearFrom}', style: theme.textTheme.bodySmall),
                Text('${filters.yearTo}', style: theme.textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: viewModel.hasPendingChanges
                  ? () {
                      viewModel.apply();
                      onApplied?.call();
                    }
                  : null,
              child: const Text('Aplicar'),
            ),
            if (viewModel.activeFilterCount > 0 || viewModel.hasPendingChanges)
              TextButton(
                onPressed: () {
                  viewModel.clearFilters();
                  onApplied?.call();
                },
                child: const Text('Limpar filtros'),
              ),
          ],
        );
      },
    );
  }
}

InputDecoration _fieldDecoration(BuildContext context) {
  final colorScheme = Theme.of(context).colorScheme;
  return InputDecoration(
    isDense: true,
    filled: true,
    fillColor: colorScheme.surfaceContainerHighest,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide.none,
    ),
  );
}

class _FieldLabel extends StatelessWidget {
  final String text;

  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Campo que mostra as opções escolhidas e abre uma lista pesquisável.
class _MultiSelectField extends StatelessWidget {
  final String label;
  final List<FilterOption> options;
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  const _MultiSelectField({
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  String get _summary {
    if (selected.isEmpty) return 'Todos';
    final names = [
      for (final option in options)
        if (selected.contains(option.id)) option.name,
    ];
    if (names.length <= 2) return names.join(', ');
    return '${names.take(2).join(', ')} +${names.length - 2}';
  }

  Future<void> _open(BuildContext context) async {
    final result = await showDialog<Set<int>>(
      context: context,
      builder: (context) =>
          _MultiSelectDialog(title: label, options: options, initial: selected),
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final enabled = options.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FieldLabel(label),
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: enabled ? () => _open(context) : null,
          child: InputDecorator(
            decoration: _fieldDecoration(context),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    enabled ? _summary : 'Indisponível',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected.isEmpty || !enabled
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.onSurface,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_drop_down,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MultiSelectDialog extends StatefulWidget {
  final String title;
  final List<FilterOption> options;
  final Set<int> initial;

  const _MultiSelectDialog({
    required this.title,
    required this.options,
    required this.initial,
  });

  @override
  State<_MultiSelectDialog> createState() => _MultiSelectDialogState();
}

class _MultiSelectDialogState extends State<_MultiSelectDialog> {
  late final Set<int> _selected = {...widget.initial};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final visible = widget.options
        .where((o) => o.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 360,
        height: 420,
        child: Column(
          children: [
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Buscar',
                isDense: true,
              ),
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final option = visible[index];
                  return CheckboxListTile(
                    dense: true,
                    value: _selected.contains(option.id),
                    title: Text(option.name),
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (checked) => setState(() {
                      if (checked == true) {
                        _selected.add(option.id);
                      } else {
                        _selected.remove(option.id);
                      }
                    }),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => setState(_selected.clear),
          child: const Text('Limpar'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: const Text('OK'),
        ),
      ],
    );
  }
}
