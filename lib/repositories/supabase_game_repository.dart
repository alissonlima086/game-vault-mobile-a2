import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/game.dart';
import 'game_repository.dart';

/// Implementação do repositório de jogos com persistência em nuvem via Supabase PostgreSQL
class SupabaseGameRepository implements IGameRepository {
  final SupabaseClient? _supabaseClient;
  final StreamController<List<LibraryEntry>> _changeController =
      StreamController<List<LibraryEntry>>.broadcast();

  RealtimeChannel? _realtimeChannel;
  StreamSubscription? _authSubscription;
  List<LibraryEntry> _lastKnownCloudEntries = const [];
  bool _hasCloudSnapshot = false;
  final Map<int, DateTime> _pendingLocalRealtimeEvents = {};

  SupabaseGameRepository({SupabaseClient? client}) : _supabaseClient = client {
    _init();
  }

  SupabaseClient? get _client {
    if (_supabaseClient != null) return _supabaseClient;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  void _init() {
    // Reage automaticamente quando a sessão é restaurada ou alterada
    final client = _client;
    if (client != null) {
      try {
        _authSubscription = client.auth.onAuthStateChange.listen(
          (data) async {
            final session = data.session;
            debugPrint(
              '[SupabaseGameRepository] Sessão de autenticação atualizada (${data.event}).',
            );
            if (session != null) {
              try {
                final games = await getLibraryGames();
                if (!_changeController.isClosed) {
                  _changeController.add(games);
                }
              } catch (error) {
                debugPrint(
                  '[SupabaseGameRepository] Falha ao recarregar biblioteca após autenticação: $error',
                );
              }
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            debugPrint(
              '[SupabaseGameRepository] Erro na stream de autenticação: $error',
            );
          },
        );
      } catch (e) {
        debugPrint(
          '[SupabaseGameRepository] Erro ao assinar onAuthStateChange: $e',
        );
      }
    }

    _setupRealtimeSubscription();
  }

  void _setupRealtimeSubscription() {
    final client = _client;
    if (client == null) return;

    try {
      _realtimeChannel = client
          .channel('public:library_entries')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'library_entries',
            callback: (payload) async {
              final changedRow = payload.newRecord.isNotEmpty
                  ? payload.newRecord
                  : payload.oldRecord;
              final changedGameId = changedRow['game_id'] as int?;
              final changedUserId = changedRow['user_id']?.toString();
              final localWriteAt = changedGameId == null
                  ? null
                  : _pendingLocalRealtimeEvents.remove(changedGameId);
              final isRecentLocalWrite =
                  changedUserId == _client?.auth.currentUser?.id &&
                  localWriteAt != null &&
                  DateTime.now().difference(localWriteAt) <
                      const Duration(seconds: 10);
              if (isRecentLocalWrite) {
                debugPrint(
                  '[SupabaseGameRepository] Evento Realtime local já aplicado em memória.',
                );
                return;
              }
              debugPrint(
                '[SupabaseGameRepository] Mudança remota detectada via Realtime: ${payload.eventType}',
              );
              try {
                final games = await getLibraryGames();
                _changeController.add(games);
              } catch (error) {
                debugPrint(
                  '[SupabaseGameRepository] Falha ao aplicar atualização Realtime: $error',
                );
              }
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint(
        '[SupabaseGameRepository] Não foi possível assinar canal Realtime: $e',
      );
    }
  }

  @override
  Stream<List<LibraryEntry>> get libraryChanges => _changeController.stream;

  @override
  Future<List<LibraryEntry>> getLibraryGames() async {
    final client = _client;
    final currentUser = client?.auth.currentUser;

    if (client != null && currentUser != null) {
      try {
        final List<dynamic> response = await client
            .from('library_entries')
            .select('*, game:games(*)')
            .eq('user_id', currentUser.id)
            .order('updated_at', ascending: false);

        final entries = response
            .whereType<Map<String, dynamic>>()
            .map(LibraryEntry.fromSupabaseJson)
            .toList();

        _lastKnownCloudEntries = entries;
        _hasCloudSnapshot = true;
        return entries;
      } on PostgrestException catch (e) {
        debugPrint(
          '[SupabaseGameRepository] Consulta ao banco falhou: ${e.message} '
          '(Código: ${e.code}). Preservando último estado da nuvem.',
        );
        if (_hasCloudSnapshot) return List.of(_lastKnownCloudEntries);
        rethrow;
      } catch (e) {
        debugPrint('[SupabaseGameRepository] Erro ao carregar da nuvem: $e');
        if (_hasCloudSnapshot) return List.of(_lastKnownCloudEntries);
        rethrow;
      }
    }

    return const [];
  }

  @override
  Future<LibraryEntry?> getGameById(int gameId) async {
    final client = _client;
    final currentUser = client?.auth.currentUser;

    if (client != null && currentUser != null) {
      try {
        final response = await client
            .from('library_entries')
            .select('*, game:games(*)')
            .eq('user_id', currentUser.id)
            .eq('game_id', gameId)
            .maybeSingle();

        if (response != null) {
          return LibraryEntry.fromSupabaseJson(response);
        }
      } catch (e) {
        debugPrint(
          '[SupabaseGameRepository] Erro ao buscar jogo $gameId na nuvem: $e',
        );
        for (final entry in _lastKnownCloudEntries) {
          if (entry.game.id == gameId) return entry;
        }
        rethrow;
      }
    }

    return null;
  }

  @override
  Future<void> saveGame(
    Game game,
    GameStatus status, {
    String? notes,
    int? userRating,
    bool isFavorite = false,
    bool isPublic = false,
  }) async {
    final client = _client;
    final currentUser = client?.auth.currentUser;

    if (client != null && currentUser != null) {
      try {
        final previousEntry = _lastKnownCloudEntries
            .where((entry) => entry.game.id == game.id)
            .firstOrNull;
        final hadFavorite = _lastKnownCloudEntries.any(
          (entry) => entry.isFavorite,
        );
        final shouldRefreshRecommendations = previousEntry == null
            ? isFavorite || hadFavorite
            : previousEntry.isFavorite != isFavorite;
        final updatedAt = DateTime.now().toUtc();

        // 1. Salva/atualiza o catálogo de jogos compartilhado na tabela 'games'
        await client
            .from('games')
            .upsert(game.toGamesTableJson(), onConflict: 'id');

        // 2. Salva a entrada na biblioteca pessoal do usuário
        final payload = {
          'user_id': currentUser.id,
          'game_id': game.id,
          'status': status.name,
          'notes': notes,
          'user_rating': userRating,
          'is_favorite': isFavorite,
          'is_public': isPublic,
          'updated_at': updatedAt.toIso8601String(),
        };

        final canApplyLocally = _hasCloudSnapshot;
        if (canApplyLocally) {
          _pendingLocalRealtimeEvents[game.id] = DateTime.now();
        }
        try {
          await client
              .from('library_entries')
              .upsert(payload, onConflict: 'user_id,game_id');
        } catch (_) {
          _pendingLocalRealtimeEvents.remove(game.id);
          rethrow;
        }

        debugPrint(
          '[SupabaseGameRepository] Jogo ${game.name} sincronizado na nuvem com sucesso.',
        );

        if (canApplyLocally) {
          final updatedEntry = LibraryEntry(
            id: previousEntry?.id,
            userId: currentUser.id,
            game: game,
            status: status,
            addedAt: previousEntry?.addedAt ?? updatedAt,
            updatedAt: updatedAt,
            notes: notes,
            userRating: userRating,
            isFavorite: isFavorite,
            isPublic: isPublic,
          );
          final updatedEntries =
              _lastKnownCloudEntries
                  .where((entry) => entry.game.id != game.id)
                  .toList()
                ..add(updatedEntry)
                ..sort((a, b) {
                  final aDate = a.updatedAt ?? a.addedAt;
                  final bDate = b.updatedAt ?? b.addedAt;
                  return bDate.compareTo(aDate);
                });
          _lastKnownCloudEntries = updatedEntries;
          _changeController.add(List.unmodifiable(updatedEntries));
        } else {
          unawaited(_reloadLibraryInBackground());
        }

        if (shouldRefreshRecommendations) {
          unawaited(_refreshPersonalizedRecommendations(client));
        }
        return;
      } on PostgrestException catch (e) {
        debugPrint(
          '[SupabaseGameRepository] Erro de persistência no Supabase: ${e.message} '
          '(Código: ${e.code}).',
        );
        rethrow;
      } catch (e) {
        debugPrint('[SupabaseGameRepository] Erro na requisição Supabase: $e');
        rethrow;
      }
    }

    throw StateError(
      'Autenticação obrigatória para salvar jogos na biblioteca.',
    );
  }

  @override
  Future<void> updateGameStatus(int gameId, GameStatus status) async {
    final client = _client;
    final currentUser = client?.auth.currentUser;

    if (client != null && currentUser != null) {
      try {
        await client
            .from('library_entries')
            .update({
              'status': status.name,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('game_id', gameId)
            .eq('user_id', currentUser.id);

        final updatedList = await getLibraryGames();
        _changeController.add(updatedList);
        return;
      } catch (e) {
        debugPrint(
          '[SupabaseGameRepository] Erro ao atualizar status na nuvem: $e',
        );
        rethrow;
      }
    }

    throw StateError(
      'Autenticação obrigatória para atualizar jogos da biblioteca.',
    );
  }

  @override
  Future<void> removeGame(int gameId) async {
    final client = _client;
    final currentUser = client?.auth.currentUser;

    if (client != null && currentUser != null) {
      try {
        await client
            .from('library_entries')
            .delete()
            .eq('game_id', gameId)
            .eq('user_id', currentUser.id);

        await _refreshPersonalizedRecommendations(client);

        final updatedList = await getLibraryGames();
        _changeController.add(updatedList);
        return;
      } catch (e) {
        debugPrint('[SupabaseGameRepository] Erro ao remover da nuvem: $e');
        rethrow;
      }
    }

    throw StateError(
      'Autenticação obrigatória para remover jogos da biblioteca.',
    );
  }

  Future<void> _refreshPersonalizedRecommendations(
    SupabaseClient client,
  ) async {
    try {
      final response = await client.functions.invoke(
        'refresh-user-recommendations',
        body: const {},
      );
      if (response.status < 200 || response.status >= 300) {
        debugPrint(
          '[SupabaseGameRepository] Atualização de recomendações retornou HTTP ${response.status}.',
        );
      }
    } catch (error) {
      // A biblioteca deve continuar sendo salva mesmo se a recomendação falhar.
      debugPrint(
        '[SupabaseGameRepository] Recomendações serão mantidas no último estado: $error',
      );
    }
  }

  Future<void> _reloadLibraryInBackground() async {
    try {
      final updatedList = await getLibraryGames();
      if (!_changeController.isClosed) {
        _changeController.add(updatedList);
      }
    } catch (error) {
      debugPrint(
        '[SupabaseGameRepository] Não foi possível reconciliar a biblioteca após salvar: $error',
      );
    }
  }

  void dispose() {
    _realtimeChannel?.unsubscribe();
    _authSubscription?.cancel();
    _changeController.close();
  }
}
