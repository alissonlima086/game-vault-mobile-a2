import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/game.dart';
import '../repositories/game_repository.dart';

class LibraryViewModel extends ChangeNotifier {
  final IGameRepository _repository;
  StreamSubscription? _subscription;

  List<LibraryEntry> _entries = [];
  GameStatus? _selectedFilter;
  bool _favoritesOnly = false;
  String? _currentUserId;
  bool _isLoading = false;

  LibraryViewModel({required IGameRepository repo}) : _repository = repo {
    _init();
  }

  List<LibraryEntry> get allEntries => List.unmodifiable(_entries);
  GameStatus? get selectedFilter => _selectedFilter;
  bool get favoritesOnly => _favoritesOnly;
  String? get currentUserId => _currentUserId;
  bool get isLoading => _isLoading;
  int get totalCount => _entries.length;

  /// Retorna até 4 jogos adicionados recentemente à biblioteca ordenados por data decrescente.
  List<LibraryEntry> get recentEntries {
    final list = List<LibraryEntry>.from(_entries);
    list.sort((a, b) {
      final aDate = a.updatedAt ?? a.addedAt;
      final bDate = b.updatedAt ?? b.addedAt;
      return bDate.compareTo(aDate);
    });
    return list.take(4).toList();
  }

  /// Retorna as entradas filtradas conforme o status selecionado.
  List<LibraryEntry> get filteredEntries {
    return _entries.where((entry) {
      final matchesStatus =
          _selectedFilter == null || entry.status == _selectedFilter;
      final matchesFavorite = !_favoritesOnly || entry.isFavorite;
      return matchesStatus && matchesFavorite;
    }).toList();
  }

  int get favoriteCount => _entries.where((entry) => entry.isFavorite).length;

  int countForStatus(GameStatus status) {
    return _entries.where((e) => e.status == status).length;
  }

  void _init() {
    loadLibrary();
    _subscription = _repository.libraryChanges.listen((updatedEntries) {
      _entries = updatedEntries;
      notifyListeners();
    });
  }

  Future<void> loadLibrary() async {
    _isLoading = true;
    notifyListeners();

    try {
      _entries = await _repository.getLibraryGames();
    } catch (error) {
      debugPrint(
        '[LibraryViewModel] Não foi possível recarregar a biblioteca: $error',
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setFilter(GameStatus? filter) {
    _selectedFilter = filter;
    notifyListeners();
  }

  void setFavoritesOnly(bool value) {
    _favoritesOnly = value;
    notifyListeners();
  }

  void clearFilters() {
    _selectedFilter = null;
    _favoritesOnly = false;
    notifyListeners();
  }

  void updateCurrentUser(String? userId, {bool reload = true}) {
    final changed = _currentUserId != userId;
    _currentUserId = userId;
    notifyListeners();
    if (changed && reload) {
      loadLibrary();
    }
  }

  Future<void> updateGameStatus(int gameId, GameStatus newStatus) async {
    await _repository.updateGameStatus(gameId, newStatus);
  }

  Future<void> removeGame(int gameId) async {
    await _repository.removeGame(gameId);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
