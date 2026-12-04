import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/models/game.dart';
import 'package:mobile_a2/repositories/game_repository.dart';
import 'package:mobile_a2/viewmodels/game_details_viewmodel.dart';
import 'package:mocktail/mocktail.dart';

class MockGameRepository extends Mock implements IGameRepository {}

void main() {
  late MockGameRepository mockRepo;
  const testGame = Game(id: 10, name: 'Hades');

  setUp(() {
    mockRepo = MockGameRepository();
  });

  group('GameDetailsViewModel', () {
    test('Deve inicializar status do jogo a partir do repositório', () async {
      when(() => mockRepo.getGameById(10)).thenAnswer(
        (_) async => LibraryEntry(
          game: testGame,
          status: GameStatus.playing,
          addedAt: DateTime.now(),
          userRating: 9,
        ),
      );

      final vm = GameDetailsViewModel(
        game: testGame,
        repo: mockRepo,
        isAuthenticatedCheck: () => true,
      );
      // Aguarda microtask para loadStatus
      await Future.delayed(Duration.zero);

      expect(vm.isInLibrary, isTrue);
      expect(vm.selectedStatus, GameStatus.playing);
      expect(vm.selectedRating, 9);
    });

    test('Deve permitir alterar status selecionado localmente', () async {
      when(() => mockRepo.getGameById(10)).thenAnswer((_) async => null);

      final vm = GameDetailsViewModel(
        game: testGame,
        repo: mockRepo,
        isAuthenticatedCheck: () => true,
      );
      await Future.delayed(Duration.zero);

      expect(vm.isInLibrary, isFalse);
      expect(vm.selectedStatus, GameStatus.wishlist);

      vm.setSelectedStatus(GameStatus.completed);
      expect(vm.selectedStatus, GameStatus.completed);

      vm.setSelectedRating(7);
      expect(vm.selectedRating, 7);
      expect(() => vm.setSelectedRating(11), throwsArgumentError);
    });

    test('Deve salvar na biblioteca e atualizar estado', () async {
      when(() => mockRepo.getGameById(10)).thenAnswer((_) async => null);
      when(
        () => mockRepo.saveGame(
          testGame,
          GameStatus.owned,
          notes: any(named: 'notes'),
          userRating: any(named: 'userRating'),
          isFavorite: any(named: 'isFavorite'),
          isPublic: any(named: 'isPublic'),
        ),
      ).thenAnswer((_) async {});

      final vm = GameDetailsViewModel(
        game: testGame,
        repo: mockRepo,
        isAuthenticatedCheck: () => true,
      );
      await Future.delayed(Duration.zero);

      vm.setSelectedStatus(GameStatus.owned);
      vm.setSelectedRating(9);

      // Ao salvar, getGameById retornará a entrada recém-salva
      when(() => mockRepo.getGameById(10)).thenAnswer(
        (_) async => LibraryEntry(
          game: testGame,
          status: GameStatus.owned,
          addedAt: DateTime.now(),
          userRating: 9,
        ),
      );

      final success = await vm.saveToLibrary(notes: 'Excelente jogo');
      expect(success, isTrue);
      expect(vm.isInLibrary, isTrue);
      expect(vm.feedbackMessage, contains('criado'));
      expect(vm.selectedRating, 9);
      verify(
        () => mockRepo.saveGame(
          testGame,
          GameStatus.owned,
          notes: 'Excelente jogo',
          userRating: 9,
          isFavorite: false,
          isPublic: false,
        ),
      ).called(1);
    });

    test(
      'preserva a visibilidade ao editar e permite tornar privado',
      () async {
        final repo = InMemoryGameRepository();
        addTearDown(repo.dispose);
        await repo.saveGame(testGame, GameStatus.owned, isPublic: true);
        final vm = GameDetailsViewModel(
          game: testGame,
          repo: repo,
          isAuthenticatedCheck: () => true,
        );
        addTearDown(vm.dispose);
        await Future<void>.delayed(Duration.zero);

        expect(vm.isPublic, isTrue);
        expect(await vm.saveToLibrary(isFavorite: true), isTrue);
        expect((await repo.getGameById(testGame.id))?.isPublic, isTrue);
        expect(await vm.saveToLibrary(isPublic: false), isTrue);
        expect((await repo.getGameById(testGame.id))?.isPublic, isFalse);
      },
    );

    test('Deve remover jogo da biblioteca', () async {
      when(() => mockRepo.getGameById(10)).thenAnswer(
        (_) async => LibraryEntry(
          game: testGame,
          status: GameStatus.playing,
          addedAt: DateTime.now(),
        ),
      );
      when(() => mockRepo.removeGame(10)).thenAnswer((_) async {});

      final vm = GameDetailsViewModel(
        game: testGame,
        repo: mockRepo,
        isAuthenticatedCheck: () => true,
      );
      await Future.delayed(Duration.zero);

      expect(vm.isInLibrary, isTrue);

      final success = await vm.removeFromLibrary();
      expect(success, isTrue);
      expect(vm.isInLibrary, isFalse);
      expect(vm.feedbackMessage, contains('removido'));
    });

    test('Deve salvar favorito como parte do log', () async {
      when(() => mockRepo.getGameById(10)).thenAnswer((_) async => null);
      when(
        () => mockRepo.saveGame(
          testGame,
          GameStatus.wishlist,
          notes: any(named: 'notes'),
          userRating: any(named: 'userRating'),
          isFavorite: any(named: 'isFavorite'),
          isPublic: any(named: 'isPublic'),
        ),
      ).thenAnswer((_) async {});

      final vm = GameDetailsViewModel(
        game: testGame,
        repo: mockRepo,
        isAuthenticatedCheck: () => true,
      );
      await Future.delayed(Duration.zero);

      when(() => mockRepo.getGameById(10)).thenAnswer(
        (_) async => LibraryEntry(
          game: testGame,
          status: GameStatus.wishlist,
          addedAt: DateTime.now(),
          isFavorite: true,
          isPublic: false,
        ),
      );

      final success = await vm.saveToLibrary(isFavorite: true);

      expect(success, isTrue);
      expect(vm.isInLibrary, isTrue);
      expect(vm.isFavorite, isTrue);
      verify(
        () => mockRepo.saveGame(
          testGame,
          GameStatus.wishlist,
          notes: null,
          userRating: null,
          isFavorite: true,
          isPublic: false,
        ),
      ).called(1);
    });
  });
}
