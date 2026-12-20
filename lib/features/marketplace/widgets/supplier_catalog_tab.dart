import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../catalog_models.dart';
import '../marketplace_styles.dart';
import 'clamped_text.dart';

/// A service's or product's row on a company page's Services and Products tabs: on the page's 16 dp margin, a rule
/// under it.
class CatalogRow extends StatelessWidget {
  const CatalogRow({
    super.key,
    required this.image,
    required this.title,
    required this.onOpen,
    required this.action,
    this.onAction,
    this.body,
    this.meta,
  });

  final Widget image;
  final String title;
  final String? body;
  final String? meta;
  final String action;
  final VoidCallback onOpen;

  /// The button's tap; null draws no button (the company's own listing).
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: MartColors.rule, width: 1)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 10.75, 0, 4.25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: onOpen,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    image,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 2),
                          Text(title, style: MartText.serviceName, maxLines: 2, overflow: TextOverflow.ellipsis),
                          if ((body ?? '').isNotEmpty) ...[
                            const SizedBox(height: 4.5),
                            // The design keeps the description to about two thirds of the row.
                            FractionallySizedBox(
                              widthFactor: 0.68,
                              alignment: Alignment.centerLeft,
                              child: ClampedText(body!, style: MartText.serviceBody),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              SizedBox(
                height: 24,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        meta ?? '',
                        style: MartText.serviceMeta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (onAction != null) ...[const SizedBox(width: 8), _PillButton(label: action, onTap: onAction!)],
                  ],
                ),
              ),
              const SizedBox(height: 0),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = StadiumBorder(side: BorderSide(color: MartColors.cardBorder, width: 1.5));
    return Material(
      color: Colors.white,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Container(
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 11.5),
          alignment: Alignment.center,
          child: Text(label, style: MartText.serviceButton),
        ),
      ),
    );
  }
}

/// A service's photo: the design's own in demo content, the API's when it has
/// one, else a tile with the service's first letter.
class ServiceImage extends StatelessWidget {
  const ServiceImage({super.key, required this.service, this.size = 64});

  final CatalogService service;
  final double size;

  @override
  Widget build(BuildContext context) => _Photo(
    asset: service.imageAsset,
    url: service.imageUrl,
    initial: service.name.isEmpty ? '?' : service.name.substring(0, 1).toUpperCase(),
    size: size,
  );
}

class ProductImage extends StatelessWidget {
  const ProductImage({super.key, required this.product, this.size = 64});

  final CatalogProduct product;
  final double size;

  @override
  Widget build(BuildContext context) => _Photo(
    asset: product.imageAsset,
    url: product.imageUrl,
    initial: product.name.isEmpty ? '?' : product.name.substring(0, 1).toUpperCase(),
    size: size,
  );
}

class _Photo extends StatelessWidget {
  const _Photo({required this.asset, required this.url, required this.initial, required this.size});

  final String? asset;
  final String? url;
  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget tile() => Container(
      color: AppColors.surfaceContainer,
      alignment: Alignment.center,
      child: Text(
        initial,
        style: MartText.name.copyWith(color: AppColors.outline, fontSize: size * 0.38),
      ),
    );
    Widget child;
    if (asset != null) {
      child = Image.asset(asset!, width: size, height: size, fit: BoxFit.cover, filterQuality: FilterQuality.high);
    } else if (url != null) {
      child = Image(
        image: CachedNetworkImageProvider(url!),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => tile(),
      );
    } else {
      child = tile();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(width: size, height: size, child: child),
    );
  }
}
