import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/members/member_preview.dart';
import 'package:icr_mobile/features/account/members/member_profile_screen.dart';
import 'package:icr_mobile/features/account/profile/my_profile_screen.dart';
import 'package:icr_mobile/features/account/profile/sheets/contact_info_sheet.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show AccountBar, CoverBand;
import 'package:icr_mobile/features/account/widgets/photo_picker.dart';

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';

/// The sample repository, taking [delay] over each of a member page's two reads (the profile, then the discussions).
/// A read is logged in [calls] as it answers.
class _SlowMemberPage extends DemoAccountRepository {
  _SlowMemberPage(this.delay);

  final Duration delay;

  @override
  Future<MemberProfile> member(String idOrSlug) async {
    await Future<void>.delayed(delay);
    return super.member(idOrSlug);
  }

  @override
  Future<List<ForumPost>> memberPosts(String userId, {int limit = 5}) async {
    await Future<void>.delayed(delay);
    return super.memberPosts(userId, limit: limit);
  }
}

/// The person's own profile: what each section shows, and what every control
/// of the header, About, Skills and Languages sends and answers (the career
/// sections and credentials are in `account_career_test.dart`). Against the
/// in-memory sample repository, which behaves as the API does where the
/// screens depend on it and logs every call.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  PickedPhoto photo([String name = 'me.png']) => PickedPhoto(bytes: List.filled(64, 7), name: name);

  Future<DemoAccountRepository> pump(
    WidgetTester tester, {
    DemoAccountRepository? repo,
    PhotoPicker? pickPhoto,
    void Function(MemberPreview me)? onOpenPublic,
    VoidCallback? onSettings,
    List<String>? shared,
    VoidCallback? onChanged,
    double width = 390,
    double height = 844,
  }) async {
    final r = repo ?? DemoAccountRepository();
    usePhone(tester, width: width, height: height);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MyProfileScreen(
          repository: r,
          pickPhoto: pickPhoto ?? () async => photo(),
          onOpenPublicProfile: onOpenPublic,
          onOpenSettings: onSettings,
          onProfileChanged: onChanged,
          now: DateTime.utc(2026, 10, 26),
          share: (text, subject) async => shared?.add('$subject|$text'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return r;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final target = find.byKey(Key(key));
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String key, String text) async {
    final field = find.byKey(Key(key));
    await tester.ensureVisible(field);
    await tester.pump();
    await tester.enterText(field, text);
    await tester.pump();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('sheet.save')));
    await tester.pumpAndSettle();
  }

  group('the page', () {
    testWidgets('shows the person, their headline, place and every section', (tester) async {
      await pump(tester);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Nikhil Majjagi'), findsOneWidget);
      expect(find.text('Lead Operations Manager'), findsWidgets);
      expect(find.text('TechCorp · RV College of Engineering'), findsOneWidget);
      expect(find.text('Bengaluru, Karnataka'), findsOneWidget);
      expect(find.text('12 years in the profession'), findsOneWidget);
      expect(find.text('Professional'), findsOneWidget);
      // About sits under My Résumé and Analytics now (the website's order on a phone): reached like the rest.
      for (final title in ['About', 'Experience', 'Education', 'Licenses and Certifications', 'Skills', 'Languages']) {
        await tester.scrollUntilVisible(find.text(title), 300, scrollable: find.byType(Scrollable).first);
        expect(find.text(title), findsOneWidget);
        if (title == 'About') {
          expect(find.textContaining('Operations leader running Grade-A tech parks'), findsOneWidget);
        }
        if (title == 'Skills') expect(find.text('Vendor SLAs'), findsOneWidget);
      }
      expect(find.text('Hindi'), findsOneWidget);
    });

    testWidgets('while it loads there is a spinner, and a failure says why with Try again', (tester) async {
      final repo = DemoAccountRepository()
        ..gate = Future<void>.delayed(const Duration(seconds: 1))
        ..failures['myProfile'] = ApiError('The server is busy.', statusCode: 503);
      usePhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: MyProfileScreen(repository: repo),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(find.text('The server is busy.'), findsOneWidget);
      repo.failures.remove('myProfile');
      await tapKey(tester, 'account.retry');
      expect(find.text('Nikhil Majjagi'), findsOneWidget);
    });

    testWidgets('a section that cannot be read fails alone, with its own Try again', (tester) async {
      final repo = DemoAccountRepository()..failures['education'] = ApiError('Could not read.', statusCode: 500);
      await pump(tester, repo: repo);
      await tester.scrollUntilVisible(find.text('Education'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Unable to Load Your Education'), findsOneWidget);
      expect(find.text('Licenses and Certifications'), findsOneWidget, reason: 'the rest of the page is fine');
      repo.failures.remove('education');
      await tapKey(tester, 'retry.education');
      await tester.scrollUntilVisible(
        find.text('RV College of Engineering'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('RV College of Engineering'), findsOneWidget);
    });

    testWidgets('pull to refresh reads everything again and keeps the page', (tester) async {
      final repo = await pump(tester);
      final before = repo.count('myProfile');
      await tester.fling(find.byType(ListView).first, const Offset(0, 400), 1000);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(repo.count('myProfile'), before + 1);
      expect(repo.count('experience'), 2);
      expect(find.text('Nikhil Majjagi'), findsOneWidget);
    });

    testWidgets('Share profile hands the public link to the share sheet; Copy link copies it', (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final shared = <String>[];
      await pump(tester, shared: shared);
      await tester.tap(find.byKey(const Key('profile.share')));
      await tester.pump();
      expect(shared.single, 'Nikhil Majjagi on ICR|Nikhil Majjagi on ICR\nhttps://icr.org.in/members/nikhil-majjagi');

      await tester.scrollUntilVisible(
        find.byKey(const Key('profile.copyLink')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const Key('profile.copyLink')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile.copyLink')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Link copied.'), findsOneWidget);
      expect(copied, ['https://icr.org.in/members/nikhil-majjagi']);
    });

    testWidgets('View public profile opens the member page for this person, with what this page holds of them; the '
        'gear calls out', (tester) async {
      final opened = <MemberPreview>[];
      var settings = 0;
      await pump(tester, onOpenPublic: opened.add, onSettings: () => settings++);
      await tapKey(tester, 'profile.viewPublic');
      await tester.tap(find.byKey(const Key('profile.settings')));
      await tester.pump();
      // Above Recommended Mentors, Languages and AI Résumé Insights now: scrolled to before the tap.
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile.openPublic')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile.openPublic')));
      await tester.pump();
      expect(opened.map((p) => p.id), ['me', 'me']);
      for (final p in opened) {
        expect(p.name, 'Nikhil Majjagi');
        expect(p.isOwner, isTrue);
        expect(p.headline, demoProfile.headline);
        expect(p.coverImage, demoProfile.coverImage);
        expect(p.avatarUrl, demoProfile.avatarUrl);
      }
      expect(settings, 1);
    });

    // B4 (11 Dec 2026): the tester's path. The page used to open as a grey "Member" page over a spinner until both of
    // its reads had answered.
    testWidgets('View Public Profile: the first frame of the page is my name and my header, never a page titled '
        '"Member"', (tester) async {
      final page = _SlowMemberPage(const Duration(milliseconds: 300))
        ..members = {
          'me': MemberProfile(
            id: demoProfile.id,
            firstName: demoProfile.firstName,
            lastName: demoProfile.lastName,
            profileSlug: demoProfile.profileSlug,
            avatarUrl: demoProfile.avatarUrl,
            coverImage: demoProfile.coverImage,
            headline: demoProfile.headline,
            city: demoProfile.location,
            memberSince: '2025-01-10T00:00:00.000Z',
            yearsExperience: demoProfile.yearsExperience,
            follow: const FollowState(followers: 255, following: 12, viewerFollows: false),
            isOwner: true,
            signedIn: true,
          ),
        }
        ..posts = {'me': const []};
      usePhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (ctx) => MyProfileScreen(
              repository: DemoAccountRepository(),
              now: DateTime.utc(2026, 10, 26),
              onOpenPublicProfile: (me) => Navigator.of(ctx).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      MemberProfileScreen(userId: me.id, preview: me, repository: page, onEditProfile: () {}),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AccountBar, 'Profile'), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile.viewPublic')));
      await tester.pump(); // the push: the page is built offstage for one frame while the heroes are measured
      await tester.pump(const Duration(milliseconds: 16)); // the first frame the person sees
      expect(find.byType(MemberProfileScreen), findsOneWidget);
      final bar = find.descendant(of: find.byType(MemberProfileScreen), matching: find.byType(AccountBar));
      expect(tester.widget<AccountBar>(bar).title, 'Nikhil Majjagi');
      expect(find.byKey(const Key('member.preview')), findsOneWidget);
      expect(find.byKey(const Key('member.ownerNote')), findsOneWidget);
      expect(find.widgetWithText(AccountBar, 'Member'), findsNothing);
      expect(find.text('Member'), findsNothing);
      expect(page.calls, isEmpty, reason: 'no read has answered yet');

      await tester.pump(const Duration(milliseconds: 300)); // the profile answers
      await tester.pump();
      expect(page.calls, ['member:me'], reason: 'the discussions are still on their way');
      expect(find.byKey(const Key('member.preview')), findsNothing);
      expect(find.text('255 followers · 12 following · Member since Jan 2025'), findsOneWidget);
      expect(tester.widget<AccountBar>(bar).title, 'Nikhil Majjagi');
      await tester.pumpAndSettle();
      expect(page.calls, ['member:me', 'memberPosts:me']);
    });

    testWidgets(
      'with nothing wired the gear opens Settings, where Sign-In & Security lives; the profile has no row for it',
      (tester) async {
        await pump(tester);
        await tester.tap(find.byKey(const Key('profile.settings')));
        await tester.pumpAndSettle();
        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('Sign-In & Security'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView).first, const Offset(0, -6000));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('profile.security')), findsNothing);
        expect(find.text('Sign-In & Security'), findsNothing);
      },
    );

    testWidgets('fits a 320 x 568 phone, every card down to the last, with the longest words', (tester) async {
      // The worst case: a 38-character competency and a résumé title near its limit.
      const competency = 'Communication & Stakeholder Management';
      const title = 'Lead Facilities and Workplace Operations Manager Résumé for Integrated FM Roles 2026';
      final repo = DemoAccountRepository()
        ..mentorsNow = const [
          ProfileMentor(
            id: 'mentor-long',
            firstName: 'Kavya',
            lastName: 'Menon',
            headline: 'Head of Workplace Strategy and Integrated Facility Management, Asia Pacific',
            yearsExperience: 12,
            city: 'Chennai',
            rating: 4.9,
            sessionsCompleted: 120,
            competencies: [competency, 'Data Analytics & Business Intelligence'],
          ),
        ]
        ..resumesNow = [
          ResumeSummary(
            id: 'res-long',
            title: title,
            fileUrl: '/uploads/long.pdf',
            isDefault: true,
            applicationCount: 12,
            updatedAt: DateTime(2026, 9, 14),
          ),
        ];
      await pump(tester, repo: repo, width: 320, height: 568);
      final list = find.byType(ListView).first;
      final seen = <String>{};
      // A lazy list builds only what is near the screen: step down until the last card has been built.
      final last = find.byKey(const Key('profile.insights'));
      for (var i = 0; i < 60 && last.evaluate().isEmpty; i++) {
        await tester.drag(list, const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'step $i');
        for (final text in [competency, title]) {
          if (find.text(text).evaluate().isNotEmpty) seen.add(text);
        }
      }
      expect(last, findsOneWidget, reason: 'the foot of the page was reached');
      expect(seen, {competency, title}, reason: 'the long words were drawn on the way down');
      await tester.drag(list, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('contact info', () {
    Future<void> openContactInfo(WidgetTester tester) => tapKey(tester, 'profile.contactInfo');

    testWidgets('"Contact Information" sits after the place and opens how to reach the person, read-only', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('Bengaluru, Karnataka'), findsOneWidget);
      expect(find.text('Contact Information'), findsOneWidget);
      await openContactInfo(tester);
      final sheet = find.byType(ContactInfoSheet);
      expect(sheet, findsOneWidget);
      Finder inSheet(String text) => find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet('Nikhil’s Profile'), findsOneWidget);
      expect(inSheet('Email'), findsOneWidget);
      expect(inSheet('nikhil@techcorp.example'), findsOneWidget);
      expect(inSheet('Mobile Number'), findsOneWidget);
      expect(inSheet('+91 9876543210'), findsOneWidget);
      expect(inSheet('Verified'), findsOneWidget);
      expect(inSheet('Edit'), findsOneWidget, reason: 'a verified number is changed, not verified again');
      expect(inSheet('Add Your Work Email'), findsOneWidget);
      expect(inSheet('LinkedIn'), findsOneWidget);
      expect(inSheet('linkedin.com/in/nikhil-majjagi'), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.byType(TextField)), findsNothing);
      await tapKey(tester, 'contactInfo.close');
      expect(find.byType(ContactInfoSheet), findsNothing);
    });

    testWidgets('the pencil opens the edit sheet; a save comes back to the profile with what was saved', (
      tester,
    ) async {
      final repo = await pump(tester);
      await openContactInfo(tester);
      await tapKey(tester, 'contactInfo.edit');
      expect(find.byType(ContactInfoSheet), findsNothing);
      expect(find.byKey(const Key('contact.workEmail')), findsOneWidget, reason: 'the edit sheet is open');
      await type(tester, 'contact.workEmail', 'nikhil@work.example.com');
      await save(tester);
      expect(repo.sent['updateMe'], {'workEmail': 'nikhil@work.example.com'});
      expect(find.text('Contact information saved.'), findsOneWidget);
      await openContactInfo(tester);
      expect(
        find.descendant(of: find.byType(ContactInfoSheet), matching: find.text('nikhil@work.example.com')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byType(ContactInfoSheet), matching: find.text('Not Verified')),
        findsOneWidget,
        reason: 'a newly typed work email is not confirmed',
      );
    });

    testWidgets('"Add Your Work Email" opens the edit sheet; the profile address opens the public page', (
      tester,
    ) async {
      final opened = <String>[];
      await pump(tester, onOpenPublic: (me) => opened.add(me.id));
      await openContactInfo(tester);
      await tapKey(tester, 'contactInfo.addWorkEmail');
      expect(find.byKey(const Key('contact.workEmail')), findsOneWidget, reason: 'the edit sheet is open');
      await tapKey(tester, 'sheet.cancel');
      await openContactInfo(tester);
      await tester.tap(find.text('Nikhil’s Profile').last);
      await tester.pumpAndSettle();
      expect(opened, isEmpty, reason: 'the label is not the link');
      await tester.tap(find.textContaining('/members/nikhil-majjagi'));
      await tester.pumpAndSettle();
      expect(opened, ['me']);
      expect(find.byType(ContactInfoSheet), findsNothing);
    });

    testWidgets('with no number "Add Your Mobile Number" opens the number sheet', (tester) async {
      final repo = DemoAccountRepository(
        profile: MyProfile.fromJson({
          'user': {'id': 'me', 'email': 'a@b.co', 'firstName': 'Anita', 'lastName': 'Rao', 'role': 'PROFESSIONAL'},
          'resume': {'jobTitle': 'Analyst', 'location': 'Pune, Maharashtra'},
        }),
      );
      await pump(tester, repo: repo);
      await openContactInfo(tester);
      expect(find.text('Anita’s Profile'), findsOneWidget);
      await tapKey(tester, 'contactInfo.addPhone');
      expect(find.byType(ContactInfoSheet), findsNothing);
      expect(find.text('Mobile Number'), findsWidgets);
      expect(find.byKey(const Key('phone.number')), findsOneWidget);
    });

    testWidgets('a confirmed work email, an unconfirmed +91 number, a second number and the birthday', (tester) async {
      final repo = DemoAccountRepository(
        profile: MyProfile.fromJson({
          'user': {
            'id': 'me',
            'email': 'a@b.co',
            'firstName': 'Anita',
            'lastName': 'Rao',
            'role': 'PROFESSIONAL',
            'workEmail': 'anita@acme.example.com',
            'workEmailVerified': true,
            'phone': '+919812345678',
            'phoneVerified': false,
            'altPhone': '+919800000000',
            'birthMonth': 10,
            'birthDay': 26,
          },
        }),
      );
      await pump(tester, repo: repo);
      await openContactInfo(tester);
      final sheet = find.byType(ContactInfoSheet);
      Finder inSheet(String text) => find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet('anita@acme.example.com'), findsOneWidget);
      expect(inSheet('Verified'), findsOneWidget, reason: 'the work email');
      expect(inSheet('Not Verified'), findsOneWidget, reason: 'the +91 number a code can reach');
      expect(inSheet('Verify'), findsOneWidget);
      expect(inSheet('Alternate Mobile Number'), findsOneWidget);
      expect(inSheet('+91 9800000000'), findsOneWidget);
      expect(inSheet('Birthday'), findsOneWidget);
      expect(inSheet('26 October'), findsOneWidget);
    });

    testWidgets('a header with no place still offers Contact Information, and the sheet fits a 320 x 568 phone', (
      tester,
    ) async {
      final repo = DemoAccountRepository(
        profile: MyProfile.fromJson({
          'user': {'id': 'me', 'email': 'a@b.co', 'firstName': 'Anita', 'lastName': 'Rao', 'role': 'PROFESSIONAL'},
        }),
      );
      await pump(tester, repo: repo, width: 320, height: 568);
      expect(find.byKey(const Key('profile.contactInfo')), findsOneWidget);
      await openContactInfo(tester);
      expect(find.byType(ContactInfoSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the intro', () {
    testWidgets(
      'the pencil opens it with what the profile says; Save sends the name, headline and years, then the résumé',
      (tester) async {
        final repo = await pump(tester);
        await tapKey(tester, 'profile.editIntro');
        expect(find.text('Edit Intro'), findsOneWidget);
        expect(tester.widget<TextField>(find.byKey(const Key('intro.firstName'))).controller!.text, 'Nikhil');
        expect(
          tester.widget<TextField>(find.byKey(const Key('intro.headline'))).controller!.text,
          'Lead Operations Manager',
        );
        expect(tester.widget<TextField>(find.byKey(const Key('intro.years'))).controller!.text, '12');

        await type(tester, 'intro.firstName', 'Nikhil K');
        await type(tester, 'intro.headline', 'Head of Operations');
        await type(tester, 'intro.years', '13');
        await save(tester);

        expect(repo.sent['updateMe'], {
          'firstName': 'Nikhil K',
          'lastName': 'Majjagi',
          'designation': 'Head of Operations',
          'yearsExperience': 13,
        });
        expect(repo.sent['updateResume'], {'jobTitle': 'Head of Operations'});
        expect(find.text('Edit Intro'), findsNothing);
        expect(find.text('Nikhil K Majjagi'), findsOneWidget);
        expect(find.text('Head of Operations'), findsWidgets);
        expect(find.text('Intro saved.'), findsOneWidget);
      },
    );

    testWidgets('a saved intro and a changed cover tell the app, so the profile menu reads them again', (tester) async {
      var changed = 0;
      await pump(tester, onChanged: () => changed++);
      await tapKey(tester, 'profile.editIntro');
      await type(tester, 'intro.firstName', 'Niks');
      await save(tester);
      expect(changed, 1);
      await tapKey(tester, 'profile.editCover');
      await tester.tap(find.byKey(const Key('cover.blueprint')));
      await tester.pumpAndSettle();
      expect(changed, 2);
    });

    testWidgets('a blank first name, a one-letter headline and years out of range are refused before any call', (
      tester,
    ) async {
      final repo = await pump(tester);
      await tapKey(tester, 'profile.editIntro');
      await type(tester, 'intro.firstName', '  ');
      await type(tester, 'intro.headline', 'X');
      await type(tester, 'intro.years', '61');
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
      expect(find.text('Add your first name.'), findsOneWidget);
      expect(find.text('A headline needs at least 2 characters.'), findsOneWidget);
      expect(find.text('Whole years, 0–60.'), findsOneWidget);
      expect(repo.count('updateMe'), 0);
    });

    testWidgets('a headline from the staff list is offered while typing and fills the field', (tester) async {
      await pump(tester);
      await tapKey(tester, 'profile.editIntro');
      await tester.tap(find.byKey(const Key('intro.headline')));
      await type(tester, 'intro.headline', 'Energy');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('suggestions')), findsOneWidget);
      await tester.tap(find.text('Energy Manager'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byKey(const Key('intro.headline'))).controller!.text, 'Energy Manager');
    });

    testWidgets("the API's refusal shows above the buttons and what was typed stays", (tester) async {
      final repo = DemoAccountRepository()
        ..failures['updateMe'] = ApiError('That name is not allowed.', statusCode: 400);
      await pump(tester, repo: repo);
      await tapKey(tester, 'profile.editIntro');
      await type(tester, 'intro.firstName', 'Niks');
      await save(tester);
      expect(find.text('That name is not allowed.'), findsOneWidget);
      expect(find.text('Edit Intro'), findsOneWidget, reason: 'the sheet stays open');
      expect(tester.widget<TextField>(find.byKey(const Key('intro.firstName'))).controller!.text, 'Niks');
    });

    testWidgets('Cancel with edits asks to discard; without edits it just closes', (tester) async {
      await pump(tester);
      await tapKey(tester, 'profile.editIntro');
      await tester.tap(find.byKey(const Key('sheet.cancel')));
      await tester.pumpAndSettle();
      expect(find.text('Edit Intro'), findsNothing);

      await tapKey(tester, 'profile.editIntro');
      await type(tester, 'intro.firstName', 'Niks');
      await tester.tap(find.byKey(const Key('sheet.cancel')));
      await tester.pumpAndSettle();
      expect(find.text('Discard Your Changes?'), findsOneWidget);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(find.text('Edit Intro'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sheet.cancel')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm.ok')));
      await tester.pumpAndSettle();
      expect(find.text('Edit Intro'), findsNothing);
      expect(find.text('Nikhil Majjagi'), findsOneWidget, reason: 'nothing was saved');
    });

    testWidgets('Save with nothing changed closes without a call', (tester) async {
      final repo = await pump(tester);
      await tapKey(tester, 'profile.editIntro');
      await save(tester);
      expect(repo.count('updateMe'), 0);
      expect(find.text('Edit Intro'), findsNothing);
    });

    testWidgets('the location is a city from the list', (tester) async {
      final repo = await pump(tester);
      await tapKey(tester, 'profile.editIntro');
      await tapKey(tester, 'intro.location');
      await tester.tap(find.widgetWithText(ListTile, 'Pune'));
      await tester.pumpAndSettle();
      await save(tester);
      expect(repo.sent['updateResume'], {'location': 'Pune, Maharashtra'});
    });
  });

  group('the photo and the cover', () {
    testWidgets('tapping the photo opens its sheet; Upload sends the file, then sets it as the avatar', (tester) async {
      final repo = DemoAccountRepository(
        profile: MyProfile.fromJson({
          'user': {'id': 'me', 'email': 'a@b.co', 'firstName': 'Anita', 'lastName': 'Rao', 'role': 'PROFESSIONAL'},
          'resume': {'jobTitle': 'Analyst'},
        }),
      );
      await pump(tester, repo: repo);
      await tapKey(tester, 'profile.avatar');
      expect(find.text('Profile Photo'), findsOneWidget);
      expect(find.text('Upload Photo'), findsOneWidget);
      await tester.tap(find.byKey(const Key('photo.choose')));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('upload'));
      expect((repo.sent['updateMe'] as Map)['avatarUrl'], startsWith('/uploads/file-1-me.png'));
      expect(find.text('Change Photo'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
    });

    testWidgets('Remove photo asks first, then clears the avatar', (tester) async {
      final repo = await pump(tester);
      await tapKey(tester, 'profile.avatar');
      await tester.tap(find.byKey(const Key('sheet.delete')));
      await tester.pumpAndSettle();
      expect(find.text('Remove Your Profile Photo?'), findsOneWidget);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(repo.count('updateMe'), 0);
      await tester.tap(find.byKey(const Key('sheet.delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm.ok')));
      await tester.pumpAndSettle();
      expect(repo.sent['updateMe'], {'avatarUrl': ''});
      expect(find.text('Upload Photo'), findsOneWidget);
    });

    testWidgets('a picture that is too big is refused before it is sent; backing out of the picker does nothing', (
      tester,
    ) async {
      final repo = await pump(
        tester,
        pickPhoto: () async => PickedPhoto(bytes: List.filled(5 * 1024 * 1024 + 1, 1), name: 'big.jpg'),
      );
      await tapKey(tester, 'profile.avatar');
      await tester.tap(find.byKey(const Key('photo.choose')));
      await tester.pumpAndSettle();
      expect(find.text('The file is too large. Choose one under 5 MB.'), findsOneWidget);
      expect(repo.count('upload'), 0);
    });

    testWidgets('a refused upload shows the API sentence', (tester) async {
      final repo = DemoAccountRepository()
        ..failures['upload'] = ApiError('image/gif is not an accepted file type for this upload.', statusCode: 400);
      await pump(tester, repo: repo);
      await tapKey(tester, 'profile.avatar');
      await tester.tap(find.byKey(const Key('photo.choose')));
      await tester.pumpAndSettle();
      expect(find.text('image/gif is not an accepted file type for this upload.'), findsOneWidget);
    });

    testWidgets('the camera on the cover opens the covers: a ready-made one saves at once', (tester) async {
      final repo = await pump(tester);
      await tapKey(tester, 'profile.editCover');
      expect(find.text('Cover'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cover.skyline')));
      await tester.pumpAndSettle();
      expect(repo.sent['updateMe'], {'coverImage': 'skyline'});
      expect(repo.profileNow.coverImage, 'skyline');
    });

    testWidgets('Upload your own sets the picture as the cover; Remove cover clears it', (tester) async {
      final repo = await pump(tester);
      await tapKey(tester, 'profile.editCover');
      await tester.tap(find.byKey(const Key('cover.upload')));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('upload'));
      expect(repo.profileNow.coverImage, startsWith('/uploads/'));
      expect(find.text('Your picture'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sheet.delete')));
      await tester.pumpAndSettle();
      expect(repo.sent['updateMe'], {'coverImage': null});
    });
  });

  group('about, skills and languages', () {
    testWidgets('About: the pencil opens the summary; Save sends it trimmed', (tester) async {
      final repo = await pump(tester);
      await tester.scrollUntilVisible(find.byTooltip('Edit About'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byTooltip('Edit About'));
      await tester.pumpAndSettle();
      expect(find.textContaining('/ 2,000'), findsOneWidget);
      await type(tester, 'about.summary', '  Running campuses for a decade.  ');
      await save(tester);
      expect(repo.sent['updateResume'], {'summary': 'Running campuses for a decade.'});
      expect(find.text('Running campuses for a decade.'), findsOneWidget);
      expect(find.text('About saved.'), findsOneWidget);
    });

    testWidgets('an empty About offers "Add a Summary"', (tester) async {
      final repo = DemoAccountRepository(
        profile: MyProfile.fromJson({
          'user': {'id': 'me', 'email': 'a@b.co', 'firstName': 'Anita', 'lastName': 'Rao', 'role': 'PROFESSIONAL'},
          'resume': {'jobTitle': 'Analyst'},
        }),
      );
      await pump(tester, repo: repo);
      await tester.scrollUntilVisible(find.text('Add a Summary'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Add a Summary'));
      await tester.pumpAndSettle();
      await type(tester, 'about.summary', 'Hello.');
      await save(tester);
      expect(repo.sent['updateResume'], {'summary': 'Hello.'});
    });

    testWidgets('a long summary shows See more and See less', (tester) async {
      final long = List.filled(40, 'Long summary words.').join(' ');
      final repo = DemoAccountRepository(
        profile: MyProfile.fromJson({
          'user': {'id': 'me', 'email': 'a@b.co', 'firstName': 'Anita', 'lastName': 'Rao', 'role': 'PROFESSIONAL'},
          'resume': {'jobTitle': 'Analyst', 'summary': long},
        }),
      );
      await pump(tester, repo: repo);
      await tester.scrollUntilVisible(
        find.byKey(const Key('clamp.toggle')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('View More'), findsOneWidget);
      await tester.tap(find.byKey(const Key('clamp.toggle')));
      await tester.pump();
      expect(find.text('View Less'), findsOneWidget);
    });

    testWidgets('Skills: a suggestion adds in one tap, a typed one with Enter, a chip removes; Save sends the list', (
      tester,
    ) async {
      final repo = await pump(tester);
      await tester.scrollUntilVisible(find.byTooltip('Edit Skills'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byTooltip('Edit Skills'));
      await tester.pumpAndSettle();
      expect(find.text('5 of 50'), findsOneWidget);
      await tester.tap(find.byKey(const Key('suggest.HVAC')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('chips.input')), 'Chillers');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.tap(find.byTooltip('Remove Budgeting'));
      await tester.pump();
      expect(find.text('6 of 50'), findsOneWidget);
      await save(tester);
      expect(repo.sent['updateResume'], {
        'skills': ['Facility operations', 'Vendor SLAs', 'BMS Automation', 'ESG reporting', 'HVAC', 'Chillers'],
      });
    });

    testWidgets('Skills: a skill is added once, whatever its case', (tester) async {
      await pump(tester);
      await tester.scrollUntilVisible(find.byTooltip('Edit Skills'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byTooltip('Edit Skills'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('chips.input')), 'vendor slas');
      await tester.tap(find.byKey(const Key('chips.add')));
      await tester.pump();
      expect(find.text('5 of 50'), findsOneWidget);
    });

    testWidgets('Languages: at most eight, then the box says so', (tester) async {
      final repo = DemoAccountRepository(
        profile: MyProfile.fromJson({
          'user': {
            'id': 'me',
            'email': 'a@b.co',
            'firstName': 'Anita',
            'lastName': 'Rao',
            'role': 'PROFESSIONAL',
            'languages': ['English', 'Hindi', 'Tamil', 'Telugu', 'Kannada', 'Marathi', 'Bengali', 'Urdu'],
          },
          'resume': {'jobTitle': 'Analyst'},
        }),
      );
      await pump(tester, repo: repo);
      await tester.scrollUntilVisible(find.byTooltip('Edit Languages'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byTooltip('Edit Languages'));
      await tester.pumpAndSettle();
      expect(find.text('Maximum number added'), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const Key('chips.input'))).enabled, isFalse);
    });

    testWidgets('Languages: a pick saves through PATCH /users/me', (tester) async {
      final repo = await pump(tester);
      await tester.scrollUntilVisible(find.byTooltip('Edit Languages'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byTooltip('Edit Languages'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('suggest.Tamil')));
      await tester.pump();
      await save(tester);
      expect(repo.sent['updateMe'], {
        'languages': ['English', 'Hindi', 'Kannada', 'Tamil'],
      });
      expect(find.text('Tamil'), findsOneWidget);
    });
  });

  group('the checklist and Add section', () {
    testWidgets('a missing item opens the sheet that finishes it', (tester) async {
      final repo = await pump(tester);
      expect(find.text('Profile Strength 85%'), findsOneWidget);
      await tapKey(tester, 'missing.Add your education');
      expect(find.text('Add Education'), findsWidgets);
      expect(find.byKey(const Key('edu.institution')), findsOneWidget);
      expect(repo.count('saveEducation'), 0);
    });

    testWidgets('Add section lists what can be added and opens the one chosen', (tester) async {
      await pump(tester);
      await tapKey(tester, 'profile.addSection');
      expect(find.text('Add Profile Section'), findsOneWidget);
      for (final item in ['About', 'Experience', 'Education', 'Career Break', 'Credential', 'Skills', 'Languages']) {
        expect(find.text(item), findsWidgets);
      }
      await tester.tap(find.text('Career Break'));
      await tester.pumpAndSettle();
      expect(find.text('Add Career Break'), findsOneWidget);
    });

    testWidgets('a complete profile has no checklist', (tester) async {
      final repo = DemoAccountRepository(
        profile: MyProfile.fromJson({
          'user': {'id': 'me', 'email': 'a@b.co', 'firstName': 'Anita', 'lastName': 'Rao', 'role': 'PROFESSIONAL'},
          'resume': {'jobTitle': 'Analyst'},
          'completeness': {'score': 100, 'missing': []},
        }),
      );
      await pump(tester, repo: repo);
      expect(find.byKey(const Key('profile.completion')), findsNothing);
    });
  });
}
