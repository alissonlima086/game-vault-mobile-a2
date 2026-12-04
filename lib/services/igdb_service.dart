import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalog.dart';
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
  });

  Future<List<Game>> getGamesByIds(List<int> ids);

  Future<List<Game>> getDiscoverGames({int limit = 12});

  Future<List<Game>> getCatalog({
    required CatalogFilters filters,
    required int maxYear,
    int offset = 0,
    int limit = 24,
  });

  Future<CatalogFilterOptions> getCatalogFilterOptions();

  Future<GameExtras?> getGameExtras(int gameId);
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

  @override
  Future<List<Game>> getCatalog({
    required CatalogFilters filters,
    required int maxYear,
    int offset = 0,
    int limit = 24,
  }) async {
    final data = await _invokeExtended({
      'mode': 'catalog',
      'offset': offset,
      'limit': limit,
      ...filters.toJson(maxYear: maxYear),
    });
    if (data is! List) {
      throw const IgdbException('Resposta inválida ao carregar o catálogo.');
    }
    return _parseGames(data);
  }

  @override
  Future<CatalogFilterOptions> getCatalogFilterOptions() async {
    final data = await _invokeExtended({'mode': 'filter_options'});
    if (data is! Map<String, dynamic>) {
      throw const IgdbException('Resposta inválida ao carregar os filtros.');
    }
    return CatalogFilterOptions.fromJson(data);
  }

  @override
  Future<GameExtras?> getGameExtras(int gameId) async {
    try {
      final data = await _invokeExtended({
        'mode': 'details',
        'game_id': gameId,
      });
      if (data is Map<String, dynamic> && data.isNotEmpty) {
        return GameExtras.fromJson(data);
      }
      return null;
    } on IgdbException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<Object?> _invokeExtended(Map<String, dynamic> body) async {
    final client = _requireClient();
    try {
      final response = await client.functions
          .invoke('igdb-proxy', body: body)
          .timeout(const Duration(seconds: 15));
      if (response.status == 200) return response.data;
      throw IgdbException(
        'Falha na resposta do servidor (HTTP ${response.status}).',
        statusCode: response.status,
      );
    } on TimeoutException catch (error) {
      throw IgdbException(
        'Tempo limite esgotado ao consultar a IGDB. Verifique sua conexão.',
        statusCode: 408,
        originalError: error,
      );
    } on FunctionException catch (error) {
      throw IgdbException(
        'Erro na Edge Function: '
        '${error.details ?? error.reasonPhrase ?? error.status}',
        statusCode: error.status,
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
