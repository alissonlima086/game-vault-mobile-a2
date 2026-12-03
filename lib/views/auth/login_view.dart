import 'package:flutter/material.dart';

import '../../viewmodels/auth_viewmodel.dart';

class LoginView extends StatefulWidget {
  final AuthViewModel? viewModel;
  final String redirectRoute;

  const LoginView({
    super.key,
    required this.viewModel,
    required this.redirectRoute,
  });

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  bool _redirecting = false;
  final ChangeNotifier _fallbackListenable = ChangeNotifier();

  @override
  void initState() {
    super.initState();
    widget.viewModel?.addListener(_onAuthChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onAuthChanged());
  }

  @override
  void didUpdateWidget(LoginView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel?.removeListener(_onAuthChanged);
      widget.viewModel?.addListener(_onAuthChanged);
    }
  }

  @override
  void dispose() {
    widget.viewModel?.removeListener(_onAuthChanged);
    _fallbackListenable.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    if (!mounted || _redirecting || widget.viewModel?.isAuthenticated != true) {
      return;
    }
    _redirecting = true;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(widget.redirectRoute, (route) => false);
  }

  void _goHome() {
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Voltar ao início',
          onPressed: _goHome,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Entrar'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              color: colors.surfaceContainerHigh,
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: ListenableBuilder(
                  listenable: vm ?? _fallbackListenable,
                  builder: (context, _) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 34,
                        backgroundColor: colors.primaryContainer,
                        child: Icon(
                          Icons.videogame_asset,
                          size: 36,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Entre no ZVault',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Crie logs, favorite jogos, avalie e mantenha sua biblioteca sincronizada.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                      if (vm?.status == AuthStatus.error &&
                          vm?.errorMessage != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          vm!.errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.error),
                        ),
                      ],
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed:
                              vm == null ||
                                  vm.status == AuthStatus.authenticating
                              ? null
                              : vm.signInWithGoogle,
                          icon: vm?.status == AuthStatus.authenticating
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.login),
                          label: Text(
                            vm == null
                                ? 'Autenticação indisponível'
                                : vm.status == AuthStatus.authenticating
                                ? 'Conectando...'
                                : 'Entrar com Google',
                          ),
                        ),
                      ),
                      if (vm?.status == AuthStatus.authenticating)
                        TextButton(
                          onPressed: vm!.cancelAuthentication,
                          child: const Text('Cancelar'),
                        ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _goHome,
                        child: const Text('Continuar explorando sem entrar'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
