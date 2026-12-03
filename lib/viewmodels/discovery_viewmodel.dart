import 'package:flutter/foundation.dart';

import '../models/game.dart';
import '../services/igdb_service.dart';

class DiscoveryViewModel extends ChangeNotifier {
  final IIgdbService service;

  List<Game> _games = const [];
  bool _isLoading = false;
  String? _errorMessage;

  DiscoveryViewModel({required this.service}) {
    refresh();
  }

  List<Game> get games => List.unmodifiable(_games);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> refresh() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _games = await service.getDiscoverGames();
    } catch (_) {
      _errorMessage = 'Não foi possível carregar sugestões agora.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
