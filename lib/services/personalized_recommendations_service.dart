import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/game.dart';

abstract class IPersonalizedRecommendationsService {
  Future<List<Game>> getRecommendations({int limit = 12});
}

class PersonalizedRecommendationsService
    implements IPersonalizedRecommendationsService {
  final SupabaseClient? _supabaseClient;

  PersonalizedRecommendationsService({SupabaseClient? client})
    : _supabaseClient = client;

  SupabaseClient? get _client {
    if (_supabaseClient != null) return _supabaseClient;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Game>> getRecommendations({int limit = 12}) async {
    final client = _client;
    if (client == null || client.auth.currentUser == null) return const [];

    final List<dynamic> response = await client
        .from('user_recommendations')
        .select('score,generated_at,game:games(id,name,cover_url,raw_data)')
        .order('score', ascending: false)
        .order('generated_at', ascending: false)
        .limit(limit.clamp(1, 50));

    return response.map(_gameFromRecommendation).whereType<Game>().toList();
  }

  Game? _gameFromRecommendation(dynamic row) {
    if (row is! Map || row['game'] == null) return null;
    dynamic relation = row['game'];
    if (relation is List) {
      if (relation.isEmpty) return null;
      relation = relation.first;
    }
    if (relation is! Map) return null;

    final gameMap = Map<String, dynamic>.from(relation);
    final rawData = gameMap['raw_data'];
    if (rawData is Map) {
      final game = Game.fromJson(Map<String, dynamic>.from(rawData));
      return _hasCover(game) ? game : null;
    }
    final game = Game.fromJson(gameMap);
    return _hasCover(game) ? game : null;
  }

  bool _hasCover(Game game) => game.coverUrl?.trim().isNotEmpty == true;
}
