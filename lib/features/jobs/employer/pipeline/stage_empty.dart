/// What a job's pipeline says when a list holds nobody: the website's `PipelineInner` and `StageEmpty` words
/// (`frontend/messages/en/hiring.json`), headings in Title Case.
library;

/// A heading, its sentence and, when there is something to do about it, the button.
class PipelineEmpty {
  const PipelineEmpty(this.title, this.body, {this.action});

  final String title;
  final String body;
  final String? action;
}

/// Nobody has applied to the job at all.
const pipelineNobody = PipelineEmpty(
  'No Applicants Yet',
  'Candidates who apply will appear here, organised by stage. Share the public job link or source candidates to get '
      'started.',
);

/// The filters leave nobody; the button clears them and keeps the stage.
const pipelineNoMatch = PipelineEmpty(
  'No Candidates Match These Filters',
  'Loosen or clear the filters to see the rest of your pipeline.',
  action: 'Clear Filters',
);

/// One stage holds nobody. Screening's sentence drops the website's "Drag a candidate here": the app has no board.
PipelineEmpty stageEmpty(String stage) => switch (stage) {
  'APPLIED' => const PipelineEmpty(
    'No Applicants Yet',
    'There are no new applicants right now. Share the job link or source candidates to build your pipeline.',
  ),
  'SCREENING' => const PipelineEmpty(
    'No Candidates in Screening',
    'No candidates are in screening. Move one from Applied.',
  ),
  'INTERVIEW' => const PipelineEmpty(
    'No Interviews Yet',
    'No interviews are in progress. Move a screened candidate to this stage to schedule one.',
  ),
  'OFFER' => const PipelineEmpty(
    'No Offers Yet',
    'No offers have been sent. Candidates move here once you send them an offer from their profile.',
  ),
  'HIRED' => const PipelineEmpty('No Hires Yet', 'No hires yet. Accepted offers land here automatically.'),
  'REJECTED' => const PipelineEmpty(
    'No Rejected Candidates',
    'No candidates have been rejected. A rejection is final, so candidates listed here cannot be moved back.',
  ),
  _ => pipelineNobody,
};
