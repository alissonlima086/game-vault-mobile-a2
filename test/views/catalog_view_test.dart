import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/models/catalog.dart';
import 'package:mobile_a2/models/game.dart';
import 'package:mobile_a2/services/igdb_service.dart';
import 'package:mobile_a2/viewmodels/catalog_viewmodel.dart';
import 'package:mobile_a2/views/catalog/catalog_view.dart';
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
    when(() => service.isFallbackMode).thenReturn(false);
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

  testWidgets('desktop mostra painel de filtros, grade e selo de remake', (
    tester,
  ) async {
    await pump(tester, const Size(1200, 900));

    expect(find.text('Catálogo completo'), findsOneWidget);
    expect(find.text('Ordenar por'), findsOneWidget);
    expect(find.text('Plataforma'), findsOneWidget);
    expect(find.text('Aplicar'), findsOneWidget);
    expect(find.text('Resident Evil 4'), findsOneWidget);
    expect(find.text('It Takes Two'), findsOneWidget);
    expect(find.text('Remake'), findsOneWidget);
  });

  testWidgets('tela estreita esconde o painel e abre filtros em folha', (
    tester,
  ) async {
    await pump(tester, const Size(500, 900));

    expect(find.text('Ordenar por'), findsNothing);
    await tester.tap(find.text('Filtros'));
    await tester.pumpAndSettle();
    expect(find.text('Ordenar por'), findsOneWidget);
  });

  testWidgets('escolher gênero habilita Aplicar e refaz a consulta', (
    tester,
  ) async {
    await pump(tester, const Size(1200, 900));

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
