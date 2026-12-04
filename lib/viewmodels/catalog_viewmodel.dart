import 'package:flutter/foundation.dart';

import '../models/catalog.dart';
import '../models/game.dart';
import '../services/igdb_service.dart';

enum CatalogState { loading, ready, empty, error }

/// Estado da tela de catálogo: filtros, páginas carregadas e erros.
class CatalogViewModel extends ChangeNotifier {
  static const int pageSize = 24;

  final IIgdbService _service;
  final int maxYear;

  CatalogFilters _filters;
  CatalogFilters _applied;
  CatalogFilterOptions _options = const CatalogFilterOptions();
  List<Game> _games = [];
  CatalogState _state = CatalogState.loading;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _errorMessage;
  bool _started = false;
  bool _disposed = false;

  /// Incrementa a cada nova consulta, para descartar respostas atrasadas.
  int _generation = 0;

  CatalogViewModel({required IIgdbService service, int? currentYear})
    : _service = service,
      maxYear = currentYear ?? DateTime.now().year,
      _filters = CatalogFilters.initial(
        maxYear: currentYear ?? DateTime.now().year,
      ),
      _applied = CatalogFilters.initial(
        maxYear: currentYear ?? DateTime.now().year,
      );

  /// Filtros em edição (ainda não aplicados).
  CatalogFilters get filters => _filters;
  CatalogFilterOptions get options => _options;
  List<Game> get games => List.unmodifiable(_games);
  CatalogState get state => _state;
  bool get isLoadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  String? get errorMessage => _errorMessage;
  bool get isFallbackMode => _service.isFallbackMode;

  /// Há mudanças nos filtros que ainda não foram aplicadas.
  bool get hasPendingChanges => _filters.cacheKey != _applied.cacheKey;

  int get activeFilterCount => _applied.activeCount(maxYear: maxYear);

  /// Primeira carga: opções dos filtros e primeira página. Idempotente.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    await Future.wait([_loadOptions(), _loadFirstPage()]);
  }

  Future<void> _loadOptions() async {
    final options = await _service.getCatalogFilterOptions();
    if (_disposed) return;
    _options = options;
    notifyListeners();
  }

  void updateFilters(CatalogFilters filters) {
    _filters = filters;
    notifyListeners();
  }

  /// Ordenar não precisa do botão Aplicar: vale na hora.
  Future<void> setSort(CatalogSort sort) {
    _filters = _filters.copyWith(sort: sort);
    return apply();
  }

  Future<void> apply() {
    _applied = _filters;
    return _loadFirstPage();
  }

  Future<void> clearFilters() {
    _filters = CatalogFilters.initial(maxYear: maxYear)
        .copyWith(sort: _filters.sort);
    return apply();
  }

  Future<void> retry() => _loadFirstPage();

  Future<void> _loadFirstPage() async {
    final generation = ++_generation;
    _state = CatalogState.loading;
    _errorMessage = null;
    _loadingMore = false;
    notifyListeners();

    try {
      final page = await _service.getCatalog(
        filters: _applied,
        maxYear: maxYear,
        limit: pageSize,
      );
      if (_disposed || generation != _generation) return;
      _games = page;
      _hasMore = page.length >= pageSize;
      _state = page.isEmpty ? CatalogState.empty : CatalogState.ready;
    } catch (error) {
      if (_disposed || generation != _generation) return;
      _games = [];
      _hasMore = false;
      _errorMessage = error is IgdbException
          ? error.message
          : 'Não foi possível carregar o catálogo.';
      _state = CatalogState.error;
    }
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore || _state != CatalogState.ready) return;
    final generation = _generation;
    _loadingMore = true;
    notifyListeners();

    try {
      final page = await _service.getCatalog(
        filters: _applied,
        maxYear: maxYear,
        offset: _games.length,
        limit: pageSize,
      );
      if (_disposed || generation != _generation) return;
      final knownIds = _games.map((g) => g.id).toSet();
      _games = [..._games, ...page.where((g) => !knownIds.contains(g.id))];
      _hasMore = page.length >= pageSize;
    } catch (_) {
      if (_disposed || generation != _generation) return;
      _hasMore = false;
    }
    _loadingMore = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
