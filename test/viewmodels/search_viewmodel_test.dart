import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/models/game.dart';
import 'package:mobile_a2/services/igdb_service.dart';
import 'package:mobile_a2/viewmodels/search_viewmodel.dart';
import 'package:mocktail/mocktail.dart';

class MockIgdbService extends Mock implements IIgdbService {}

void main() {
  late MockIgdbService mockService;
  late SearchViewModel viewModel;

  setUpAll(() {
    registerFallbackValue(const IgdbSearchFilters());
  });

  setUp(() {
    mockService = MockIgdbService();
    viewModel = SearchViewModel(service: mockService);
  });

  group('SearchViewModel - Validação do Formulário', () {
    test('Deve rejeitar termo vazio ou nulo', () {
      expect(viewModel.validateQuery(null), isNotNull);
      expect(viewModel.validateQuery(''), isNotNull);
      expect(viewModel.validateQuery('   '), isNotNull);
    });

    test('Deve rejeitar termo com menos de 2 caracteres', () {
      expect(viewModel.validateQuery('a'), isNotNull);
      expect(viewModel.validateQuery(' 1 '), isNotNull);
    });

    test('Deve rejeitar termo com mais de 100 caracteres', () {
      final longQuery = 'a' * 101;
      expect(viewModel.validateQuery(longQuery), isNotNull);
    });

    test('Deve aceitar termo válido', () {
      expect(viewModel.validateQuery('Warframe'), isNull);
      expect(viewModel.validateQuery('GTA V'), isNull);
    });
  });

  group('SearchViewModel - Estados da Busca', () {
    test('Estado inicial deve ser initial com resultados vazios', () {
      expect(viewModel.state, SearchState.initial);
      expect(viewModel.results, isEmpty);
      expect(viewModel.isLoading, isFalse);
      expect(viewModel.errorMessage, isNull);
    });

    test(
      'Deve transitar para loading e depois success com jogos encontrados',
      () async {
        const mockGames = [
          Game(id: 1, name: 'Hollow Knight'),
          Game(id: 2, name: 'Celeste'),
        ];

        when(
          () => mockService.searchGames(
            'indie',
            limit: any(named: 'limit'),
            searchMode: IgdbSearchMode.prefix,
          ),
        ).thenAnswer((_) async => mockGames);

        final states = <SearchState>[];
        viewModel.addListener(() => states.add(viewModel.state));

        await viewModel.search('indie');

        expect(states, contains(SearchState.loading));
        expect(viewModel.state, SearchState.success);
        expect(viewModel.results.length, 2);
        expect(viewModel.results.first.name, 'Hollow Knight');
        expect(viewModel.hasResults, isTrue);
      },
    );

    test(
      'Deve transitar para empty quando nenhum jogo for encontrado',
      () async {
        when(
          () => mockService.searchGames(
            'xyz123abc',
            limit: any(named: 'limit'),
            searchMode: IgdbSearchMode.prefix,
          ),
        ).thenAnswer((_) async => []);

        await viewModel.search('xyz123abc');

        expect(viewModel.state, SearchState.empty);
        expect(viewModel.results, isEmpty);
        expect(viewModel.errorMessage, isNull);
      },
    );

    test(
      'Deve transitar para error quando o serviço lançar IgdbException',
      () async {
        when(
          () => mockService.searchGames(
            'error_query',
            limit: any(named: 'limit'),
            searchMode: IgdbSearchMode.prefix,
          ),
        ).thenThrow(
          const IgdbException('Servidor indisponível', statusCode: 502),
        );

        await viewModel.search('error_query');

        expect(viewModel.state, SearchState.error);
        expect(viewModel.results, isEmpty);
        expect(viewModel.errorMessage, 'Servidor indisponível');
      },
    );

    test('Deve resetar estado para initial ao chamar clear()', () async {
      when(
        () => mockService.searchGames(
          'Portal',
          limit: any(named: 'limit'),
          searchMode: IgdbSearchMode.prefix,
        ),
      ).thenAnswer((_) async => [const Game(id: 72, name: 'Portal 2')]);

      await viewModel.search('Portal');
      expect(viewModel.state, SearchState.success);

      viewModel.clear();
      expect(viewModel.state, SearchState.initial);
      expect(viewModel.results, isEmpty);
      expect(viewModel.currentQuery, isEmpty);
    });

    test('Deve pesquisar incrementalmente somente após o debounce', () async {
      when(
        () => mockService.searchGames(
          'War',
          limit: any(named: 'limit'),
          filters: any(named: 'filters'),
          searchMode: IgdbSearchMode.prefix,
        ),
      ).thenAnswer((_) async => [const Game(id: 1, name: 'Warframe')]);

      viewModel.searchIncrementally('Wa');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      verifyNever(
        () => mockService.searchGames(
          any(),
          limit: any(named: 'limit'),
          filters: any(named: 'filters'),
          searchMode: IgdbSearchMode.prefix,
        ),
      );

      viewModel.searchIncrementally('War');
      await Future<void>.delayed(const Duration(milliseconds: 250));
      verifyNever(
        () => mockService.searchGames(
          any(),
          limit: any(named: 'limit'),
          filters: any(named: 'filters'),
          searchMode: IgdbSearchMode.prefix,
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 200));
      verify(
        () => mockService.searchGames(
          'War',
          limit: any(named: 'limit'),
          filters: any(named: 'filters'),
          searchMode: IgdbSearchMode.prefix,
        ),
      ).called(1);
    });

    test('Digitação e Enter reutilizam a mesma busca híbrida', () async {
      when(
        () => mockService.searchGames(
          'darktide',
          limit: any(named: 'limit'),
          filters: any(named: 'filters'),
          searchMode: IgdbSearchMode.prefix,
        ),
      ).thenAnswer(
        (_) async => const [Game(id: 1, name: 'Warhammer 40,000: Darktide')],
      );

      viewModel.searchIncrementally('darktide');
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await viewModel.search('darktide');

      expect(viewModel.results.single.name, 'Warhammer 40,000: Darktide');
      verify(
        () => mockService.searchGames(
          'darktide',
          limit: any(named: 'limit'),
          filters: any(named: 'filters'),
          searchMode: IgdbSearchMode.prefix,
        ),
      ).called(1);
    });

    test('Deve ignorar resposta antiga que terminar depois da atual', () async {
      final firstRequest = Completer<List<Game>>();
      final secondRequest = Completer<List<Game>>();
      when(
        () => mockService.searchGames(
          'War',
          limit: any(named: 'limit'),
          filters: any(named: 'filters'),
        ),
      ).thenAnswer((_) => firstRequest.future);
      when(
        () => mockService.searchGames(
          'Warframe',
          limit: any(named: 'limit'),
          filters: any(named: 'filters'),
          searchMode: IgdbSearchMode.prefix,
        ),
      ).thenAnswer((_) => secondRequest.future);

      final oldSearch = viewModel.search('War');
      final currentSearch = viewModel.search('Warframe');
      secondRequest.complete([const Game(id: 2, name: 'Warframe')]);
      await currentSearch;
      firstRequest.complete([const Game(id: 1, name: 'War')]);
      await oldSearch;

      expect(viewModel.currentQuery, 'Warframe');
      expect(viewModel.results.single.name, 'Warframe');
    });

    test('Deve reaplicar a busca quando os filtros mudarem', () async {
      const filters = IgdbSearchFilters(
        contentType: IgdbContentType.main,
        releasePeriod: IgdbReleasePeriod.released,
      );
      when(
        () => mockService.searchGames(
          'Warframe',
          limit: any(named: 'limit'),
          filters: any(named: 'filters'),
          searchMode: IgdbSearchMode.prefix,
        ),
      ).thenAnswer((_) async => [const Game(id: 1, name: 'Warframe')]);

      await viewModel.search('Warframe');
      await viewModel.updateFilters(filters);

      expect(viewModel.filters, filters);
      verify(
        () => mockService.searchGames(
          'Warframe',
          limit: any(named: 'limit'),
          filters: filters,
          searchMode: IgdbSearchMode.prefix,
        ),
      ).called(1);
    });
  });
}
