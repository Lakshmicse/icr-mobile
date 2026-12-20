/// The words of the "Become a Mentor" pitch page, copied from the website's `BecomeMentorLanding`
/// (`frontend/messages/en/mentorPublic.json`, origin/main c6714477) and keyed by its ids, in its order, so a later
/// change on the website is one diff here.
///
/// The app's rules on top of the website's words: Title Case on headings, buttons and labels, sentences as written,
/// and no dash as punctuation (the website's " — " in three answers becomes a new sentence, a comma or a colon).
library;

/// The fixed sentences and headings.
class PitchText {
  PitchText._();

  static const barTitle = 'Become a Mentor';

  // Hero
  static const icrMentoring = 'ICR Mentoring';
  static const someoneIsAboutToMake = 'Someone is about to make the same mistake you have already made';
  static const anHourAMonthWith =
      'Spend one hour a month mentoring someone in the area of facility management you know best. Mentoring is a '
      'recognised CPD activity, so the time you invest counts toward your own certification.';
  static const becomeAMentor = 'Become a Mentor';
  static const browseMentors = 'Browse Mentors';
  static const freeForIcrMembersYou =
      'Free for ICR members. Take on as many mentees as you like and pause at any time.';

  // Why this matters now
  static const whyThisMattersNow = 'Why This Matters Now';
  static String source(String source) => 'Source: $source';

  // Mentors on ICR
  static const mentorsOnIcr = 'Mentors on ICR';
  static const practitionersAlreadyGivingTheirTime = 'These practitioners are already giving their time. Join them.';
  static const viewAll = 'View All';

  // Why mentor with ICR
  static const whyMentorWithIcr = 'Why Mentor with ICR';
  static const youAreNotVolunteeringInto = 'You are not volunteering without reward. Here’s what you gain in return.';

  // How it works
  static const howItWorks = 'How It Works';
  static const fourStepsTheOnlyOne = 'The process has three steps, and none of them waits on us.';

  // What ICR mentors say
  static const whatIcrMentorsSay = 'What ICR Mentors Say';

  // Questions
  static const questions = 'Questions';
  static const stillUnsureAskUsBefore =
      'Still unsure? Ask us before you apply. We would rather answer your questions than have you guess.';
  static const contactIcr = 'Contact ICR';

  /// Where "Contact ICR" goes: the website's contact form with the mentoring topic chosen.
  static const contactPath = '/contact?topic=MENTORING';

  // Closing
  static const readyWhenYouAre = 'Ready When You Are';
  static const tenMinutesToBuildA =
      'It takes about ten minutes to create your profile, and it is listed as soon as you submit it. After that, '
      'someone who can benefit from your expertise can find you.';
}

/// One figure of "Why This Matters Now": the figure, what it counts and where it comes from.
class PitchFact {
  const PitchFact({required this.id, required this.figure, required this.body, required this.source});

  final String id;
  final String figure;
  final String body;
  final String source;
}

/// The website's `INDUSTRY_FACTS`, in its order.
const pitchFacts = [
  PitchFact(
    id: 'retiring',
    figure: '40%',
    body: 'of facility managers in high-income countries are projected to retire this decade',
    source: 'IFMA',
  ),
  PitchFact(
    id: 'over45',
    figure: '68%',
    body: 'of US facility operators and technicians are already over 45',
    source: 'IFMA / FMJ',
  ),
  PitchFact(
    id: 'vacancy',
    figure: '17 weeks',
    body: 'is the average time taken to fill an FM vacancy',
    source: 'industry recruitment data',
  ),
];

/// A titled paragraph: a reason to mentor, or a step of How It Works.
class PitchPoint {
  const PitchPoint({required this.id, required this.title, required this.body});

  final String id;
  final String title;
  final String body;
}

/// The website's `MENTOR_REASONS`, in its order.
const pitchReasons = [
  PitchPoint(
    id: 'cpd',
    title: 'Earn CPD Credit',
    body:
        'Mentoring is a recognised CPD activity within the ICR framework, alongside training, speaking, and research. '
        'The hours you contribute count toward maintaining your certification.',
  ),
  PitchPoint(
    id: 'thinking',
    title: 'Sharpen My Own Thinking',
    body:
        'Explaining why you do something is one of the fastest ways to test your own thinking. Mentors consistently '
        'report learning as much as they teach.',
  ),
  PitchPoint(
    id: 'standing',
    title: 'Build My Standing',
    body:
        'A public mentor profile, visible to the ICR membership, showcasing your credentials and the people you have '
        'helped.',
  ),
  PitchPoint(
    id: 'profession',
    title: 'Keep the Profession Going',
    body:
        'Facility management is losing experienced professionals faster than it can replace them. Your knowledge '
        'should not retire when you do.',
  ),
];

/// The website's `MENTOR_STEPS`, in its order.
const pitchSteps = [
  PitchPoint(
    id: 'profile',
    title: 'Build My Profile',
    body:
        'Add your headline, areas of expertise, credentials, and availability, and agree to the mentor code of '
        'conduct. It takes about ten minutes.',
  ),
  PitchPoint(
    id: 'listed',
    title: 'You Get Listed',
    body:
        'Your profile is added to the directory as soon as you submit it. Mentees search by expertise, '
        'certification, and location, and we rank the fit, including whether you already hold the credential they '
        'are working toward.',
  ),
  PitchPoint(
    id: 'mentee',
    title: 'A Mentee Reaches Out',
    body:
        'You receive their request and message, then choose whether to accept or decline. You decide how many '
        'mentees to take on at once and can pause at any time.',
  ),
];

/// One question of the page's Questions.
class PitchFaq {
  const PitchFaq({required this.id, required this.question, required this.answer});

  final String id;
  final String question;
  final String answer;
}

/// The website's `MENTOR_FAQS`, in its order.
const pitchFaqs = [
  PitchFaq(
    id: 'cost',
    question: 'What does it cost, and do I get paid?',
    answer:
        'Neither. Mentoring on ICR is free for both sides. It is a membership benefit, not a marketplace. You are '
        'giving your time, and what you get back is CPD credit, visibility in the directory and the professional '
        'standing that comes with it.',
  ),
  PitchFaq(
    id: 'time',
    question: 'How much time does it take?',
    answer:
        'You choose. Most mentors meet a mentee once a fortnight or once a month for an hour. There is no limit on '
        'how many mentees you take, and you can stop taking new ones, pause your profile, or step back from a '
        'mentorship whenever you need to.',
  ),
  PitchFaq(
    id: 'criteria',
    question: 'What do I need to be listed?',
    answer:
        'A complete profile: your photo, current role, experience and career history, the areas you mentor in and '
        'who you want to help. You also agree to the mentor code of conduct and finish any mentor training ICR asks '
        'for. Your profile is then listed as soon as you submit it; nobody at ICR has to approve it first. ICR can '
        'pause or take down a listing that breaks the code of conduct.',
  ),
  PitchFaq(
    id: 'who',
    question: 'Who will I be mentoring?',
    answer:
        'ICR members across corporate real estate and facility management: students and graduates, people two or '
        'three years in who are trying to make a step up, and mid-career professionals moving between '
        'specialisms. You see their goals and their message before you decide.',
  ),
  PitchFaq(
    id: 'matching',
    question: 'How are mentors and mentees matched?',
    answer:
        'Members can browse and ask you directly. We also rank the fit on five things: how well your expertise '
        'covers what they need, the gap between your experience and theirs, whether you hold the certification they '
        'are working toward, location and language, and industry sector.',
  ),
  PitchFaq(
    id: 'privacy',
    question: 'Is what we discuss private?',
    answer:
        'Yes. Notes and the relationship timeline are shared between the two of you and are not readable by ICR '
        'staff. Administrators can see that a mentorship exists and its status, never what is said inside it.',
  ),
  PitchFaq(
    id: 'stopping',
    question: 'Can I stop?',
    answer:
        'At any point. Pause your profile to stop new requests while keeping current mentorships, or end a '
        'mentorship early with a reason the other person sees. You can also withdraw your profile once your active '
        'mentorships have finished.',
  ),
  PitchFaq(
    id: 'certification',
    question: 'Do I need an ICR certification to mentor?',
    answer:
        'No. Certifications strengthen a profile and help you match with people pursuing the same credential, but '
        'experience is what matters. Plenty of the most useful mentors are certified by doing the job for twenty '
        'years.',
  ),
];
