import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/app/app.dart';
import 'package:mobile_a2/models/game.dart';
import 'package:mobile_a2/repositories/game_repository.dart';
import 'package:mobile_a2/services/igdb_service.dart';
import 'package:mobile_a2/services/auth_service.dart';
import 'package:mobile_a2/services/personalized_recommendations_service.dart';
import 'package:mobile_a2/viewmodels/auth_viewmodel.dart';
import 'package:mobile_a2/viewmodels/library_viewmodel.dart';
import 'package:mobile_a2/views/home/home_view.dart';
import 'package:mobile_a2/views/widgets/star_rating.dart';
import 'package:mocktail/mocktail.dart';

class MockIgdbService extends Mock implements IIgdbService {}

class MockPersonalizedRecommendationsService extends Mock
    implements IPersonalizedRecommendationsService {}

class GuestAuthService implements IAuthService {
  @override
  Stream<AppUser?> get authStateChanges => Stream.value(null);

  @override
  AppUser? get currentUser => null;

  @override
  bool get isAuthenticated => false;

  @override
  Future<bool> signInWithGoogle() async => true;

  @override
  Future<void> signOut() async {}
}

class LoggedInAuthService implements IAuthService {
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
  late MockIgdbService mockService;
  late InMemoryGameRepository gameRepository;

  const sampleGame = Game(
    id: 265,
    name: 'Warframe',
    summary: 'A fast-paced cooperative third-person shooter set in space.',
    genres: ['Shooter', 'Action'],
    rating: 85.0,
  );

  setUp(() {
    mockService = MockIgdbService();
    when(() => mockService.getGameExtras(any())).thenAnswer((_) async => null);
    gameRepository = InMemoryGameRepository();
  });

  tearDown(() {
    gameRepository.dispose();
  });

  testWidgets('Visitante vê descoberta pública e login em tela separada', (
    tester,
  ) async {
    when(() => mockService.getDiscoverGames(limit: any(named: 'limit')))
        .thenAnswer((_) async => [sampleGame]);

    await tester.pumpWidget(
      MobileA2App(
        igdbService: mockService,
        gameRepository: gameRepository,
        authService: GuestAuthService(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Descubra seu próximo jogo'), findsOneWidget);
    expect(find.text('Jogos populares'), findsOneWidget);
    expect(find.text('Warframe'), findsOneWidget);
    expect(find.text('Visão Geral da Biblioteca'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();

    expect(find.text('Entre no ZVault'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('Home exibe avaliação pessoal e não a nota IGDB', (tester) async {
    await gameRepository.saveGame(
      sampleGame,
      GameStatus.playing,
      userRating: 9,
      isFavorite: true,
    );

    await tester.pumpWidget(
      MobileA2App(
        igdbService: mockService,
        gameRepository: gameRepository,
        authService: LoggedInAuthService(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(StarRatingDisplay), findsOneWidget);
    expect(find.byIcon(Icons.star_half_rounded), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.text('85.0'), findsNothing);
  });

  testWidgets('Home troca jogos populares por recomendações com favoritos', (
    tester,
  ) async {
    final authViewModel = AuthViewModel(authService: LoggedInAuthService());
    final libraryViewModel = LibraryViewModel(repo: gameRepository);
    final recommendationsService = MockPersonalizedRecommendationsService();
    const recommendedGame = Game(id: 999, name: 'Recomendado para você');

    when(() => mockService.getDiscoverGames(limit: any(named: 'limit')))
        .thenAnswer((_) async => [sampleGame]);
    when(
      () =>
          recommendationsService.getRecommendations(limit: any(named: 'limit')),
    ).thenAnswer((_) async => [recommendedGame]);

    await gameRepository.saveGame(
      sampleGame,
      GameStatus.playing,
      isFavorite: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomeView(
          libraryViewModel: libraryViewModel,
          igdbService: mockService,
          authViewModel: authViewModel,
          recommendationsService: recommendationsService,
          onNavigateToSearch: () {},
          onNavigateToLibrary: () {},
          onNavigateToLogin: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Recomendados para você'), findsOneWidget);
    expect(find.text('Jogos populares'), findsNothing);
    expect(find.text('Recomendado para você'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    libraryViewModel.dispose();
    authViewModel.dispose();
  });

  testWidgets(
    'MobileA2App - Renderiza Home, navega para Pesquisa, Detalhes e Biblioteca',
    (WidgetTester tester) async {
      when(
        () => mockService.searchGames('Warframe', limit: any(named: 'limit')),
      ).thenAnswer((_) async => [sampleGame]);

      await tester.pumpWidget(
        MobileA2App(
          igdbService: mockService,
          gameRepository: gameRepository,
          authService: LoggedInAuthService(),
        ),
      );

      // 1. Verifica renderização da Home View
      expect(find.text('ZVault'), findsOneWidget);
      expect(find.text('Visão Geral da Biblioteca'), findsOneWidget);
      expect(find.text('Adicionados Recentemente'), findsOneWidget);

      // 2. Navega para a tela de Pesquisa pelo botão de ação
      final searchButton = find.text('Pesquisar Jogos na IGDB');
      expect(searchButton, findsOneWidget);
      // O destaque do topo empurra o botão para baixo da dobra em 800x600.
      await tester.ensureVisible(searchButton);
      await tester.pumpAndSettle();
      await tester.tap(searchButton);
      await tester.pumpAndSettle();

      // 3. Verifica se a tela de Pesquisa abriu e valida formulário
      expect(find.text('Pesquisar'), findsOneWidget);
      expect(find.byType(SelectionArea), findsOneWidget);
      expect(find.textContaining('Busca automática'), findsNothing);
      expect(
        find.text('Encontre seus jogos favoritos'),
        findsOneWidget,
      ); // Estado Inicial

      // Tenta submeter busca vazia
      final submitButton = find.widgetWithText(FilledButton, 'Buscar');
      await tester.tap(submitButton);
      await tester.pumpAndSettle();
      expect(find.text('Por favor, digite o nome de um jogo.'), findsOneWidget);

      // Digita termo válido
      await tester.enterText(find.byType(TextFormField), 'Warframe');
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      // 4. Verifica se o resultado da IGDB é exibido (Estado Sucesso)
      expect(find.widgetWithText(Card, 'Warframe'), findsOneWidget);
      expect(
        find.text(
          'A fast-paced cooperative third-person shooter set in space.',
        ),
        findsOneWidget,
      );

      // 5. Clica no card do jogo para navegar para a tela de Detalhes
      await tester.tap(find.widgetWithText(Card, 'Warframe'));
      await tester.pumpAndSettle();

      // Verifica tela de Detalhes e presença da NavigationBar fixa
      expect(find.text('Avaliar jogo'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      // Abre o modal de log e adiciona o jogo à biblioteca
      await tester.ensureVisible(find.text('Avaliar jogo'));
      await tester.tap(find.text('Avaliar jogo'));
      await tester.pumpAndSettle();
      expect(find.text('Status'), findsOneWidget);
      expect(find.text('Favorito'), findsOneWidget);
      expect(find.text('Minha avaliação (opcional)'), findsOneWidget);
      expect(find.text('Salvar'), findsOneWidget);

      await tester.ensureVisible(find.text('Salvar'));
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();

      // Verifica se o botão mudou para edição após salvar
      expect(find.text('Editar avaliação'), findsOneWidget);

      // Volta para o shell
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 6. Navega para a Minha Biblioteca pela NavigationBar
      final libraryNavDestination = find.text('Biblioteca');
      expect(libraryNavDestination, findsOneWidget);
      await tester.tap(libraryNavDestination);
      await tester.pumpAndSettle();

      // Verifica tela da Biblioteca com o jogo adicionado
      expect(find.text('Minha Biblioteca'), findsOneWidget);
      expect(find.text('Warframe'), findsOneWidget);
      expect(find.text('Quero jogar'), findsWidgets);
    },
  );
}
