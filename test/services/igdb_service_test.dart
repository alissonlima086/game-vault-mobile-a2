import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/services/igdb_service.dart';

void main() {
  group('IgdbService', () {
    late IgdbService service;

    setUp(() {
      service = IgdbService();
    });

    test('rejeita termos com menos de 2 caracteres', () async {
      expect(() => service.searchGames('a'), throwsA(isA<IgdbException>()));
      expect(() => service.searchGames(' '), throwsA(isA<IgdbException>()));
    });

    test(
      'não inventa resultados quando o Supabase não está disponível',
      () async {
        await expectLater(
          service.searchGames('Mario'),
          throwsA(isA<IgdbException>()),
        );
        await expectLater(
          service.getDiscoverGames(),
          throwsA(isA<IgdbException>()),
        );
      },
    );

    test('uma lista de IDs vazia não exige conexão', () async {
      expect(await service.getGamesByIds(const []), isEmpty);
    });
  });
}
