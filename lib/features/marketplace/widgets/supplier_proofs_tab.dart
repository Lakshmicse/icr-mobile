import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/util/links.dart' show showMessage;
import '../marketplace_styles.dart';

/// Five stars, [score] of them filled.
class Stars extends StatelessWidget {
  const Stars({super.key, required this.score, this.size = 13});

  final int score;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$score out of 5 stars',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 5; i++)
              Icon(Icons.star, size: size, color: i <= score ? MartColors.profileStar : AppColors.outlineVariant),
          ],
        ),
      ),
    );
  }
}

/// Shown when the sheet has something to say about a rating the member left.
void showRated(BuildContext context) => showMessage(context, 'Your rating is saved.');
