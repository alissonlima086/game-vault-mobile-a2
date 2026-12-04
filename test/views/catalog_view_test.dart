import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/models/catalog.dart';
import 'package:mobile_a2/models/game.dart';
import 'package:mobile_a2/services/igdb_service.dart';
import 'package:mobile_a2/viewmodels/catalog_viewmodel.dart';
import 'package:mobile_a2/views/catalog/catalog_view.dart';
import 'package:mobile_a2/views/widgets/game_cards.dart';
import 'package:mocktail/mocktail.dart';

class _MockService extends Mock implements IIgdbService {}

void main() {
  late _MockService service;
  late CatalogViewModel vm;

  setUpAll(() {
    registerFallbackValue(CatalogFilters.initial(maxYear: 2026));
  });

  setUp(() {
    service = _MockService();
    when(() => service.getCatalogFilterOptions()).thenAnswer(
      (_) async => const CatalogFilterOptions(
        genres: [FilterOption(id: 5, name: 'Shooter')],
      ),
    );
    when(
      () => service.getCatalog(
        filters: any(named: 'filters'),
        maxYear: any(named: 'maxYear'),
        offset: any(named: 'offset'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => [
        const Game(id: 1, name: 'Resident Evil 4', gameType: 8),
        const Game(id: 2, name: 'It Takes Two'),
      ],
    );
    vm = CatalogViewModel(service: service, currentYear: 2026);
  });

  tearDown(() => vm.dispose());

  Future<void> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CatalogView(viewModel: vm, onGameSelected: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('desktop mostra a grade com os filtros recolhidos por padrão', (
    tester,
  ) async {
    await pump(tester, const Size(1200, 900));

    expect(find.text('Catálogo completo'), findsOneWidget);
    expect(find.byType(CatalogFiltersPanel), findsNothing);
    expect(find.byTooltip('Mostrar filtros'), findsOneWidget);
    expect(find.text('Resident Evil 4'), findsOneWidget);
    expect(find.text('It Takes Two'), findsOneWidget);
    expect(find.text('Remake'), findsOneWidget);
  });

  testWidgets('tela estreita esconde o painel e abre filtros em folha', (
    tester,
  ) async {
    await pump(tester, const Size(500, 900));

    expect(find.text('Ordenar por'), findsNothing);
    expect(find.byTooltip('Mostrar filtros'), findsNothing);
    await tester.tap(find.text('Filtros'));
    await tester.pumpAndSettle();
    expect(find.text('Ordenar por'), findsOneWidget);
  });

  testWidgets('ultrawide mantém o controle de filtros ao lado da grade', (
    tester,
  ) async {
    when(
      () => service.getCatalog(
        filters: any(named: 'filters'),
        maxYear: any(named: 'maxYear'),
        offset: any(named: 'offset'),
        limit: any(named: 'limit'),
      ),
    ).thenAnswer(
      (_) async => List.generate(24, (i) => Game(id: i + 1, name: 'Jogo $i')),
    );
    await pump(tester, const Size(2268, 870));

    List<Rect> firstRow() {
      final cards = find.byType(GamePosterCard);
      final top = tester.getRect(cards.first).top;
      return List.generate(
        cards.evaluate().length,
        (i) => tester.getRect(cards.at(i)),
      ).takeWhile((rect) => rect.top == top).toList();
    }

    final panel = find.byType(CatalogFiltersPanel);
    final hide = find.byTooltip('Ocultar filtros');
    final show = find.byTooltip('Mostrar filtros');
    final collapsed = firstRow();
    final showBounds = tester.getRect(show);
    expect(panel, findsNothing);
    expect(showBounds.right, lessThan(collapsed.first.left));
    expect(collapsed, hasLength(8));
    expect(collapsed.last.right, lessThan(2000));

    await tester.tap(show);
    await tester.pumpAndSettle();

    expect(find.byType(CatalogFiltersPanel), findsOneWidget);
    final expanded = firstRow();
    final panelBounds = tester.getRect(panel);
    expect(panelBounds.left, lessThan(40));
    expect(showBounds.left, lessThan(panelBounds.left));
    expect(tester.getRect(hide).right, lessThan(expanded.first.left));
    expect(expanded, hasLength(7));
    expect(expanded.last.right, lessThan(2000));

    await tester.tap(hide);
    await tester.pumpAndSettle();

    expect(panel, findsNothing);
    expect(tester.getRect(show), showBounds);
  });

  testWidgets('escolher gênero habilita Aplicar e refaz a consulta', (
    tester,
  ) async {
    await pump(tester, const Size(1200, 900));
    await tester.tap(find.byTooltip('Mostrar filtros'));
    await tester.pumpAndSettle();

    FilledButton applyButton() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Aplicar'),
    );
    expect(applyButton().onPressed, isNull);

    // O campo do gênero (rótulo + valor "Todos") abre o diálogo de opções.
    await tester.tap(find.text('Gênero'));
    await tester.tap(find.byType(InputDecorator).at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shooter'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(applyButton().onPressed, isNotNull);
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    final captured = verify(
      () => service.getCatalog(
        filters: captureAny(named: 'filters'),
        maxYear: any(named: 'maxYear'),
        offset: any(named: 'offset'),
        limit: any(named: 'limit'),
      ),
    ).captured.cast<CatalogFilters>();
    expect(captured.last.genres, {5});
  });
}
