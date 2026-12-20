import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';

/// Hears that the member saved a mentor, or took the save back: `(mentorProfileId, saved)`.
typedef MentorSaveListener = void Function(String mentorProfileId, bool saved);

/// The member's saved mentors as one state across the screens, as the website keeps them in one query
/// (`useSavedMentorIds`, read by every `MentorSaveButton`): every save or take-back that went through is told here, and
/// every screen that draws a mentor's heart, or lists the saved mentors, follows it. A heart saved on a mentor's page
/// is filled on Find Mentors' card when the member comes back, and the other way round.
///
/// It also keeps, for the session, what was chosen and in which order ([mark], [chosenSince]), so a list a screen
/// read before a choice can lay the choice over it, and a list read after it keeps what it read.
class MentorSaves {
  MentorSaves._();

  /// The app's one record.
  static final MentorSaves instance = MentorSaves._();

  final _listeners = <MentorSaveListener>[];
  final _choices = <String, ({bool saved, int at})>{};
  int _clock = 0;

  /// Tells [listener] of every save from now on; the returned function stops it (a screen's `dispose`).
  VoidCallback listen(MentorSaveListener listener) {
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }

  /// [mentorProfileId] is now saved (or not): every listening screen follows. Only a save that went through is told.
  void announce(String mentorProfileId, {required bool saved}) {
    _choices[mentorProfileId] = (saved: saved, at: ++_clock);
    for (final listener in List.of(_listeners)) {
      listener(mentorProfileId, saved);
    }
  }

  /// Where the record stands now: a read that starts here is newer than every choice made so far.
  int get mark => _clock;

  /// The member's choice for [mentorProfileId] made after [mark], or null when there was none since.
  bool? chosenSince(String mentorProfileId, int mark) {
    final choice = _choices[mentorProfileId];
    return choice != null && choice.at > mark ? choice.saved : null;
  }
}

/// One screen's taps on mentors' hearts, on their way to the API ([toggle]). Each tap is drawn at once, and is sent
/// once the tap before it on the same mentor has its answer, so the API takes a quick save-then-unsave in the order it
/// was made. Only the answer to a mentor's last tap settles the heart: when that tap was refused, the heart turns back
/// to what the API holds; and when any of the taps went through, the other screens are told ([MentorSaves.announce]).
/// An earlier tap's answer changes nothing on screen, so a heart never turns back on for a moment, here or elsewhere.
class MentorSaveQueue {
  final _runs = <String, _SaveRun>{};

  /// Whether a tap on [mentorProfileId] still waits for its answer.
  bool sending(String mentorProfileId) => _runs.containsKey(mentorProfileId);

  /// What the API holds for [mentorProfileId], read while a tap on it is on its way (a page's own read of the saved
  /// mentors): a refused tap turns the heart back to it. A tap that already went through is newer, and the read is
  /// left out.
  void learned(String mentorProfileId, {required bool saved}) {
    final run = _runs[mentorProfileId];
    if (run != null && !run.wentThrough) run.held = saved;
  }

  /// Turns [mentorProfileId]'s heart from [shown] to the other state: [draw] shows a state, [send] asks the API for
  /// it. The API's sentence when it refused this tap; null when it went through.
  Future<String?> toggle(
    String mentorProfileId, {
    required bool shown,
    required void Function(bool saved) draw,
    required Future<void> Function(bool saved) send,
  }) async {
    final run = _runs.putIfAbsent(mentorProfileId, () => _SaveRun(shown));
    final next = !shown;
    final tap = ++run.taps;
    draw(next);
    // The first tap goes at once; a later one waits for the answer to the tap before it.
    final answer = tap == 1 ? Future.sync(() => send(next)) : run.sent.then((_) => send(next));
    run.sent = answer.then((_) {}, onError: (Object _) {});
    String? refusal;
    try {
      await answer;
      run
        ..held = next
        ..wentThrough = true;
    } catch (e) {
      refusal = ApiError.from(e).message;
    }
    if (tap == run.taps) {
      _runs.remove(mentorProfileId);
      if (refusal != null) draw(run.held);
      if (run.wentThrough) MentorSaves.instance.announce(mentorProfileId, saved: run.held);
    }
    return refusal;
  }
}

/// A mentor's taps while any of them waits for its answer.
class _SaveRun {
  _SaveRun(this.held);

  /// What the API holds, as far as the screen knows: the heart before the first tap, then each tap that went through.
  bool held;

  /// Whether any of the taps went through, so the other screens are told.
  bool wentThrough = false;

  /// The taps so far; the answer to the last one settles the heart.
  int taps = 0;

  /// The last tap's request, settled either way: the next tap is sent after it.
  Future<void> sent = Future<void>.value();
}
