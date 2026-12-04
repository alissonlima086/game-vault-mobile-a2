import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalog.dart';

/// Dados da comunidade do app para um jogo: contagens e avaliações públicas.
abstract class ICommunityService {
  Future<CommunityStats> getStats(int gameId);

  Future<List<CommunityReview>> getReviews(
    int gameId, {
    int limit = 20,
    int offset = 0,
  });
}

/// Lê as funções `game_community_stats` e `game_public_reviews` do Supabase.
/// Sem cliente ou com erro de rede, devolve resultados vazios.
class SupabaseCommunityService implements ICommunityService {
  final SupabaseClient? _supabaseClient;

  SupabaseCommunityService({SupabaseClient? client}) : _supabaseClient = client;

  SupabaseClient? get _client {
    if (_supabaseClient != null) return _supabaseClient;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<CommunityStats> getStats(int gameId) async {
    final client = _client;
    if (client == null) return const CommunityStats();
    try {
      final data = await client.rpc(
        'game_community_stats',
        params: {'p_game_id': gameId},
      );
      final row = data is List && data.isNotEmpty ? data.first : data;
      if (row is Map) {
        return CommunityStats.fromJson(Map<String, dynamic>.from(row));
      }
    } catch (error) {
      debugPrint('[CommunityService] Estatísticas indisponíveis: $error');
    }
    return const CommunityStats();
  }

  @override
  Future<List<CommunityReview>> getReviews(
    int gameId, {
    int limit = 20,
    int offset = 0,
  }) async {
    final client = _client;
    if (client == null) return const [];
    try {
      final data = await client.rpc(
        'game_public_reviews',
        params: {'p_game_id': gameId, 'p_limit': limit, 'p_offset': offset},
      );
      if (data is List) {
        return data
            .whereType<Map>()
            .map((m) => CommunityReview.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (error) {
      debugPrint('[CommunityService] Avaliações indisponíveis: $error');
    }
    return const [];
  }
}
