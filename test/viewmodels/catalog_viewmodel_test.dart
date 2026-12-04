import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/models/catalog.dart';
import 'package:mobile_a2/models/game.dart';
import 'package:mobile_a2/services/igdb_service.dart';
import 'package:mobile_a2/viewmodels/catalog_viewmodel.dart';

class _FakeService implements IIgdbService {
  final List<({CatalogFilters filters, int offset})> calls = [];
  int total = 30;
  bool fail = false;
  bool duplicateOnSecondPage = false;

  _FakeService();

  @override
  Future<List<Game>> getCatalog({
    required CatalogFilters filters,
    required int maxYear,
    int offset = 0,
    int limit = 24,
  }) async {
    calls.add((filters: filters, offset: offset));
    if (fail) throw const IgdbException('falhou');
    final end = (offset + limit).clamp(0, total);
    return [
      for (var i = offset; i < end; i++)
        Game(
          id: duplicateOnSecondPage && i == CatalogViewModel.pageSize
              ? i
              : i + 1,
          name: 'Jogo ${i + 1}',
        ),
    ];
  }

  @override
  Future<CatalogFilterOptions> getCatalogFilterOptions() async =>
      const CatalogFilterOptions(
        genres: [FilterOption(id: 5, name: 'Shooter')],
      );

  @override
  Future<GameExtras?> getGameExtras(int gameId) async => null;

  @override
  Future<List<Game>> searchGames(
    String query, {
    int limit = 20,
    IgdbSearchFilters filters = const IgdbSearchFilters(),
  }) async => [];

  @override
  Future<List<Game>> getGamesByIds(List<int> ids) async => [];

  @override
  Future<List<Game>> getDiscoverGames({int limit = 12}) async => [];
}

void main() {
  late _FakeService service;
  late CatalogViewModel vm;

  setUp(() {
    service = _FakeService();
    vm = CatalogViewModel(service: service, currentYear: 2026);
  });

  tearDown(() => vm.dispose());

  test('start carrega a primeira página e as opções de filtro', () async {
    await vm.start();
    expect(vm.state, CatalogState.ready);
    expect(vm.games, hasLength(CatalogViewModel.pageSize));
    expect(vm.hasMore, isTrue);
    expect(vm.options.genres.single.name, 'Shooter');
  });

  test('start é idempotente', () async {
    await vm.start();
    await vm.start();
    expect(service.calls, hasLength(1));
  });

  test('loadMore acrescenta a próxima página e termina quando acaba', () async {
    await vm.start();
    await vm.loadMore();
    expect(service.calls.last.offset, CatalogViewModel.pageSize);
    expect(vm.games, hasLength(30));
    expect(vm.hasMore, isFalse);
  });

  test('avança o offset mesmo quando a API repete um jogo', () async {
    service.total = 72;
    service.duplicateOnSecondPage = true;
    await vm.start();
    await vm.loadMore();
    expect(vm.games, hasLength(47));

    await vm.loadMore();
    expect(service.calls.map((call) => call.offset), [0, 24, 48]);
    expect(vm.games, hasLength(71));
  });

  test('permite repetir a mesma página após uma falha', () async {
    await vm.start();
    service.fail = true;
    await vm.loadMore();
    expect(vm.games, hasLength(24));
    expect(vm.hasMore, isTrue);
    expect(vm.loadMoreFailed, isTrue);

    service.fail = false;
    await vm.loadMore();
    expect(service.calls.map((call) => call.offset), [0, 24, 24]);
    expect(vm.games, hasLength(30));
    expect(vm.loadMoreFailed, isFalse);
  });

  test('filtros só valem após apply', () async {
    await vm.start();
    vm.updateFilters(vm.filters.copyWith(genres: {5}));
    expect(vm.hasPendingChanges, isTrue);
    expect(service.calls, hasLength(1));

    await vm.apply();
    expect(service.calls.last.filters.genres, {5});
    expect(vm.hasPendingChanges, isFalse);
    expect(vm.activeFilterCount, 1);
  });

  test('setSort aplica na hora', () async {
    await vm.start();
    await vm.setSort(CatalogSort.rating);
    expect(service.calls.last.filters.sort, CatalogSort.rating);
  });

  test('clearFilters remove filtros e mantém a ordenação', () async {
    await vm.start();
    await vm.setSort(CatalogSort.newest);
    vm.updateFilters(vm.filters.copyWith(genres: {5}));
    await vm.apply();
    await vm.clearFilters();
    expect(service.calls.last.filters.genres, isEmpty);
    expect(service.calls.last.filters.sort, CatalogSort.newest);
  });

  test('resultado vazio vira estado empty', () async {
    service.total = 0;
    await vm.start();
    expect(vm.state, CatalogState.empty);
  });

  test('erro vira estado error com mensagem', () async {
    service.fail = true;
    await vm.start();
    expect(vm.state, CatalogState.error);
    expect(vm.errorMessage, 'falhou');

    service.fail = false;
    await vm.retry();
    expect(vm.state, CatalogState.ready);
  });
}
