import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/app/app.dart';
import 'package:mobile_a2/models/game.dart';
import 'package:mobile_a2/repositories/game_repository.dart';
import 'package:mobile_a2/services/auth_service.dart';
import 'package:mobile_a2/services/igdb_service.dart';
import 'package:mobile_a2/views/widgets/app_sidebar.dart';
import 'package:mobile_a2/views/widgets/game_cards.dart';
import 'package:mobile_a2/views/widgets/profile_menu_button.dart';
import 'package:mocktail/mocktail.dart';

class _MockIgdbService extends Mock implements IIgdbService {}

class _LoggedInAuthService implements IAuthService {
  static const user = AppUser(
    id: 'user-1',
    email: 'jogador@example.com',
    name: 'Jogador',
  );

  @override
  Stream<AppUser?> get authStateChanges => Stream.value(user);
  @override
  AppUser? get currentUser => user;
  @override
  bool get isAuthenticated => true;
  @override
  Future<bool> signInWithGoogle() async => true;
  @override
  Future<void> signOut() async {}
}

void main() {
  late _MockIgdbService igdb;
  late InMemoryGameRepository repo;

  const playing = Game(id: 1, name: 'Hades', genres: ['Roguelike']);
  const popular = [
    Game(id: 10, name: 'Celeste', genres: ['Platform']),
    Game(id: 11, name: 'Hollow Knight', genres: ['Metroidvania']),
  ];

  setUp(() {
    igdb = _MockIgdbService();
    when(() => igdb.isFallbackMode).thenReturn(false);
    when(() => igdb.getDiscoverGames(limit: any(named: 'limit')))
        .thenAnswer((_) async => popular);
    repo = InMemoryGameRepository();
  });

  tearDown(() => repo.dispose());

  Future<void> pumpAt(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await repo.saveGame(playing, GameStatus.playing, isFavorite: true);
    await tester.pumpWidget(
      MobileA2App(
        igdbService: igdb,
        gameRepository: repo,
        authService: _LoggedInAuthService(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Desktop largo mostra barra lateral e painéis da Home', (
    tester,
  ) async {
    await pumpAt(tester, const Size(1920, 1080));

    expect(find.byType(AppSidebar), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    // O perfil fica só no rodapé da barra lateral, não na toolbar.
    expect(find.byType(ProfileMenuButton), findsNothing);
    expect(find.text('Sincronizado'), findsOneWidget);
    // Atalhos da coleção na barra lateral.
    expect(find.text('MINHA COLEÇÃO'), findsOneWidget);
    expect(find.text('Favoritos'), findsWidgets);
    // Destaque com o jogo em andamento.
    expect(find.text('Continue jogando'), findsOneWidget);
    // Painel lateral da Home.
    expect(find.text('Visão Geral da Biblioteca'), findsOneWidget);
    expect(find.text('Top da semana'), findsOneWidget);
    // Com um só jogo recente, a linha é completada pelo cartão de ação.
    expect(find.byType(AddGameCard), findsOneWidget);
  });

  testWidgets('Atalho de status na barra lateral abre a Biblioteca filtrada', (
    tester,
  ) async {
    await pumpAt(tester, const Size(1920, 1080));

    final sidebar = find.byType(AppSidebar);
    // O primeiro "Jogando" é o atalho; o segundo é o status do jogo recente.
    await tester.tap(
      find.descendant(of: sidebar, matching: find.text('Jogando')).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Minha Biblioteca'), findsOneWidget);
    final libraryVm = tester
        .widget<AppSidebar>(find.byType(AppSidebar))
        .libraryViewModel;
    expect(libraryVm.selectedFilter, GameStatus.playing);
  });

  testWidgets('Tela média usa trilho compacto e celular usa barra inferior', (
    tester,
  ) async {
    await pumpAt(tester, const Size(1000, 800));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(AppSidebar), findsNothing);
    // O trilho compacto não tem perfil, então ele fica na toolbar.
    expect(find.byType(ProfileMenuButton), findsOneWidget);

    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    // Sem barra lateral, o perfil volta para a toolbar.
    expect(find.byType(ProfileMenuButton), findsOneWidget);
  });

  group('Carrossel do destaque', () {
    Future<void> pumpWithCollection(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await repo.saveGame(playing, GameStatus.playing);
      await repo.saveGame(
        const Game(id: 2, name: 'Celeste Classic'),
        GameStatus.completed,
      );
      await repo.saveGame(
        const Game(id: 3, name: 'Outer Wilds'),
        GameStatus.wishlist,
      );
      await tester.pumpWidget(
        MobileA2App(
          igdbService: igdb,
          gameRepository: repo,
          authService: _LoggedInAuthService(),
        ),
      );
      await tester.pumpAndSettle();
    }

    String heroTitle(WidgetTester tester) {
      // O título do destaque é o maior texto da Home.
      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .where((t) => t.style?.fontSize != null && t.style!.fontSize! >= 30);
      return texts.first.data!;
    }

    testWidgets('mostra um destaque por jogo, começando pelo em andamento', (
      tester,
    ) async {
      await pumpWithCollection(tester);

      expect(
        find.bySemanticsLabel(RegExp(r'^Destaque \d de 3$')),
        findsNWidgets(3),
      );
      expect(heroTitle(tester), 'Hades');
      expect(find.text('Continue jogando'), findsOneWidget);
    });

    testWidgets('setas trocam o destaque e ele gira sozinho', (tester) async {
      await pumpWithCollection(tester);

      await tester.tap(find.byTooltip('Próximo destaque'));
      await tester.pumpAndSettle();
      final second = heroTitle(tester);
      expect(second, isNot('Hades'));

      await tester.tap(find.byTooltip('Destaque anterior'));
      await tester.pumpAndSettle();
      expect(heroTitle(tester), 'Hades');

      // Sem interação, avança após o intervalo.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(heroTitle(tester), second);
    });

    testWidgets('com "reduzir movimento" ativo não gira sozinho', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpWithCollection(tester);

      await tester.pump(const Duration(seconds: 13));
      await tester.pumpAndSettle();
      expect(heroTitle(tester), 'Hades');
    });
  });
}
