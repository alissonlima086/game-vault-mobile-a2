import 'package:flutter/foundation.dart';

import '../models/game.dart';
import '../repositories/game_repository.dart';
import '../services/igdb_service.dart';

class GameDetailsViewModel extends ChangeNotifier {
  final Game game;
  final IGameRepository repository;
  final IIgdbService? igdbService;
  final bool Function() isAuthenticatedCheck;

  LibraryEntry? _entry;
  GameStatus _selectedStatus = GameStatus.wishlist;
  int? _selectedRating;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _feedbackMessage;

  List<Game> _similarGames = [];
  bool _loadingSimilar = false;

  GameDetailsViewModel({
    required this.game,
    required IGameRepository repo,
    required this.isAuthenticatedCheck,
    this.igdbService,
  }) : repository = repo {
    _loadStatus();
    _loadSimilarGames();
  }

  LibraryEntry? get entry => _entry;
  bool get isInLibrary => _entry != null;
  bool get isFavorite => _entry?.isFavorite ?? false;
  GameStatus get selectedStatus => _selectedStatus;
  int? get selectedRating => _selectedRating;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get feedbackMessage => _feedbackMessage;
  List<Game> get similarGames => _similarGames;
  bool get loadingSimilar => _loadingSimilar;

  Future<void> _loadStatus() async {
    _isLoading = true;
    notifyListeners();

    try {
      _entry = await repository.getGameById(game.id);
      if (_entry != null) {
        _selectedStatus = _entry!.status;
        _selectedRating = _entry!.userRating;
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadSimilarGames() async {
    if (igdbService == null || game.similarGames.isEmpty) return;

    _loadingSimilar = true;
    notifyListeners();

    try {
      final results = await igdbService!.getGamesByIds(game.similarGames);
      _similarGames = results;
    } catch (e) {
      debugPrint(
        '[GameDetailsViewModel] Erro ao carregar jogos recomendados: $e',
      );
    } finally {
      _loadingSimilar = false;
      notifyListeners();
    }
  }

  void setSelectedStatus(GameStatus status) {
    _selectedStatus = status;
    notifyListeners();
  }

  void setSelectedRating(int? rating) {
    if (rating != null && (rating < 1 || rating > 10)) {
      throw ArgumentError.value(
        rating,
        'rating',
        'A avaliação deve estar entre 1 e 10.',
      );
    }
    _selectedRating = rating;
    notifyListeners();
  }

  /// Salva ou atualiza o status do jogo na biblioteca.
  Future<bool> saveToLibrary({
    String? notes,
    int? rating,
    bool? isFavorite,
  }) async {
    if (!isAuthenticatedCheck()) {
      _feedbackMessage =
          'Você precisa estar logado para adicionar jogos à sua biblioteca.';
      notifyListeners();
      return false;
    }

    _isSaving = true;
    _feedbackMessage = null;
    notifyListeners();

    final wasInLibrary = isInLibrary;

    try {
      final ratingToSave = rating ?? _selectedRating;
      final favoriteToSave = isFavorite ?? this.isFavorite;
      await repository.saveGame(
        game,
        _selectedStatus,
        notes: notes,
        userRating: ratingToSave,
        isFavorite: favoriteToSave,
      );
      final now = DateTime.now().toUtc();
      final previousEntry = _entry;
      _entry = LibraryEntry(
        id: previousEntry?.id,
        userId: previousEntry?.userId,
        game: game,
        status: _selectedStatus,
        addedAt: previousEntry?.addedAt ?? now,
        updatedAt: now,
        notes: notes,
        userRating: ratingToSave,
        isFavorite: favoriteToSave,
      );
      _selectedRating = ratingToSave;
      _feedbackMessage = wasInLibrary
          ? 'Log de ${game.name} atualizado com sucesso!'
          : 'Log de ${game.name} criado com sucesso!';
      return true;
    } catch (e) {
      _feedbackMessage = 'Erro ao salvar jogo na biblioteca.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Remove o jogo da biblioteca.
  Future<bool> removeFromLibrary() async {
    if (!isAuthenticatedCheck()) {
      _feedbackMessage =
          'Você precisa estar logado para gerenciar sua biblioteca.';
      notifyListeners();
      return false;
    }
    if (!isInLibrary) return false;

    _isSaving = true;
    notifyListeners();

    try {
      await repository.removeGame(game.id);
      _entry = null;
      _selectedRating = null;
      _selectedStatus = GameStatus.wishlist;
      _feedbackMessage = '${game.name} foi removido da sua biblioteca.';
      return true;
    } catch (e) {
      _feedbackMessage = 'Erro ao remover jogo da biblioteca.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
