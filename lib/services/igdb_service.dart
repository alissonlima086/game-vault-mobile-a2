import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/game.dart';

/// Exception para erros de consulta.
class IgdbException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic originalError;

  const IgdbException(this.message, {this.statusCode, this.originalError});

  @override
  String toString() => message;
}

enum IgdbContentType { all, main, additional }

enum IgdbReleasePeriod { all, released, upcoming }

/// Estratégia usada pela IGDB para localizar o texto informado.
enum IgdbSearchMode {
  /// Busca por similaridade da própria IGDB.
  similarity,

  /// Combina prefixo literal com a similaridade da IGDB.
  prefix,
}

class IgdbSearchFilters {
  final IgdbContentType contentType;
  final IgdbReleasePeriod releasePeriod;

  const IgdbSearchFilters({
    this.contentType = IgdbContentType.all,
    this.releasePeriod = IgdbReleasePeriod.all,
  });

  bool get isDefault =>
      contentType == IgdbContentType.all &&
      releasePeriod == IgdbReleasePeriod.all;

  String get cacheKey => '${contentType.name}:${releasePeriod.name}';

  Map<String, dynamic> toJson() => {
    'content_type': contentType.name,
    'release_period': releasePeriod.name,
  };

  @override
  bool operator ==(Object other) =>
      other is IgdbSearchFilters &&
      contentType == other.contentType &&
      releasePeriod == other.releasePeriod;

  @override
  int get hashCode => Object.hash(contentType, releasePeriod);
}

abstract class IIgdbService {
  Future<List<Game>> searchGames(
    String query, {
    int limit = 20,
    IgdbSearchFilters filters = const IgdbSearchFilters(),
    IgdbSearchMode searchMode = IgdbSearchMode.similarity,
  });

  Future<List<Game>> getGamesByIds(List<int> ids);

  Future<List<Game>> getDiscoverGames({int limit = 12});
}

/// Acesso à IGDB exclusivamente pela Supabase Edge Function `igdb-proxy`.
class IgdbService implements IIgdbService {
  final SupabaseClient? _supabaseClient;

  IgdbService({SupabaseClient? client}) : _supabaseClient = client;

  SupabaseClient? get _client {
    if (_supabaseClient != null) return _supabaseClient;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  SupabaseClient _requireClient() {
    final client = _client;
    if (client != null) return client;
    throw const IgdbException(
      'Cliente Supabase não inicializado. Configure SUPABASE_URL e '
      'SUPABASE_PUBLISHABLE_KEY.',
    );
  }

  @override
  Future<List<Game>> searchGames(
    String query, {
    int limit = 20,
    IgdbSearchFilters filters = const IgdbSearchFilters(),
    IgdbSearchMode searchMode = IgdbSearchMode.similarity,
  }) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.length < 2) {
      throw const IgdbException(
        'O termo de pesquisa deve ter pelo menos 2 caracteres.',
      );
    }

    final client = _requireClient();
    try {
      final response = await client.functions
          .invoke(
            'igdb-proxy',
            body: {
              'query': trimmedQuery,
              'limit': limit,
              'filters': filters.toJson(),
              'search_mode': searchMode.name,
            },
          )
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () => throw const IgdbException(
              'Tempo limite esgotado ao consultar a IGDB. Verifique sua conexão.',
              statusCode: 408,
            ),
          );

      if (response.status == 200 && response.data != null) {
        return _parseGames(response.data);
      }

      if (response.status == 400) {
        final message = response.data is Map && response.data['error'] != null
            ? response.data['error'].toString()
            : 'Parâmetro de busca inválido.';
        throw IgdbException(message, statusCode: 400);
      }

      throw IgdbException(
        'Falha na resposta do servidor (HTTP ${response.status}).',
        statusCode: response.status,
      );
    } on FunctionException catch (error) {
      throw IgdbException(
        'Erro na Edge Function: '
        '${error.details ?? error.reasonPhrase ?? error.status}',
        statusCode: error.status,
        originalError: error,
      );
    } on IgdbException {
      rethrow;
    } catch (error) {
      throw IgdbException(
        'Falha na comunicação com o serviço: $error',
        originalError: error,
      );
    }
  }

  @override
  Future<List<Game>> getGamesByIds(List<int> ids) async {
    if (ids.isEmpty) return [];

    final client = _requireClient();
    try {
      final response = await client.functions
          .invoke('igdb-proxy', body: {'ids': ids})
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () => throw const IgdbException(
              'Tempo limite esgotado ao buscar recomendações da IGDB.',
              statusCode: 408,
            ),
          );

      if (response.status == 200 && response.data != null) {
        return _parseGames(response.data);
      }

      throw IgdbException(
        'Falha ao carregar jogos recomendados (HTTP ${response.status}).',
        statusCode: response.status,
      );
    } on FunctionException catch (error) {
      throw IgdbException(
        'Erro ao consultar recomendações: '
        '${error.details ?? error.reasonPhrase ?? error.status}',
        statusCode: error.status,
        originalError: error,
      );
    } on IgdbException {
      rethrow;
    } catch (error) {
      throw IgdbException(
        'Erro ao consultar recomendações: $error',
        originalError: error,
      );
    }
  }

  @override
  Future<List<Game>> getDiscoverGames({int limit = 12}) async {
    final safeLimit = limit.clamp(1, 30);
    final client = _requireClient();

    try {
      final response = await client.functions
          .invoke('igdb-proxy', body: {'mode': 'discover', 'limit': safeLimit})
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () => throw const IgdbException(
              'Tempo limite esgotado ao descobrir jogos.',
              statusCode: 408,
            ),
          );

      if (response.status == 200 && response.data != null) {
        return _parseGames(response.data);
      }

      throw IgdbException(
        'Falha ao descobrir jogos (HTTP ${response.status}).',
        statusCode: response.status,
      );
    } on FunctionException catch (error) {
      throw IgdbException(
        'Erro ao descobrir jogos: '
        '${error.details ?? error.reasonPhrase ?? error.status}',
        statusCode: error.status,
        originalError: error,
      );
    } on IgdbException {
      rethrow;
    } catch (error) {
      throw IgdbException(
        'Erro ao descobrir jogos: $error',
        originalError: error,
      );
    }
  }

  List<Game> _parseGames(dynamic data) {
    final rawGames = data is Map && data['games'] is List
        ? data['games'] as List
        : data is List
        ? data
        : const [];

    return rawGames
        .whereType<Map<String, dynamic>>()
        .map(Game.fromJson)
        .toList();
  }
}
