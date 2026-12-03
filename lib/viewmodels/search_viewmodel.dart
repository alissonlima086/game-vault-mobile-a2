import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/game.dart';
import '../services/igdb_service.dart';

/// Estados possíveis da tela de pesquisa conforme RF da entrega.
enum SearchState { initial, loading, success, empty, error }

class SearchViewModel extends ChangeNotifier {
  final IIgdbService _igdbService;

  SearchState _state = SearchState.initial;
  List<Game> _results = [];
  String? _errorMessage;
  String _currentQuery = '';
  IgdbSearchFilters _filters = const IgdbSearchFilters();
  IgdbSearchMode _currentSearchMode = IgdbSearchMode.similarity;
  Timer? _debounce;
  int _requestGeneration = 0;
  bool _isRefreshing = false;
  final Map<String, List<Game>> _cache = {};

  SearchViewModel({required IIgdbService service}) : _igdbService = service;

  SearchState get state => _state;
  List<Game> get results => List.unmodifiable(_results);
  String? get errorMessage => _errorMessage;
  String get currentQuery => _currentQuery;
  IgdbSearchFilters get filters => _filters;
  bool get isLoading => _state == SearchState.loading;
  bool get isRefreshing => _isRefreshing;
  bool get isSearching => isLoading || isRefreshing;
  bool get hasResults => _state == SearchState.success && _results.isNotEmpty;
  bool get isFallbackMode => _igdbService.isFallbackMode == true;

  /// Validador síncrono para o campo de formulário.
  String? validateQuery(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Por favor, digite o nome de um jogo.';
    }
    if (value.trim().length < 2) {
      return 'O termo de pesquisa deve ter pelo menos 2 caracteres.';
    }
    if (value.trim().length > 100) {
      return 'O termo de pesquisa é muito longo (máximo 100 caracteres).';
    }
    return null;
  }

  /// Executa a busca na IGDB através do serviço.
  Future<void> search(String query) =>
      _runSearch(query, searchMode: IgdbSearchMode.similarity);

  Future<void> _runSearch(
    String query, {
    required IgdbSearchMode searchMode,
  }) async {
    _debounce?.cancel();
    final validation = validateQuery(query);
    if (validation != null) {
      _errorMessage = validation;
      _state = SearchState.error;
      notifyListeners();
      return;
    }

    final trimmed = query.trim();
    final requestGeneration = ++_requestGeneration;
    _currentQuery = trimmed;
    _currentSearchMode = searchMode;
    final cacheKey =
        '${trimmed.toLowerCase()}|${_filters.cacheKey}|${searchMode.name}';
    final cachedGames = _cache[cacheKey];
    if (cachedGames != null) {
      _results = cachedGames;
      _state = cachedGames.isEmpty ? SearchState.empty : SearchState.success;
      _errorMessage = null;
      _isRefreshing = false;
      notifyListeners();
      return;
    }

    if (_results.isNotEmpty) {
      _isRefreshing = true;
    } else {
      _state = SearchState.loading;
    }
    _errorMessage = null;
    notifyListeners();

    try {
      final games = await _igdbService.searchGames(
        trimmed,
        filters: _filters,
        searchMode: searchMode,
      );
      if (requestGeneration != _requestGeneration) return;
      _results = games;
      _cache[cacheKey] = games;
      if (_cache.length > 20) {
        _cache.remove(_cache.keys.first);
      }
      if (games.isEmpty) {
        _state = SearchState.empty;
      } else {
        _state = SearchState.success;
      }
    } on IgdbException catch (e) {
      if (requestGeneration != _requestGeneration) return;
      _errorMessage = e.message;
      _state = _results.isEmpty ? SearchState.error : SearchState.success;
    } catch (e) {
      if (requestGeneration != _requestGeneration) return;
      _errorMessage = 'Ocorreu um erro inesperado ao pesquisar jogos.';
      _state = _results.isEmpty ? SearchState.error : SearchState.success;
    } finally {
      if (requestGeneration == _requestGeneration) {
        _isRefreshing = false;
        notifyListeners();
      }
    }
  }

  /// Agenda uma busca após uma breve pausa na digitação.
  void searchIncrementally(String query) {
    _debounce?.cancel();
    ++_requestGeneration;
    final trimmed = query.trim();
    if (trimmed.length < 3) {
      _isRefreshing = false;
      _errorMessage = null;
      _results = [];
      _currentQuery = '';
      _state = SearchState.initial;
      notifyListeners();
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 400), () {
      _runSearch(trimmed, searchMode: IgdbSearchMode.similarity);
    });
  }

  Future<void> updateFilters(IgdbSearchFilters filters) async {
    if (_filters == filters) return;
    _filters = filters;
    notifyListeners();
    if (_currentQuery.length >= 2) {
      await _runSearch(_currentQuery, searchMode: _currentSearchMode);
    }
  }

  /// Limpa a pesquisa e retorna ao estado inicial.
  void clear() {
    _debounce?.cancel();
    ++_requestGeneration;
    _isRefreshing = false;
    _state = SearchState.initial;
    _results = [];
    _errorMessage = null;
    _currentQuery = '';
    _currentSearchMode = IgdbSearchMode.similarity;
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
