import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../company_page/company_page_models.dart';
import '../marketplace_styles.dart';

/// A seller's stat strip on its company page (`SupplierStatStrip`): up to four tiles, two to a row, in the website's
/// order and words ([statTilesFor]).
class StatTiles extends StatelessWidget {
  const StatTiles({super.key, required this.tiles});

  final List<StatTile> tiles;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 8));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _Tile(tile: tiles[i])),
              const SizedBox(width: 8),
              Expanded(child: i + 1 < tiles.length ? _Tile(tile: tiles[i + 1]) : const SizedBox()),
            ],
          ),
        ),
      );
    }
    return Column(key: const ValueKey('stat-tiles'), children: rows);
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.tile});

  final StatTile tile;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('stat-${tile.glyph.name}'),
      decoration: BoxDecoration(color: MartColors.cardFill, borderRadius: BorderRadius.circular(12)),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: tile.value,
                        style: MartText.tileValue.copyWith(color: AppColors.primary),
                      ),
                      if (tile.suffix != null) TextSpan(text: ' ${tile.suffix}', style: MartText.tileCaption),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                width: 25,
                height: 25,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.surfaceContainer, shape: BoxShape.circle),
                child: Icon(statIcon(tile.glyph), size: 16, color: AppColors.onSurface, weight: 500),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tile.label,
            style: MartText.tileCaption.copyWith(fontWeight: FontWeight.w700, color: AppColors.onSurface),
          ),
          const SizedBox(height: 2),
          Text(tile.note, style: MartText.tileCaption),
        ],
      ),
    );
  }
}

/// The glyph in a stat tile's circle.
IconData statIcon(StatGlyph glyph) => switch (glyph) {
  StatGlyph.projects => Symbols.domain_verification,
  StatGlyph.clients => Symbols.handshake,
  StatGlyph.rating => Symbols.star,
  StatGlyph.areas => Symbols.hub,
  StatGlyph.team => Symbols.groups,
};
