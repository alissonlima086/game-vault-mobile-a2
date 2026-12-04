import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/catalog.dart';
import '../../models/game.dart';
import '../widgets/profile_menu_button.dart';

/// Abre um link externo no navegador; ignora falhas silenciosamente.
Future<void> openExternalLink(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Faixa de números: nota, quero jogar, jogaram, jogando e avaliações.
class StatsRow extends StatelessWidget {
  final Game game;
  final CommunityStats stats;

  const StatsRow({super.key, required this.game, required this.stats});

  @override
  Widget build(BuildContext context) {
    // A IGDB usa escala de 0 a 100; mostramos de 0 a 10 como a comunidade.
    final igdbScore = game.rating == null
        ? null
        : (game.rating! / 10).toStringAsFixed(1);
    final communityScore = stats.averageRating?.toStringAsFixed(1);

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        if (igdbScore != null)
          _StatBox(
            icon: Icons.query_stats,
            value: igdbScore,
            label: 'nota IGDB',
          ),
        if (communityScore != null)
          _StatBox(
            icon: Icons.star_rounded,
            value: communityScore,
            label: 'nota ZVault',
            highlight: true,
          ),
        if (stats.want > 0) _StatBox(value: '${stats.want}', label: 'querem'),
        if (stats.played > 0)
          _StatBox(value: '${stats.played}', label: 'jogaram'),
        if (stats.playing > 0)
          _StatBox(value: '${stats.playing}', label: 'jogando'),
        if (stats.reviews > 0)
          _StatBox(value: '${stats.reviews}', label: 'avaliações'),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  final IconData? icon;
  final String value;
  final String label;
  final bool highlight;

  const _StatBox({
    this.icon,
    required this.value,
    required this.label,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 84),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlight ? colorScheme.tertiary : colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 20,
              color: highlight ? colorScheme.tertiary : colorScheme.primary,
            ),
            const SizedBox(width: 8),
          ],
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Desenvolvedora e publicadora.
class CompaniesCard extends StatelessWidget {
  final List<String> developers;
  final List<String> publishers;

  const CompaniesCard({
    super.key,
    required this.developers,
    required this.publishers,
  });

  @override
  Widget build(BuildContext context) {
    if (developers.isEmpty && publishers.isEmpty) {
      return const SizedBox.shrink();
    }
    final colorScheme = Theme.of(context).colorScheme;

    Widget column(String title, List<String> names) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            names.isEmpty ? '—' : names.join(', '),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          column('Desenvolvedora', developers),
          const SizedBox(width: 16),
          column('Publicadora', publishers),
        ],
      ),
    );
  }
}

/// Modos de jogo, perspectivas e temas como etiquetas.
class TagsSection extends StatelessWidget {
  final List<String> tags;

  const TagsSection({super.key, required this.tags});

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Tags'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tag in tags)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Text(tag, style: const TextStyle(fontSize: 12.5)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Tempo médio para zerar o jogo.
class TimeToBeatCard extends StatelessWidget {
  final TimeToBeat timeToBeat;

  const TimeToBeatCard({super.key, required this.timeToBeat});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    Widget row(IconData icon, String label, int? seconds) {
      if (seconds == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 20, color: colorScheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(child: Text(label)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                TimeToBeat.format(seconds),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Tempo para zerar'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              row(Icons.timelapse, 'História principal', timeToBeat.mainStory),
              row(
                Icons.contrast,
                'História + extras',
                timeToBeat.mainPlusExtras,
              ),
              row(Icons.circle, '100% completo', timeToBeat.completionist),
              if (timeToBeat.sampleSize > 0)
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Baseado em ${timeToBeat.sampleSize} respostas',
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Lojas oficiais e série do jogo.
class StoresAndSeries extends StatelessWidget {
  final List<StoreLink> stores;
  final GameSeries? series;
  final List<Game> seriesGames;
  final ValueChanged<Game>? onGameSelected;

  const StoresAndSeries({
    super.key,
    required this.stores,
    required this.series,
    required this.seriesGames,
    this.onGameSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (stores.isEmpty && seriesGames.isEmpty) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (stores.isNotEmpty) ...[
          const SectionTitle('Onde comprar'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final store in stores)
                OutlinedButton.icon(
                  onPressed: () => openExternalLink(store.url),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: Text(store.name),
                ),
            ],
          ),
          const SizedBox(height: 24),
        ],
        if (seriesGames.isNotEmpty) ...[
          SectionTitle('Série: ${series?.name ?? ''}'),
          SizedBox(
            height: 150,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: seriesGames.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final game = seriesGames[index];
                return Tooltip(
                  message: game.name,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onGameSelected == null
                        ? null
                        : () => onGameSelected!(game),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: AspectRatio(
                        aspectRatio: 3 / 4,
                        child: game.coverUrl != null
                            ? Image.network(
                                game.coverUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => ColoredBox(
                                  color: colorScheme.surfaceContainerHighest,
                                ),
                              )
                            : ColoredBox(
                                color: colorScheme.surfaceContainerHighest,
                              ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// Abas de capturas de tela e vídeos.
class MediaSection extends StatefulWidget {
  final List<String> screenshots;
  final List<GameVideo> videos;

  const MediaSection({
    super.key,
    required this.screenshots,
    required this.videos,
  });

  @override
  State<MediaSection> createState() => _MediaSectionState();
}

class _MediaSectionState extends State<MediaSection> {
  bool _showVideos = false;

  void _openScreenshot(String url) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                tooltip: 'Fechar',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasShots = widget.screenshots.isNotEmpty;
    final hasVideos = widget.videos.isNotEmpty;
    if (!hasShots && !hasVideos) return const SizedBox.shrink();

    final showVideos = _showVideos ? hasVideos : !hasShots;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            if (hasShots)
              ChoiceChip(
                label: const Text('Capturas de tela'),
                selected: !showVideos,
                onSelected: (_) => setState(() => _showVideos = false),
              ),
            if (hasVideos)
              ChoiceChip(
                label: const Text('Vídeos'),
                selected: showVideos,
                onSelected: (_) => setState(() => _showVideos = true),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: showVideos
                ? widget.videos.length
                : widget.screenshots.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final String imageUrl;
              final VoidCallback onTap;
              final bool isVideo = showVideos;
              if (showVideos) {
                final video = widget.videos[index];
                imageUrl = video.thumbnailUrl;
                onTap = () => openExternalLink(video.watchUrl);
              } else {
                imageUrl = widget.screenshots[index];
                onTap = () => _openScreenshot(imageUrl);
              }

              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onTap,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: colorScheme.surfaceContainerHighest,
                          ),
                        ),
                        if (isVideo)
                          const Center(
                            child: Icon(
                              Icons.play_circle_fill,
                              size: 44,
                              color: Colors.white,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Avaliações públicas da comunidade.
class ReviewsSection extends StatelessWidget {
  final List<CommunityReview> reviews;
  final bool loading;

  const ReviewsSection({
    super.key,
    required this.reviews,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    Widget body;
    if (loading && reviews.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (reviews.isEmpty) {
      body = Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(
              Icons.rate_review_outlined,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Ainda não há avaliações públicas. Toque em "Avaliar jogo", '
                'ative "Publicar minha avaliação" e seja o primeiro.',
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      );
    } else {
      body = LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 620 ? 2 : 1;
          final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final review in reviews)
                SizedBox(
                  width: width,
                  child: ReviewCard(review: review),
                ),
            ],
          );
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [const SectionTitle('Avaliações'), body],
    );
  }
}

class ReviewCard extends StatelessWidget {
  final CommunityReview review;

  const ReviewCard({super.key, required this.review});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final status = GameStatus.fromString(review.status);
    final initial = review.displayName.isNotEmpty
        ? review.displayName[0].toUpperCase()
        : 'J';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UserAvatar(url: review.avatarUrl, size: 40, initial: initial),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  review.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              if (review.rating != null) ...[
                const Icon(Icons.star_rounded, size: 18, color: Colors.amber),
                const SizedBox(width: 4),
                Text(
                  '${review.rating}/10',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ],
          ),
          if (review.notes != null) ...[
            const SizedBox(height: 12),
            Text(
              review.notes!,
              style: TextStyle(
                height: 1.4,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (review.updatedAt != null)
                Text(
                  DateFormat('dd/MM/yyyy').format(review.updatedAt!.toLocal()),
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              const Spacer(),
              Icon(status.icon, size: 15, color: status.color),
              const SizedBox(width: 4),
              Text(
                status.label,
                style: TextStyle(fontSize: 12, color: status.color),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
