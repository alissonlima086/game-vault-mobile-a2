import 'package:flutter/material.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';
import '../services/services.dart';
import '../viewmodels/viewmodels.dart';
import '../views/views.dart';

/// Adicionando rotas especificas para as páginas
class AppRoutes {
  static const String home = '/';
  static const String search = '/search';
  static const String library = '/library';
  static const String details = '/details';
  static const String login = '/login';
}

/// Mapear as URLs e injetar ViewModels da aplicação
class AppRouter {
  static Widget _selectable(Widget child) => SelectionArea(child: child);

  static Route<dynamic> onGenerateRoute(
    RouteSettings settings, {
    required IIgdbService igdbService,
    required IGameRepository gameRepository,
    required SearchViewModel searchViewModel,
    required LibraryViewModel libraryViewModel,
    AuthViewModel? authViewModel,
  }) {
    final rawName = settings.name ?? AppRoutes.home;
    final uri = Uri.tryParse(rawName) ?? Uri(path: rawName);
    final path = uri.path.isEmpty ? AppRoutes.home : uri.path;

    switch (path) {
      case AppRoutes.login:
        final requestedRedirect = uri.queryParameters['redirect'];
        final redirectRoute =
            requestedRedirect != null &&
                requestedRedirect.startsWith('/') &&
                !requestedRedirect.startsWith('//') &&
                !requestedRedirect.startsWith(AppRoutes.login)
            ? requestedRedirect
            : AppRoutes.home;
        return MaterialPageRoute(
          settings: RouteSettings(name: rawName),
          builder: (context) => _selectable(
            LoginView(viewModel: authViewModel, redirectRoute: redirectRoute),
          ),
        );

      case AppRoutes.home:
      case '/home':
        return MaterialPageRoute(
          settings: const RouteSettings(name: AppRoutes.home),
          builder: (context) => _selectable(
            MainNavigationShell(
              igdbService: igdbService,
              gameRepository: gameRepository,
              searchViewModel: searchViewModel,
              libraryViewModel: libraryViewModel,
              authViewModel: authViewModel,
              initialIndex: 0,
            ),
          ),
        );

      case AppRoutes.search:
        return MaterialPageRoute(
          settings: const RouteSettings(name: AppRoutes.search),
          builder: (context) => _selectable(
            MainNavigationShell(
              igdbService: igdbService,
              gameRepository: gameRepository,
              searchViewModel: searchViewModel,
              libraryViewModel: libraryViewModel,
              authViewModel: authViewModel,
              initialIndex: 1,
            ),
          ),
        );

      case AppRoutes.library:
        return MaterialPageRoute(
          settings: const RouteSettings(name: AppRoutes.library),
          builder: (context) => _selectable(
            MainNavigationShell(
              igdbService: igdbService,
              gameRepository: gameRepository,
              searchViewModel: searchViewModel,
              libraryViewModel: libraryViewModel,
              authViewModel: authViewModel,
              initialIndex: 2,
            ),
          ),
        );

      case AppRoutes.details:
        Game? game;
        int? gameIdFromUrl;
        int sourceIndex = 0;
        if (settings.arguments is Game) {
          game = settings.arguments as Game;
        } else if (settings.arguments is Map) {
          final map = settings.arguments as Map;
          if (map['game'] is Game) {
            game = map['game'] as Game;
          }
          if (map['sourceIndex'] is int) {
            sourceIndex = map['sourceIndex'] as int;
          }
        } else if (uri.queryParameters.containsKey('id')) {
          gameIdFromUrl = int.tryParse(uri.queryParameters['id']!);
        }

        if (game == null && gameIdFromUrl != null) {
          return MaterialPageRoute(
            settings: RouteSettings(
              name: '${AppRoutes.details}?id=$gameIdFromUrl',
            ),
            builder: (context) => _selectable(
              _GameDetailsRouteLoader(
                gameId: gameIdFromUrl!,
                sourceIndex: sourceIndex,
                igdbService: igdbService,
                gameRepository: gameRepository,
                searchViewModel: searchViewModel,
                libraryViewModel: libraryViewModel,
                authViewModel: authViewModel,
              ),
            ),
          );
        }

        if (game == null) {
          return MaterialPageRoute(
            settings: const RouteSettings(name: AppRoutes.home),
            builder: (context) => _selectable(
              MainNavigationShell(
                igdbService: igdbService,
                gameRepository: gameRepository,
                searchViewModel: searchViewModel,
                libraryViewModel: libraryViewModel,
                authViewModel: authViewModel,
                initialIndex: 0,
              ),
            ),
          );
        }

        return MaterialPageRoute(
          settings: RouteSettings(
            name: '${AppRoutes.details}?id=${game.id}',
            arguments: settings.arguments ?? game,
          ),
          builder: (context) => _selectable(
            MainNavigationShell(
              igdbService: igdbService,
              gameRepository: gameRepository,
              searchViewModel: searchViewModel,
              libraryViewModel: libraryViewModel,
              authViewModel: authViewModel,
              initialIndex: sourceIndex,
              selectedGame: game,
            ),
          ),
        );

      default:
        return MaterialPageRoute(
          settings: const RouteSettings(name: AppRoutes.home),
          builder: (context) => _selectable(
            MainNavigationShell(
              igdbService: igdbService,
              gameRepository: gameRepository,
              searchViewModel: searchViewModel,
              libraryViewModel: libraryViewModel,
              authViewModel: authViewModel,
              initialIndex: 0,
            ),
          ),
        );
    }
  }
}

/// Resolve os dados completos quando a tela de detalhes é aberta diretamente
/// pela URL, situação em que não existe um objeto [Game] em memória.
class _GameDetailsRouteLoader extends StatefulWidget {
  final int gameId;
  final int sourceIndex;
  final IIgdbService igdbService;
  final IGameRepository gameRepository;
  final SearchViewModel searchViewModel;
  final LibraryViewModel libraryViewModel;
  final AuthViewModel? authViewModel;

  const _GameDetailsRouteLoader({
    required this.gameId,
    required this.sourceIndex,
    required this.igdbService,
    required this.gameRepository,
    required this.searchViewModel,
    required this.libraryViewModel,
    required this.authViewModel,
  });

  @override
  State<_GameDetailsRouteLoader> createState() =>
      _GameDetailsRouteLoaderState();
}

class _GameDetailsRouteLoaderState extends State<_GameDetailsRouteLoader> {
  Game? _game;
  Object? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadGame();
  }

  Future<void> _loadGame() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      Game? resolvedGame;
      Object? serviceError;

      try {
        final games = await widget.igdbService.getGamesByIds([widget.gameId]);
        for (final game in games) {
          if (game.id == widget.gameId) {
            resolvedGame = game;
            break;
          }
        }
      } catch (error) {
        serviceError = error;
      }

      resolvedGame ??= (await widget.gameRepository.getGameById(widget.gameId))
          ?.game;

      if (resolvedGame == null) {
        throw serviceError ?? StateError('Jogo não encontrado.');
      }

      if (!mounted) return;
      setState(() {
        _game = resolvedGame;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_game != null) {
      return MainNavigationShell(
        igdbService: widget.igdbService,
        gameRepository: widget.gameRepository,
        searchViewModel: widget.searchViewModel,
        libraryViewModel: widget.libraryViewModel,
        authViewModel: widget.authViewModel,
        initialIndex: widget.sourceIndex,
        selectedGame: _game,
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Detalhes do jogo')),
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'Não foi possível carregar os dados do jogo.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _error == null ? null : _loadGame,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Shell principal responsivo com navegação inferior e sincronização de rotas com a barra de URL.
class MainNavigationShell extends StatefulWidget {
  final IIgdbService igdbService;
  final IGameRepository gameRepository;
  final IAuthService? authService;
  final AuthViewModel? authViewModel;
  final SearchViewModel? searchViewModel;
  final LibraryViewModel? libraryViewModel;
  final int initialIndex;
  final Game? selectedGame;

  const MainNavigationShell({
    super.key,
    required this.igdbService,
    required this.gameRepository,
    this.authService,
    this.authViewModel,
    this.searchViewModel,
    this.libraryViewModel,
    this.initialIndex = 0,
    this.selectedGame,
  });

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  late int _currentIndex;
  late final SearchViewModel _searchViewModel;
  late final LibraryViewModel _libraryViewModel;
  GameDetailsViewModel? _detailsViewModel;
  AuthViewModel? _authViewModel;
  bool _ownsSearchViewModel = false;
  bool _ownsLibraryViewModel = false;
  bool _ownsAuthViewModel = false;
  bool _attachedAuthListener = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;

    if (widget.searchViewModel != null) {
      _searchViewModel = widget.searchViewModel!;
    } else {
      _searchViewModel = SearchViewModel(service: widget.igdbService);
      _ownsSearchViewModel = true;
    }

    if (widget.libraryViewModel != null) {
      _libraryViewModel = widget.libraryViewModel!;
    } else {
      _libraryViewModel = LibraryViewModel(repo: widget.gameRepository);
      _ownsLibraryViewModel = true;
    }

    if (widget.authViewModel != null) {
      _authViewModel = widget.authViewModel;
    } else if (widget.authService != null) {
      _authViewModel = AuthViewModel(authService: widget.authService!);
      _ownsAuthViewModel = true;
    }

    if (_authViewModel != null &&
        (_ownsAuthViewModel || _ownsLibraryViewModel)) {
      _libraryViewModel.updateCurrentUser(_authViewModel!.currentUser?.id);
      _authViewModel!.addListener(_onAuthChanged);
      _attachedAuthListener = true;
    }

    if (widget.selectedGame != null) {
      _detailsViewModel = GameDetailsViewModel(
        game: widget.selectedGame!,
        repo: widget.gameRepository,
        igdbService: widget.igdbService,
        isAuthenticatedCheck: _authViewModel != null
            ? () => _authViewModel!.isAuthenticated
            : null,
      );
    }
  }

  void _onAuthChanged() {
    _libraryViewModel.updateCurrentUser(
      _authViewModel?.currentUser?.id,
      reload: true,
    );
  }

  @override
  void didUpdateWidget(MainNavigationShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != _currentIndex) {
      setState(() {
        _currentIndex = widget.initialIndex;
      });
    }

    if (widget.selectedGame != oldWidget.selectedGame) {
      if (widget.selectedGame != null) {
        _detailsViewModel?.dispose();
        _detailsViewModel = GameDetailsViewModel(
          game: widget.selectedGame!,
          repo: widget.gameRepository,
          igdbService: widget.igdbService,
          isAuthenticatedCheck: _authViewModel != null
              ? () => _authViewModel!.isAuthenticated
              : null,
        );
      } else {
        _detailsViewModel?.dispose();
        _detailsViewModel = null;
      }
    }
  }

  @override
  void dispose() {
    _detailsViewModel?.dispose();
    if (_attachedAuthListener) {
      _authViewModel?.removeListener(_onAuthChanged);
    }
    if (_ownsAuthViewModel) {
      _authViewModel?.dispose();
    }
    if (_ownsSearchViewModel) {
      _searchViewModel.dispose();
    }
    if (_ownsLibraryViewModel) {
      _libraryViewModel.dispose();
    }
    super.dispose();
  }

  void _navigateToLogin() {
    final String redirectRoute;
    if (widget.selectedGame != null) {
      redirectRoute = '${AppRoutes.details}?id=${widget.selectedGame!.id}';
    } else if (_currentIndex == 2) {
      redirectRoute = AppRoutes.library;
    } else if (_currentIndex == 1) {
      redirectRoute = AppRoutes.search;
    } else {
      redirectRoute = AppRoutes.home;
    }
    Navigator.of(context).pushNamed(
      '${AppRoutes.login}?redirect=${Uri.encodeQueryComponent(redirectRoute)}',
    );
  }

  void _navigateToDetails(Game game) {
    Navigator.of(context).pushNamed(
      '${AppRoutes.details}?id=${game.id}',
      arguments: {'game': game, 'sourceIndex': _currentIndex},
    );
  }

  void _onDestinationSelected(int index) {
    if (widget.selectedGame != null) {
      if (index == _currentIndex && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
        return;
      }
      switch (index) {
        case 0:
          Navigator.of(context)
              .pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
          break;
        case 1:
          Navigator.of(context)
              .pushNamedAndRemoveUntil(AppRoutes.search, (route) => false);
          break;
        case 2:
          Navigator.of(context)
              .pushNamedAndRemoveUntil(AppRoutes.library, (route) => false);
          break;
      }
      return;
    }

    if (index == _currentIndex) return;
    switch (index) {
      case 0:
        Navigator.of(context).pushReplacementNamed(AppRoutes.home);
        break;
      case 1:
        Navigator.of(context).pushReplacementNamed(AppRoutes.search);
        break;
      case 2:
        Navigator.of(context).pushReplacementNamed(AppRoutes.library);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (widget.selectedGame != null && _detailsViewModel != null) {
      content = GameDetailsView(
        viewModel: _detailsViewModel!,
        authViewModel: _authViewModel,
        onSelectSimilarGame: _navigateToDetails,
        onNavigateToLogin: _navigateToLogin,
      );
    } else {
      final screens = [
        HomeView(
          libraryViewModel: _libraryViewModel,
          igdbService: widget.igdbService,
          authViewModel: _authViewModel,
          onNavigateToSearch: () =>
              Navigator.of(context).pushReplacementNamed(AppRoutes.search),
          onNavigateToLibrary: () =>
              Navigator.of(context).pushReplacementNamed(AppRoutes.library),
          onNavigateToLogin: _navigateToLogin,
          onGameSelected: _navigateToDetails,
        ),
        SearchView(
          viewModel: _searchViewModel,
          onGameSelected: _navigateToDetails,
        ),
        LibraryView(
          viewModel: _libraryViewModel,
          authViewModel: _authViewModel,
          onGameSelected: _navigateToDetails,
          onNavigateToSearch: () =>
              Navigator.of(context).pushReplacementNamed(AppRoutes.search),
          onNavigateToLogin: _navigateToLogin,
        ),
      ];
      content = screens[_currentIndex];
    }

    return Scaffold(
      body: content,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'Pesquisa',
          ),
          NavigationDestination(
            icon: Icon(Icons.collections_bookmark_outlined),
            selectedIcon: Icon(Icons.collections_bookmark),
            label: 'Biblioteca',
          ),
        ],
      ),
    );
  }
}
