import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/models/game.dart';
import 'package:mobile_a2/services/personalized_recommendations_service.dart';
import 'package:mobile_a2/viewmodels/personalized_recommendations_viewmodel.dart';
import 'package:mocktail/mocktail.dart';

class MockPersonalizedRecommendationsService extends Mock
    implements IPersonalizedRecommendationsService {}

void main() {
  late MockPersonalizedRecommendationsService service;
  late PersonalizedRecommendationsViewModel viewModel;

  setUp(() {
    service = MockPersonalizedRecommendationsService();
    viewModel = PersonalizedRecommendationsViewModel(service: service);
  });

  tearDown(() {
    viewModel.dispose();
  });

  test(
    'não carrega recomendações para visitante ou usuário sem favoritos',
    () async {
      await viewModel.sync(
        userId: null,
        favoriteCount: 1,
        librarySignature: '10:true',
      );
      await viewModel.sync(
        userId: 'user-1',
        favoriteCount: 0,
        librarySignature: '10:false',
      );

      verifyNever(() => service.getRecommendations(limit: any(named: 'limit')));
      expect(viewModel.games, isEmpty);
    },
  );

  test('carrega lista persistida quando usuário possui favorito', () async {
    const recommendations = [Game(id: 20, name: 'Recomendado')];
    when(() => service.getRecommendations(limit: any(named: 'limit')))
        .thenAnswer((_) async => recommendations);

    await viewModel.sync(
      userId: 'user-1',
      favoriteCount: 1,
      librarySignature: '10:true',
    );

    expect(viewModel.games, recommendations);
    expect(viewModel.errorMessage, isNull);
  });

  test('exibe seleção aleatória de até 12 candidatos persistidos', () async {
    final recommendations = List.generate(
      20,
      (index) => Game(id: index, name: 'Jogo $index'),
    );
    when(() => service.getRecommendations(limit: 50))
        .thenAnswer((_) async => recommendations);
    viewModel.dispose();
    viewModel = PersonalizedRecommendationsViewModel(
      service: service,
      random: Random(42),
    );
    final expected = List<Game>.of(recommendations)..shuffle(Random(42));

    await viewModel.sync(
      userId: 'user-1',
      favoriteCount: 1,
      librarySignature: '10:true',
    );

    expect(viewModel.games, expected.take(12));
    verify(() => service.getRecommendations(limit: 50)).called(1);
  });

  test('recarrega somente quando a composição da biblioteca muda', () async {
    when(() => service.getRecommendations(limit: any(named: 'limit')))
        .thenAnswer((_) async => const []);

    await viewModel.sync(
      userId: 'user-1',
      favoriteCount: 1,
      librarySignature: '10:true',
    );
    await viewModel.sync(
      userId: 'user-1',
      favoriteCount: 1,
      librarySignature: '10:true',
    );
    await viewModel.sync(
      userId: 'user-1',
      favoriteCount: 1,
      librarySignature: '10:true,20:false',
    );

    verify(() => service.getRecommendations(limit: any(named: 'limit')))
        .called(2);
  });

  test('atualização manual relê apenas as recomendações persistidas', () async {
    when(() => service.getRecommendations(limit: any(named: 'limit')))
        .thenAnswer((_) async => const [Game(id: 20, name: 'Recomendado')]);

    await viewModel.sync(
      userId: 'user-1',
      favoriteCount: 1,
      librarySignature: '10:true',
    );
    await viewModel.refresh();

    verify(() => service.getRecommendations(limit: any(named: 'limit')))
        .called(2);
  });
}
