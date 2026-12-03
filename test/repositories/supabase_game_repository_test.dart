import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/models/game.dart';
import 'package:mobile_a2/repositories/supabase_game_repository.dart';

void main() {
  group('SupabaseGameRepository sem sessão autenticada', () {
    late SupabaseGameRepository repository;

    const sampleGame = Game(id: 999, name: 'Elden Ring');

    setUp(() {
      repository = SupabaseGameRepository();
    });

    tearDown(() {
      repository.dispose();
    });

    test('expõe biblioteca vazia sem criar estado local paralelo', () async {
      expect(await repository.getLibraryGames(), isEmpty);
      expect(await repository.getGameById(sampleGame.id), isNull);
    });

    test('recusa salvar jogos sem autenticação', () async {
      await expectLater(
        repository.saveGame(sampleGame, GameStatus.playing),
        throwsA(isA<StateError>()),
      );
    });

    test('recusa atualizar jogos sem autenticação', () async {
      await expectLater(
        repository.updateGameStatus(sampleGame.id, GameStatus.completed),
        throwsA(isA<StateError>()),
      );
    });

    test('recusa remover jogos sem autenticação', () async {
      await expectLater(
        repository.removeGame(sampleGame.id),
        throwsA(isA<StateError>()),
      );
    });
  });
}
