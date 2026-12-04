import 'package:flutter/material.dart';

import '../../models/game.dart';

/// Largura e altura padrão dos cartões de capa nos carrosséis.
const double kPosterWidth = 148;
const double kPosterHeight = 222;

/// Cartão de capa com o título sobre um gradiente escuro.
///
/// [topLeft] e [topRight] aceitam selos (status, favorito) e [trailing]
/// fica ao lado do subtítulo (ex.: avaliação pessoal).
class GamePosterCard extends StatefulWidget {
  final Game game;
  final VoidCallback? onTap;
  final String? subtitle;
  final Widget? topLeft;
  final Widget? topRight;
  final Widget? trailing;
  final double width;

  /// Mostra a capa limpa e, ao passar o mouse, escurece e desfoca a imagem
  /// revelando título e subtítulo no centro. Em telas touch (sem hover) o
  /// título continua visível na base, como no cartão padrão.
  final bool revealOnHover;

  const GamePosterCard({
    super.key,
    required this.game,
    this.onTap,
    this.subtitle,
    this.topLeft,
    this.topRight,
    this.trailing,
    this.width = kPosterWidth,
    this.revealOnHover = false,
  });

  @override
  State<GamePosterCard> createState() => _GamePosterCardState();
}

class _GamePosterCardState extends State<GamePosterCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final game = widget.game;
    final subtitle = widget.subtitle;
    final trailing = widget.trailing;
    final isDesktop = switch (Theme.of(context).platform) {
      TargetPlatform.linux ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => true,
      _ => false,
    };
    final reveal = widget.revealOnHover && isDesktop;

    // O destaque muda só borda, sombra e o zoom da imagem dentro do recorte,
    // para não deslocar o layout ao redor.
    return RepaintBoundary(
      child: MouseRegion(
        cursor: widget.onTap != null
            ? SystemMouseCursors.click
            : MouseCursor.defer,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOut,
          width: widget.width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _hovered
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
            ),
            boxShadow: [
              if (_hovered && !reveal)
                BoxShadow(
                  color: colorScheme.primary.withAlpha(70),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Material(
              color: colorScheme.surfaceContainerHigh,
              child: InkWell(
                onTap: widget.onTap,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: _hovered && !reveal ? 1.06 : 1,
                      duration: duration,
                      curve: Curves.easeOut,
                      child: game.coverUrl != null
                          ? Image.network(
                              game.coverUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const CoverPlaceholder(),
                            )
                          : const CoverPlaceholder(),
                    ),
                    // Gradiente para garantir contraste do texto sobre a capa.
                    if (!reveal)
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0.45, 1],
                            colors: [Colors.transparent, Color(0xE6000000)],
                          ),
                        ),
                      ),
                    if (widget.topLeft != null)
                      Positioned(top: 8, left: 8, child: widget.topLeft!),
                    if (widget.topRight != null)
                      Positioned(top: 8, right: 8, child: widget.topRight!),
                    if (reveal)
                      Positioned.fill(
                        child: _HoverReveal(
                          visible: _hovered,
                          duration: duration,
                          title: game.name,
                          subtitle: subtitle,
                        ),
                      ),
                    if (!reveal)
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 10,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              game.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                height: 1.2,
                              ),
                            ),
                            if (subtitle != null || trailing != null) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  if (subtitle != null)
                                    Expanded(
                                      child: Text(
                                        subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFFD4D4E0),
                                          fontSize: 11,
                                        ),
                                      ),
                                    )
                                  else
                                    const Spacer(),
                                  ?trailing,
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Selo escuro e compacto para sobrepor na capa.
class CoverBadge extends StatelessWidget {
  final Widget child;

  const CoverBadge({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(190),
        borderRadius: BorderRadius.circular(8),
      ),
      child: child,
    );
  }
}

/// Fundo exibido quando o jogo não tem capa ou a imagem falha.
class CoverPlaceholder extends StatelessWidget {
  const CoverPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colorScheme.primary.withAlpha(60),
            colorScheme.surfaceContainerHighest,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.videogame_asset_outlined,
          size: 40,
          color: colorScheme.onSurfaceVariant.withAlpha(140),
        ),
      ),
    );
  }
}

/// Lista horizontal de cartões.
class GameCarousel extends StatelessWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double height;

  const GameCarousel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.height = kPosterHeight,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) =>
            StaggeredEntrance(index: index, child: itemBuilder(context, index)),
      ),
    );
  }
}

/// Placeholder pulsante exibido enquanto as capas carregam.
class SkeletonCarousel extends StatefulWidget {
  final int count;

  const SkeletonCarousel({super.key, this.count = 4});

  @override
  State<SkeletonCarousel> createState() => _SkeletonCarouselState();
}

class _SkeletonCarouselState extends State<SkeletonCarousel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respeita a preferência de reduzir movimento.
    if (MediaQuery.of(context).disableAnimations) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Semantics(
      label: 'Carregando jogos',
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.45, end: 1).animate(_controller),
        child: GameCarousel(
          itemCount: widget.count,
          itemBuilder: (_, _) => Container(
            width: kPosterWidth,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
    );
  }
}

/// Entrada com fade e leve subida, atrasada conforme a posição do item.
///
/// Usa um único `TweenAnimationBuilder` com `Interval`, sem timers, para não
/// deixar trabalho pendente nos testes de widget.
class StaggeredEntrance extends StatelessWidget {
  final int index;
  final Widget child;

  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
  });

  static const int _stepMs = 55;
  static const int _baseMs = 320;
  static const int _maxSteps = 8;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;

    final delay = _stepMs * index.clamp(0, _maxSteps);
    final total = _baseMs + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Cartão de ação que completa linhas com poucos jogos.
class AddGameCard extends StatefulWidget {
  final VoidCallback onTap;
  final String label;

  const AddGameCard({
    super.key,
    required this.onTap,
    this.label = 'Adicionar jogo',
  });

  @override
  State<AddGameCard> createState() => _AddGameCardState();
}

class _AddGameCardState extends State<AddGameCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final duration = MediaQuery.of(context).disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: duration,
            width: kPosterWidth,
            decoration: BoxDecoration(
              color: _hovered
                  ? colorScheme.primary.withAlpha(30)
                  : colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _hovered
                    ? colorScheme.primary
                    : colorScheme.outlineVariant,
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.primary.withAlpha(40),
                  ),
                  child: Icon(Icons.add, color: colorScheme.primary, size: 26),
                ),
                const SizedBox(height: 12),
                ExcludeSemantics(
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                ExcludeSemantics(
                  child: Text(
                    'Buscar na IGDB',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Camada com degradê escuro e título/data na base, que aparece no hover.
/// Sem blur: só opacidade sobre um degradê, que é barato de pintar.
class _HoverReveal extends StatelessWidget {
  final bool visible;
  final Duration duration;
  final String title;
  final String? subtitle;

  const _HoverReveal({
    required this.visible,
    required this.duration,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: duration,
        curve: Curves.easeOut,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.2, 1],
              colors: [Color(0x33000000), Color(0xF2000000)],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    height: 1.2,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 13,
                        color: Color(0xFFD4D4E0),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          color: Color(0xFFD4D4E0),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
