import '../jobs/employer/api_hiring_repository.dart';
import '../jobs/employer/hiring_repository.dart';
import 'api_hire_repository.dart';
import 'demo_hire_repository.dart';
import 'hire_models.dart';

/// Where the Hire screens read what the employer source does not: who is looking, the panels they sit on, the
/// hiring report and two counts. Everything else (the bell, a résumé's bytes, an interview's page, the company's
/// jobs and applicants) stays with the [HiringRepository] the Jobs area already holds.
abstract class HireRepository {
  /// `GET /auth/me` and `GET /me/companies`, and `GET /employer-verification/gate` for a company admin.
  Future<HireViewer> viewer();

  /// `GET /interviews/mine`: every round the person sits on the panel of, oldest first.
  Future<List<PanelInterview>> myInterviews();

  /// `GET /analytics/recruiter?days=`: the company's hiring over the last [days].
  Future<RecruiterReport> recruiterReport({int days = 30});

  /// `GET /applications?stage=&limit=1`: how many applications sit at [stage] (APPLIED, INTERVIEW).
  Future<int> applicationsAt(String stage);

  /// `GET /jobs?companyId=&status=OPEN&limit=1`: how many of the company's jobs are open.
  Future<int> openJobs(String companyId);
}

/// The API's beside the API's employer source (one client, one sign-in), the sample content beside the demo's.
HireRepository hireRepositoryFor(HiringRepository hiring, {DateTime Function()? clock}) =>
    hiring is ApiHiringRepository ? ApiHireRepository(api: hiring.api) : DemoHireRepository(now: clock?.call());
