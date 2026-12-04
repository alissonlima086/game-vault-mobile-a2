import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/models/catalog.dart';
import 'package:mobile_a2/models/game.dart';
import 'package:mobile_a2/views/game_details/details_sections.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('StatsRow mostra notas e contagens da comunidade', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const StatsRow(
          game: Game(id: 1, name: 'FC 27', rating: 75),
          stats: CommunityStats(
            want: 3055,
            played: 12301,
            playing: 7632,
            reviews: 849,
            averageRating: 8.2,
          ),
        ),
      ),
    );

    expect(find.text('7.5'), findsOneWidget); // 75/100 -> 7.5
    expect(find.text('8.2'), findsOneWidget);
    expect(find.text('3055'), findsOneWidget);
    expect(find.text('12301'), findsOneWidget);
    expect(find.text('849'), findsOneWidget);
  });

  testWidgets('TimeToBeatCard formata as durações', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const TimeToBeatCard(
          timeToBeat: TimeToBeat(
            mainStory: 12 * 3600 + 20 * 60,
            completionist: 24 * 3600 + 60,
            sampleSize: 198,
          ),
        ),
      ),
    );

    expect(find.text('12h 20m'), findsOneWidget);
    expect(find.text('24h 1m'), findsOneWidget);
    expect(find.text('Baseado em 198 respostas'), findsOneWidget);
    // Sem dado para "história + extras": a linha não aparece.
    expect(find.text('História + extras'), findsNothing);
  });

  testWidgets('ReviewsSection lista avaliações públicas', (tester) async {
    await tester.pumpWidget(
      _wrap(
        ReviewsSection(
          loading: false,
          reviews: [
            CommunityReview(
              userId: 'u1',
              displayName: 'Ana',
              rating: 9,
              notes: 'Melhor história que já joguei',
              status: 'completed',
              updatedAt: DateTime(2026, 9, 14),
            ),
          ],
        ),
      ),
    );

    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('9/10'), findsOneWidget);
    expect(find.text('Melhor história que já joguei'), findsOneWidget);
    expect(find.text('14/09/2026'), findsOneWidget);
    expect(find.text('Concluído'), findsOneWidget);
  });

  testWidgets('ReviewsSection vazia convida a publicar', (tester) async {
    await tester.pumpWidget(
      _wrap(const ReviewsSection(reviews: [], loading: false)),
    );
    expect(find.textContaining('seja o primeiro'), findsOneWidget);
  });
}
