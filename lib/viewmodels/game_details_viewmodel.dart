import 'package:flutter/foundation.dart';

import '../models/catalog.dart';
import '../models/game.dart';
import '../repositories/game_repository.dart';
import '../services/community_service.dart';
import '../services/igdb_service.dart';

class GameDetailsViewModel extends ChangeNotifier {
  final Game game;
  final IGameRepository repository;
  final IIgdbService? igdbService;
  final ICommunityService? communityService;
  final bool Function()? isAuthenticatedCheck;

  LibraryEntry? _entry;
  GameStatus _selectedStatus = GameStatus.wishlist;
  int? _selectedRating;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _feedbackMessage;

  List<Game> _similarGames = [];
  bool _loadingSimilar = false;

  GameExtras? _extras;
  bool _loadingExtras = false;
  List<Game> _seriesGames = [];
  CommunityStats _communityStats = const CommunityStats();
  List<CommunityReview> _reviews = [];
  bool _loadingCommunity = false;
  bool _disposed = false;

  GameDetailsViewModel({
    required this.game,
    required IGameRepository repo,
    this.igdbService,
    this.communityService,
    this.isAuthenticatedCheck,
  }) : repository = repo {
    _loadStatus();
    _loadSimilarGames();
    _loadExtras();
    _loadCommunity();
  }

  LibraryEntry? get entry => _entry;
  bool get isInLibrary => _entry != null;
  bool get isFavorite => _entry?.isFavorite ?? false;
  bool get isPublic => _entry?.isPublic ?? false;
  GameStatus get selectedStatus => _selectedStatus;
  int? get selectedRating => _selectedRating;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get feedbackMessage => _feedbackMessage;
  List<Game> get similarGames => _similarGames;
  bool get loadingSimilar => _loadingSimilar;
  GameExtras? get extras => _extras;
  bool get loadingExtras => _loadingExtras;
  List<Game> get seriesGames => _seriesGames;
  CommunityStats get communityStats => _communityStats;
  List<CommunityReview> get reviews => _reviews;
  bool get loadingCommunity => _loadingCommunity;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  Future<void> _loadExtras() async {
    final service = igdbService;
    if (service == null) return;

    _loadingExtras = true;
    notifyListeners();
    try {
      _extras = await service.getGameExtras(game.id);
      final seriesIds = _extras?.series?.gameIds ?? const <int>[];
      if (seriesIds.isNotEmpty) {
        _seriesGames = await service.getGamesByIds(seriesIds.take(12).toList());
      }
    } catch (e) {
      debugPrint('[GameDetailsViewModel] Erro ao carregar detalhes extras: $e');
    } finally {
      _loadingExtras = false;
      notifyListeners();
    }
  }

  /// Carrega (ou recarrega) estatísticas e avaliações públicas da comunidade.
  Future<void> _loadCommunity() async {
    final service = communityService;
    if (service == null) return;

    _loadingCommunity = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        service.getStats(game.id),
        service.getReviews(game.id),
      ]);
      _communityStats = results[0] as CommunityStats;
      _reviews = results[1] as List<CommunityReview>;
    } catch (e) {
      debugPrint('[GameDetailsViewModel] Erro ao carregar comunidade: $e');
    } finally {
      _loadingCommunity = false;
      notifyListeners();
    }
  }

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
    bool? isPublic,
  }) async {
    if (isAuthenticatedCheck != null && !isAuthenticatedCheck!()) {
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
      await repository.saveGame(
        game,
        _selectedStatus,
        notes: notes,
        userRating: ratingToSave,
        isFavorite: isFavorite ?? this.isFavorite,
        isPublic: isPublic ?? this.isPublic,
      );
      _entry = await repository.getGameById(game.id);
      _selectedRating = _entry?.userRating ?? ratingToSave;
      _feedbackMessage = wasInLibrary
          ? 'Avaliação de ${game.name} atualizada com sucesso!'
          : '${game.name} adicionado à sua biblioteca!';
      _loadCommunity();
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
    if (isAuthenticatedCheck != null && !isAuthenticatedCheck!()) {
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
      _loadCommunity();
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
