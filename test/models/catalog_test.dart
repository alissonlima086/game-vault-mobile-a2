import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/models/catalog.dart';

void main() {
  group('TimeToBeat.format', () {
    test('formata horas e minutos', () {
      expect(TimeToBeat.format(12 * 3600 + 20 * 60), '12h 20m');
    });
    test('omite minutos zerados e horas zeradas', () {
      expect(TimeToBeat.format(3 * 3600), '3h');
      expect(TimeToBeat.format(45 * 60), '45m');
    });
  });

  group('CatalogFilters', () {
    test('não envia ano quando a faixa está completa', () {
      final json = CatalogFilters.initial(maxYear: 2026).toJson(maxYear: 2026);
      expect(json.containsKey('year_from'), isFalse);
      expect(json.containsKey('year_to'), isFalse);
      expect(json['sort'], 'popularity');
    });

    test('envia ano e conta filtros ativos', () {
      final filters = CatalogFilters.initial(maxYear: 2026)
          .copyWith(yearFrom: 2010, genres: {5, 12});
      final json = filters.toJson(maxYear: 2026);
      expect(json['year_from'], 2010);
      expect(json['genres'], containsAll([5, 12]));
      expect(filters.activeCount(maxYear: 2026), 2);
    });
  });

  group('GameExtras.fromJson', () {
    final extras = GameExtras.fromJson({
      'developers': ['EA Vancouver'],
      'publishers': ['EA Sports'],
      'game_modes': ['Single player'],
      'perspectives': ['Third person'],
      'themes': ['Sport'],
      'screenshots': ['https://img/1.jpg'],
      'videos': [
        {'id': 'abc123XYZ', 'name': 'Trailer'},
      ],
      'series': {
        'name': 'FC',
        'game_ids': [1, 2],
      },
      'websites': [
        'https://store.steampowered.com/app/1',
        'https://example.com/x',
        'https://www.playstation.com/games/x',
      ],
      'rating_count': 849,
      'time_to_beat': {
        'hastily': 44400,
        'normally': 81180,
        'completely': null,
        'count': 198,
      },
    });

    test('lê campos básicos e tags', () {
      expect(extras.developers, ['EA Vancouver']);
      expect(extras.tags, ['Single player', 'Third person', 'Sport']);
      expect(extras.series?.gameIds, [1, 2]);
      expect(extras.videos.single.watchUrl, contains('abc123XYZ'));
    });

    test('reconhece só lojas conhecidas', () {
      expect(extras.stores.map((s) => s.name), ['Steam', 'PlayStation']);
    });

    test('tempo para zerar ignora valores ausentes', () {
      expect(extras.timeToBeat?.mainStory, 44400);
      expect(extras.timeToBeat?.completionist, isNull);
      expect(extras.timeToBeat?.sampleSize, 198);
    });

    test('tempo vazio vira null', () {
      final empty = GameExtras.fromJson({
        'time_to_beat': {'count': 0},
      });
      expect(empty.timeToBeat, isNull);
    });
  });

  test('CommunityStats.fromJson converte contagens', () {
    final stats = CommunityStats.fromJson({
      'want_count': 3055,
      'playing_count': 7632,
      'played_count': 12301,
      'review_count': 849,
      'avg_rating': 7.5,
    });
    expect(stats.want, 3055);
    expect(stats.played, 12301);
    expect(stats.averageRating, 7.5);
  });
}
