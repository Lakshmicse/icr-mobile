import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../feed_models.dart';

/// A round photo, or the person's initials when there is none.
///
/// A photo is read and decoded at the size it is drawn, never at the upload's: a stored photo is asked as the API's
/// copy at the served width at or above [size] × the screen's density (`?w=`), and any photo is decoded at that many
/// pixels. A 1024 px photo decoded for a 48 dp circle held 4 MiB of the image cache; decoded at 126 px, 62 KiB.
class FeedAvatar extends StatelessWidget {
  const FeedAvatar({super.key, required this.photo, required this.initials, required this.size, this.label});

  final FeedPicture? photo;
  final String initials;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final fallback = _Initials(initials: initials, size: size);
    final picture = photo;
    Widget child;
    if (picture?.asset != null) {
      child = Image.asset(picture!.asset!, fit: BoxFit.cover, width: size, height: size);
    } else if (picture?.url != null) {
      final pixels = (size * (MediaQuery.maybeDevicePixelRatioOf(context) ?? 3)).ceil();
      child = CachedNetworkImage(
        imageUrl: AppConfig.sizedUpload(picture!.url!, pixels),
        // Only the width: a photo is kept in its own shape (both would squash one that is not square).
        memCacheWidth: pixels,
        fit: BoxFit.cover,
        width: size,
        height: size,
        placeholder: (_, _) => fallback,
        errorWidget: (_, _, _) => fallback,
      );
    } else {
      child = fallback;
    }
    return Semantics(
      image: true,
      label: label,
      child: ClipOval(
        child: SizedBox(width: size, height: size, child: child),
      ),
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials({required this.initials, required this.size});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: const Color(0xFFDCE6F2),
      child: Text(
        initials,
        style: TextStyle(
          fontFamily: AppText.work,
          fontWeight: FontWeight.w600,
          fontSize: size * 0.38,
          color: AppColors.primary,
          height: 1,
        ),
      ),
    );
  }
}
