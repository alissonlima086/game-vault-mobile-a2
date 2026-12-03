import 'package:flutter/material.dart';

/// Exibe a avaliação pessoal armazenada de 1 a 10 como 0,5 a 5 estrelas.
class StarRatingDisplay extends StatelessWidget {
  final int rating;
  final double iconSize;
  final bool showValue;

  const StarRatingDisplay({
    super.key,
    required this.rating,
    this.iconSize = 18,
    this.showValue = true,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...List.generate(5, (index) {
          final starValue = (index + 1) * 2;
          final icon = rating >= starValue
              ? Icons.star_rounded
              : rating == starValue - 1
              ? Icons.star_half_rounded
              : Icons.star_border_rounded;
          return Icon(icon, size: iconSize, color: Colors.amber.shade700);
        }),
        if (showValue) ...[
          const SizedBox(width: 6),
          Text(
            (rating / 2).toStringAsFixed(1).replaceFirst('.', ','),
            style: TextStyle(
              fontSize: iconSize * 0.72,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

/// Seletor acessível de cinco estrelas com passos de meia estrela.
class StarRatingInput extends StatelessWidget {
  final int? rating;
  final ValueChanged<int?> onChanged;

  const StarRatingInput({
    super.key,
    required this.rating,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Minha avaliação',
      value: rating == null ? 'Sem avaliação' : '${rating! / 2} de 5 estrelas',
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        runSpacing: 8,
        children: [
          ...List.generate(5, (index) {
            final fullValue = (index + 1) * 2;
            final icon = (rating ?? 0) >= fullValue
                ? Icons.star_rounded
                : rating == fullValue - 1
                ? Icons.star_half_rounded
                : Icons.star_border_rounded;

            return SizedBox(
              width: 40,
              height: 40,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Icon(icon, size: 36, color: Colors.amber.shade700),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => onChanged(fullValue - 1),
                          customBorder: const CircleBorder(),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: () => onChanged(fullValue),
                          customBorder: const CircleBorder(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          if (rating != null)
            TextButton(
              onPressed: () => onChanged(null),
              child: const Text('Limpar'),
            ),
        ],
      ),
    );
  }
}
