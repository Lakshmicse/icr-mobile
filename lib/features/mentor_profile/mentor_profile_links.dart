import 'package:share_plus/share_plus.dart';

import '../../core/util/share_link.dart';

/// The address a share of a mentor's page sends, through the app's one share rule ([shareLink], the website's
/// `lib/shareLink.ts`): `utm_source=share_via`, `utm_medium` where it was sent ([medium]: `native` for the phone's
/// share sheet, `copy_link` for Copy Link) and `utm_content=mentor`, read from the page's path. Any other query the
/// page carries is kept; an earlier share's three tags are replaced, not stacked.
Uri mentorShareLink(Uri page, String medium) => shareLink(page, ShareChannel.byTag(medium));

/// Opens the phone's share sheet with a mentor's page: the app's stand-in for the website's share menu.
Future<void> shareMentorLink(String title, Uri link) =>
    SharePlus.instance.share(ShareParams(text: '$title\n$link', subject: title)).then((_) {});
