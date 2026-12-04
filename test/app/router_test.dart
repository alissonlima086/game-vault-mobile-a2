import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/app/router.dart';
import 'package:mobile_a2/models/models.dart';
import 'package:mobile_a2/repositories/repositories.dart';
import 'package:mobile_a2/services/services.dart';
import 'package:mobile_a2/viewmodels/viewmodels.dart';
import 'package:mobile_a2/views/views.dart';
import 'package:mocktail/mocktail.dart';

class MockIgdbService extends Mock implements IIgdbService {}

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

void main() {
  late MockIgdbService mockService;
  late InMemoryGameRepository gameRepository;
  late SearchViewModel searchViewModel;
  late LibraryViewModel libraryViewModel;
  late AuthViewModel authViewModel;

  setUpAll(() {
    registerFallbackValue(<int>[]);
  });

  setUp(() {
    mockService = MockIgdbService();
    when(() => mockService.getGameExtras(any())).thenAnswer((_) async => null);
    gameRepository = InMemoryGameRepository();
    searchViewModel = SearchViewModel(service: mockService);
    libraryViewModel = LibraryViewModel(repo: gameRepository);
    authViewModel = AuthViewModel(authService: GuestAuthService());
  });

  tearDown(() {
    searchViewModel.dispose();
    libraryViewModel.dispose();
    authViewModel.dispose();
    gameRepository.dispose();
  });

  group('AppRouter - URLs Dedicadas por Página', () {
    test('Deve mapear "/" e "/home" para a Home View', () {
      final routeHome = AppRouter.onGenerateRoute(
        const RouteSettings(name: AppRoutes.home),
        igdbService: mockService,
        gameRepository: gameRepository,
        searchViewModel: searchViewModel,
        libraryViewModel: libraryViewModel,
        authViewModel: authViewModel,
      );

      expect(routeHome.settings.name, AppRoutes.home);

      final routeAlias = AppRouter.onGenerateRoute(
        const RouteSettings(name: '/home'),
        igdbService: mockService,
        gameRepository: gameRepository,
        searchViewModel: searchViewModel,
        libraryViewModel: libraryViewModel,
        authViewModel: authViewModel,
      );

      expect(routeAlias.settings.name, AppRoutes.home);
    });

    test('Deve mapear "/search" para a tela de Pesquisa', () {
      final route = AppRouter.onGenerateRoute(
        const RouteSettings(name: AppRoutes.search),
        igdbService: mockService,
        gameRepository: gameRepository,
        searchViewModel: searchViewModel,
        libraryViewModel: libraryViewModel,
        authViewModel: authViewModel,
      );

      expect(route.settings.name, AppRoutes.search);
    });

    test('Deve mapear "/library" para a tela da Biblioteca', () {
      final route = AppRouter.onGenerateRoute(
        const RouteSettings(name: AppRoutes.library),
        igdbService: mockService,
        gameRepository: gameRepository,
        searchViewModel: searchViewModel,
        libraryViewModel: libraryViewModel,
        authViewModel: authViewModel,
      );

      expect(route.settings.name, AppRoutes.library);
    });

    test('Deve mapear "/login" fora do shell e preservar o retorno', () {
      final route = AppRouter.onGenerateRoute(
        const RouteSettings(name: '/login?redirect=%2Fdetails%3Fid%3D123'),
        igdbService: mockService,
        gameRepository: gameRepository,
        searchViewModel: searchViewModel,
        libraryViewModel: libraryViewModel,
        authViewModel: authViewModel,
      );

      expect(route.settings.name, '/login?redirect=%2Fdetails%3Fid%3D123');
      final materialRoute = route as MaterialPageRoute;
      final selectionArea =
          materialRoute.builder(MockBuildContext()) as SelectionArea;
      expect(selectionArea.child, isA<LoginView>());
    });

    test('Deve mapear "/details?id=123" para a tela de Detalhes mantendo a NavigationBar fixa', () {
      const sample = Game(id: 123, name: 'The Witcher 3');
      final route = AppRouter.onGenerateRoute(
        const RouteSettings(name: AppRoutes.details, arguments: sample),
        igdbService: mockService,
        gameRepository: gameRepository,
        searchViewModel: searchViewModel,
        libraryViewModel: libraryViewModel,
        authViewModel: authViewModel,
      );

      expect(route.settings.name, '${AppRoutes.details}?id=123');
      expect(route.settings.arguments, sample);

      // Instancia o widget da rota para verificar que utiliza o MainNavigationShell
      final materialRoute = route as MaterialPageRoute;
      final selectionArea =
          materialRoute.builder(MockBuildContext()) as SelectionArea;
      final widget = selectionArea.child;
      expect(widget, isA<MainNavigationShell>());
      final shell = widget as MainNavigationShell;
      expect(shell.selectedGame, sample);
    });

    testWidgets(
      'Deve buscar o jogo pelo ID ao abrir detalhes diretamente pela URL',
      (tester) async {
        const sample = Game(id: 123, name: 'The Witcher 3');
        when(() => mockService.getGamesByIds(any()))
            .thenAnswer((_) async => [sample]);

        final route = AppRouter.onGenerateRoute(
          const RouteSettings(name: '/details?id=123'),
          igdbService: mockService,
          gameRepository: gameRepository,
          searchViewModel: searchViewModel,
          libraryViewModel: libraryViewModel,
          authViewModel: authViewModel,
        ) as MaterialPageRoute;

        await tester.pumpWidget(
          MaterialApp(home: route.builder(MockBuildContext())),
        );
        await tester.pumpAndSettle();

        expect(find.text('The Witcher 3'), findsWidgets);
        expect(find.text('Jogo #123'), findsNothing);
        expect(find.byType(NavigationBar), findsOneWidget);
        verify(() => mockService.getGamesByIds(any())).called(1);
      },
    );

    testWidgets(
      'A aba Pesquisa remove toda a pilha de detalhes de jogos similares',
      (tester) async {
        final navigatorKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigatorKey,
            routes: {
              AppRoutes.search: (_) => MainNavigationShell(
                igdbService: mockService,
                gameRepository: gameRepository,
                searchViewModel: searchViewModel,
                libraryViewModel: libraryViewModel,
                authViewModel: authViewModel,
                initialIndex: 1,
              ),
            },
            home: MainNavigationShell(
              igdbService: mockService,
              gameRepository: gameRepository,
              searchViewModel: searchViewModel,
              libraryViewModel: libraryViewModel,
              authViewModel: authViewModel,
              initialIndex: 1,
              selectedGame: const Game(id: 1, name: 'Primeiro jogo'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => MainNavigationShell(
              igdbService: mockService,
              gameRepository: gameRepository,
              searchViewModel: searchViewModel,
              libraryViewModel: libraryViewModel,
              authViewModel: authViewModel,
              initialIndex: 1,
              selectedGame: const Game(id: 2, name: 'Jogo similar'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Pesquisa').last);
        await tester.pumpAndSettle();

        expect(find.byType(SearchView), findsOneWidget);
        expect(navigatorKey.currentState!.canPop(), isFalse);
        expect(find.text('Primeiro jogo'), findsNothing);
        expect(find.text('Jogo similar'), findsNothing);
      },
    );
  });
}

class MockBuildContext extends Mock implements BuildContext {}
