import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/game.dart';
import '../services/personalized_recommendations_service.dart';

class PersonalizedRecommendationsViewModel extends ChangeNotifier {
  final IPersonalizedRecommendationsService service;
  final Random _random;

  static const int _displayLimit = 12;
  static const int _candidatePoolLimit = 50;

  List<Game> _games = const [];
  bool _isLoading = false;
  String? _errorMessage;
  String? _contextKey;
  int _requestGeneration = 0;

  PersonalizedRecommendationsViewModel({required this.service, Random? random})
    : _random = random ?? Random();

  List<Game> get games => List.unmodifiable(_games);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> sync({
    required String? userId,
    required int favoriteCount,
    required String librarySignature,
  }) async {
    final contextKey = userId != null && favoriteCount > 0
        ? '$userId:$librarySignature'
        : null;
    if (_contextKey == contextKey) return;
    _contextKey = contextKey;

    if (contextKey == null) {
      ++_requestGeneration;
      _games = const [];
      _errorMessage = null;
      _isLoading = false;
      notifyListeners();
      return;
    }

    await load();
  }

  Future<void> load() async {
    if (_contextKey == null || _isLoading) return;
    final generation = ++_requestGeneration;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final games = await service.getRecommendations(
        limit: _candidatePoolLimit,
      );
      if (generation != _requestGeneration) return;
      _games = _randomSelection(games);
    } catch (error) {
      if (generation != _requestGeneration) return;
      _errorMessage = 'Não foi possível carregar suas recomendações agora.';
      debugPrint('[RecommendationsViewModel] Falha ao carregar: $error');
    } finally {
      if (generation == _requestGeneration) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Relê somente o cache persistido e cria uma nova seleção aleatória.
  /// O recálculo via IGDB acontece no repositório quando a biblioteca muda.
  Future<void> refresh() => load();

  List<Game> _randomSelection(List<Game> games) {
    final shuffled = List<Game>.of(games)..shuffle(_random);
    return shuffled.take(_displayLimit).toList(growable: false);
  }
}
