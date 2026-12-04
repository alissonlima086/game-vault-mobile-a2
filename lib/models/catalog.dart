/// Modelos do catálogo de jogos e das informações extras da tela de detalhes.
library;

/// Opção de um filtro (gênero, plataforma, tema...), com o ID da IGDB.
class FilterOption {
  final int id;
  final String name;

  const FilterOption({required this.id, required this.name});

  factory FilterOption.fromJson(Map<String, dynamic> json) => FilterOption(
    id: (json['id'] as num).toInt(),
    name: json['name'] as String,
  );

  @override
  bool operator ==(Object other) =>
      other is FilterOption && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// Listas de opções disponíveis para filtrar o catálogo.
class CatalogFilterOptions {
  final List<FilterOption> genres;
  final List<FilterOption> platforms;
  final List<FilterOption> themes;
  final List<FilterOption> gameModes;
  final List<FilterOption> perspectives;
  final List<FilterOption> languages;

  const CatalogFilterOptions({
    this.genres = const [],
    this.platforms = const [],
    this.themes = const [],
    this.gameModes = const [],
    this.perspectives = const [],
    this.languages = const [],
  });

  bool get isEmpty =>
      genres.isEmpty &&
      platforms.isEmpty &&
      themes.isEmpty &&
      gameModes.isEmpty &&
      perspectives.isEmpty &&
      languages.isEmpty;

  factory CatalogFilterOptions.fromJson(Map<String, dynamic> json) {
    List<FilterOption> parse(String key) => [
      if (json[key] is List)
        for (final item in json[key] as List)
          if (item is Map && item['id'] is num && item['name'] is String)
            FilterOption.fromJson(Map<String, dynamic>.from(item)),
    ];

    return CatalogFilterOptions(
      genres: parse('genres'),
      platforms: parse('platforms'),
      themes: parse('themes'),
      gameModes: parse('game_modes'),
      perspectives: parse('perspectives'),
      languages: parse('languages'),
    );
  }
}

enum CatalogSort {
  popularity('popularity', 'Popularidade'),
  rating('rating', 'Melhor avaliados'),
  newest('newest', 'Mais recentes'),
  name('name', 'Nome (A-Z)');

  final String apiValue;
  final String label;

  const CatalogSort(this.apiValue, this.label);
}

/// Faixa de anos aceita pelo filtro de lançamento.
const int catalogMinYear = 1980;

/// Filtros aplicados à listagem do catálogo.
class CatalogFilters {
  final CatalogSort sort;
  final Set<int> genres;
  final Set<int> platforms;
  final Set<int> themes;
  final Set<int> gameModes;
  final Set<int> perspectives;
  final Set<int> languages;
  final int yearFrom;
  final int yearTo;

  const CatalogFilters({
    this.sort = CatalogSort.popularity,
    this.genres = const {},
    this.platforms = const {},
    this.themes = const {},
    this.gameModes = const {},
    this.perspectives = const {},
    this.languages = const {},
    this.yearFrom = catalogMinYear,
    required this.yearTo,
  });

  /// Filtros iniciais: sem restrições, até o ano informado.
  factory CatalogFilters.initial({required int maxYear}) =>
      CatalogFilters(yearTo: maxYear);

  CatalogFilters copyWith({
    CatalogSort? sort,
    Set<int>? genres,
    Set<int>? platforms,
    Set<int>? themes,
    Set<int>? gameModes,
    Set<int>? perspectives,
    Set<int>? languages,
    int? yearFrom,
    int? yearTo,
  }) => CatalogFilters(
    sort: sort ?? this.sort,
    genres: genres ?? this.genres,
    platforms: platforms ?? this.platforms,
    themes: themes ?? this.themes,
    gameModes: gameModes ?? this.gameModes,
    perspectives: perspectives ?? this.perspectives,
    languages: languages ?? this.languages,
    yearFrom: yearFrom ?? this.yearFrom,
    yearTo: yearTo ?? this.yearTo,
  );

  /// Quantidade de filtros ativos (não conta a ordenação).
  int activeCount({required int maxYear}) =>
      (genres.isEmpty ? 0 : 1) +
      (platforms.isEmpty ? 0 : 1) +
      (themes.isEmpty ? 0 : 1) +
      (gameModes.isEmpty ? 0 : 1) +
      (perspectives.isEmpty ? 0 : 1) +
      (languages.isEmpty ? 0 : 1) +
      (yearFrom != catalogMinYear || yearTo != maxYear ? 1 : 0);

  String get cacheKey => [
    sort.name,
    (genres.toList()..sort()).join(','),
    (platforms.toList()..sort()).join(','),
    (themes.toList()..sort()).join(','),
    (gameModes.toList()..sort()).join(','),
    (perspectives.toList()..sort()).join(','),
    (languages.toList()..sort()).join(','),
    yearFrom,
    yearTo,
  ].join('|');

  Map<String, dynamic> toJson({required int maxYear}) => {
    'sort': sort.apiValue,
    'genres': genres.toList(),
    'platforms': platforms.toList(),
    'themes': themes.toList(),
    'game_modes': gameModes.toList(),
    'perspectives': perspectives.toList(),
    'languages': languages.toList(),
    // Faixa total = sem filtro de ano.
    if (yearFrom != catalogMinYear) 'year_from': yearFrom,
    if (yearTo != maxYear) 'year_to': yearTo,
  };
}

/// Tempo médio para zerar o jogo, em segundos (fonte: IGDB / HowLongToBeat).
class TimeToBeat {
  final int? mainStory;
  final int? mainPlusExtras;
  final int? completionist;
  final int sampleSize;

  const TimeToBeat({
    this.mainStory,
    this.mainPlusExtras,
    this.completionist,
    this.sampleSize = 0,
  });

  bool get isEmpty =>
      mainStory == null && mainPlusExtras == null && completionist == null;

  factory TimeToBeat.fromJson(Map<String, dynamic> json) => TimeToBeat(
    mainStory: (json['hastily'] as num?)?.toInt(),
    mainPlusExtras: (json['normally'] as num?)?.toInt(),
    completionist: (json['completely'] as num?)?.toInt(),
    sampleSize: (json['count'] as num?)?.toInt() ?? 0,
  );

  /// Formata segundos como "12h 20m" (ou "45m" abaixo de uma hora).
  static String format(int seconds) {
    final totalMinutes = (seconds / 60).round();
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours == 0) return '${minutes}m';
    if (minutes == 0) return '${hours}h';
    return '${hours}h ${minutes}m';
  }
}

class GameVideo {
  final String youtubeId;
  final String name;

  const GameVideo({required this.youtubeId, required this.name});

  String get thumbnailUrl =>
      'https://img.youtube.com/vi/$youtubeId/hqdefault.jpg';
  String get watchUrl => 'https://www.youtube.com/watch?v=$youtubeId';
}

class GameSeries {
  final String name;
  final List<int> gameIds;

  const GameSeries({required this.name, this.gameIds = const []});
}

/// Informações extras de um jogo, carregadas só na tela de detalhes.
class GameExtras {
  final List<String> developers;
  final List<String> publishers;
  final List<String> gameModes;
  final List<String> themes;
  final List<String> perspectives;
  final List<String> languages;
  final List<String> screenshots;
  final List<GameVideo> videos;
  final GameSeries? series;
  final List<String> websites;
  final int ratingCount;
  final TimeToBeat? timeToBeat;

  const GameExtras({
    this.developers = const [],
    this.publishers = const [],
    this.gameModes = const [],
    this.themes = const [],
    this.perspectives = const [],
    this.languages = const [],
    this.screenshots = const [],
    this.videos = const [],
    this.series,
    this.websites = const [],
    this.ratingCount = 0,
    this.timeToBeat,
  });

  /// Tags exibidas sob o título: modos, perspectivas e temas.
  List<String> get tags => [...gameModes, ...perspectives, ...themes];

  /// Lojas reconhecidas a partir dos links oficiais do jogo.
  List<StoreLink> get stores {
    final result = <StoreLink>[];
    for (final url in websites) {
      final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
      final store = StoreLink.fromHost(host, url);
      if (store != null && !result.any((s) => s.name == store.name)) {
        result.add(store);
      }
    }
    return result;
  }

  factory GameExtras.fromJson(Map<String, dynamic> json) {
    List<String> strings(String key) => [
      if (json[key] is List)
        for (final item in json[key] as List)
          if (item is String && item.isNotEmpty) item,
    ];

    final series = json['series'];
    final beat = json['time_to_beat'];
    final timeToBeat = beat is Map
        ? TimeToBeat.fromJson(Map<String, dynamic>.from(beat))
        : null;

    return GameExtras(
      developers: strings('developers'),
      publishers: strings('publishers'),
      gameModes: strings('game_modes'),
      themes: strings('themes'),
      perspectives: strings('perspectives'),
      languages: strings('languages'),
      screenshots: strings('screenshots'),
      websites: strings('websites'),
      videos: [
        if (json['videos'] is List)
          for (final item in json['videos'] as List)
            if (item is Map && item['id'] is String)
              GameVideo(
                youtubeId: item['id'] as String,
                name: item['name'] as String? ?? 'Vídeo',
              ),
      ],
      series: series is Map && series['name'] is String
          ? GameSeries(
              name: series['name'] as String,
              gameIds: [
                if (series['game_ids'] is List)
                  for (final id in series['game_ids'] as List)
                    if (id is num) id.toInt(),
              ],
            )
          : null,
      ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
      timeToBeat: timeToBeat == null || timeToBeat.isEmpty ? null : timeToBeat,
    );
  }
}

/// Loja digital reconhecida a partir de um link do jogo.
class StoreLink {
  final String name;
  final String url;

  const StoreLink({required this.name, required this.url});

  static StoreLink? fromHost(String host, String url) {
    bool matches(String domain) => host == domain || host.endsWith('.$domain');

    if (matches('steampowered.com')) return StoreLink(name: 'Steam', url: url);
    if (matches('gog.com')) return StoreLink(name: 'GOG', url: url);
    if (matches('epicgames.com')) {
      return StoreLink(name: 'Epic Games', url: url);
    }
    if (matches('playstation.com')) {
      return StoreLink(name: 'PlayStation', url: url);
    }
    if (matches('xbox.com')) return StoreLink(name: 'Xbox', url: url);
    if (matches('nintendo.com')) return StoreLink(name: 'Nintendo', url: url);
    return null;
  }
}

/// Números agregados da comunidade do app para um jogo.
class CommunityStats {
  final int want;
  final int playing;
  final int played;
  final int owned;
  final int reviews;
  final double? averageRating;

  const CommunityStats({
    this.want = 0,
    this.playing = 0,
    this.played = 0,
    this.owned = 0,
    this.reviews = 0,
    this.averageRating,
  });

  factory CommunityStats.fromJson(Map<String, dynamic> json) => CommunityStats(
    want: (json['want_count'] as num?)?.toInt() ?? 0,
    playing: (json['playing_count'] as num?)?.toInt() ?? 0,
    played: (json['played_count'] as num?)?.toInt() ?? 0,
    owned: (json['owned_count'] as num?)?.toInt() ?? 0,
    reviews: (json['review_count'] as num?)?.toInt() ?? 0,
    averageRating: (json['avg_rating'] as num?)?.toDouble(),
  );
}

/// Avaliação pública escrita por um usuário.
class CommunityReview {
  final String userId;
  final String displayName;
  final String? avatarUrl;
  final int? rating;
  final String? notes;
  final String status;
  final DateTime? updatedAt;

  const CommunityReview({
    required this.userId,
    required this.displayName,
    this.avatarUrl,
    this.rating,
    this.notes,
    required this.status,
    this.updatedAt,
  });

  factory CommunityReview.fromJson(Map<String, dynamic> json) =>
      CommunityReview(
        userId: json['user_id']?.toString() ?? '',
        displayName: json['display_name'] as String? ?? 'Jogador',
        avatarUrl: json['avatar_url'] as String?,
        rating: (json['user_rating'] as num?)?.toInt(),
        notes: json['notes'] as String?,
        status: json['status'] as String? ?? '',
        updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
      );
}
