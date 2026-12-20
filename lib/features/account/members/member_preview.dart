import '../account_models.dart';
import '../profile/intro_line.dart' show introLine;

/// What the screen that opens a member's page already holds of them, drawn while the page is read (B4, 11 Dec 2026),
/// so the page opens on the member rather than on an empty bar over a spinner.
///
/// The page shows it only while its own read is on its way, and only for the member it names ([matches]): the first
/// answer, the page or a refusal, replaces it, and nothing of it is kept in what the page then shows. Only My Profile
/// hands one over today ([MemberPreview.mine]); every other way in draws the page's outline.
class MemberPreview {
  const MemberPreview._({
    required this.id,
    required this.name,
    required this.initials,
    this.slug,
    this.avatarUrl,
    this.coverImage,
    this.headline,
    this.affiliation,
    this.place,
    this.yearsExperience,
    this.isOwner = false,
  });

  /// The signed-in person's own page (My Profile's "View Public Profile"), from what My Profile is drawing.
  ///
  /// [roles] and [education] are My Profile's Experience and Education: with either, the preview carries the line the
  /// page draws under the headline (`introLine`, LinkedIn's default, which is what other members see, never the
  /// person's own Edit Intro choice), so the page does not move when it arrives. Left out, the line is not known.
  factory MemberPreview.mine(MyProfile me, {List<Experience>? roles, List<Education>? education}) {
    // Named as the public page names them (`MemberProfile`): "ICR member" with no name, never the email that
    // `MyProfile.fullName` falls back to.
    final asPage = MemberProfile(id: me.id, firstName: me.firstName, lastName: me.lastName);
    final place = me.location?.trim() ?? '';
    return MemberPreview._(
      id: me.id,
      slug: me.profileSlug,
      name: asPage.fullName,
      initials: asPage.initials,
      avatarUrl: me.avatarUrl,
      coverImage: me.coverImage,
      // The designation, else the résumé's title: the API's rule for the public page's headline (`memberHeadline`).
      headline: me.headline,
      affiliation: roles == null && education == null
          ? null
          : introLine(roles: roles ?? const [], education: education ?? const [], actingFor: me.companyName),
      place: place.isEmpty ? null : place,
      yearsExperience: me.yearsExperience,
      isOwner: true,
    );
  }

  final String id;

  /// The profile slug (`/members/<slug>`), when the member has one.
  final String? slug;
  final String name;
  final String initials;
  final String? avatarUrl;

  /// A ready-made cover's id or an uploaded `/uploads/...` picture.
  final String? coverImage;
  final String? headline;

  /// The page's line under the headline, their current company and newest school ("TechCorp · RV College of
  /// Engineering"); null when they have neither or the opener did not say.
  final String? affiliation;

  /// Where they are ("Bengaluru, Karnataka").
  final String? place;
  final int? yearsExperience;

  /// The page is the viewer's own: it opens with Edit Profile and the note on how others see it.
  final bool isOwner;

  /// Whether this is the member a page opened by [idOrSlug] shows: the same id, or the same slug in any case.
  bool matches(String idOrSlug) => idOrSlug == id || (slug != null && idOrSlug.toLowerCase() == slug!.toLowerCase());
}
