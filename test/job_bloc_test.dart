import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:get_a_job/data/models/job_model.dart';
import 'package:get_a_job/data/repositories/job_repository.dart';
import 'package:get_a_job/logic/blocs/job_bloc.dart';
import 'package:get_a_job/logic/blocs/job_event.dart';
import 'package:get_a_job/logic/blocs/job_state.dart';

class FakeJobRepository implements JobRepository {
  List<Job> jobs;

  FakeJobRepository(this.jobs);

  @override
  Future<List<Job>> getJobs() async => List<Job>.from(jobs);

  @override
  Future<Job> addJob(Job job) async {
    jobs.add(job);
    return job;
  }

  @override
  Future<void> updateJob(Job job) async {
    final index = jobs.indexWhere((j) => j.id == job.id);
    if (index != -1) jobs[index] = job;
  }

  @override
  Future<void> updateJobPositions(List<Job> jobs) async {}

  @override
  Future<void> deleteJob(String id) async {
    jobs.removeWhere((j) => j.id == id);
  }

  @override
  Future<String> uploadResume(
      String jobId, Uint8List fileBytes, String fileName) async {
    return 'https://example.com/$fileName';
  }

  @override
  Future<String> generateCoverLetter(Job job) async {
    return 'Cover letter';
  }
}

Job _job(
  String id, {
  required String title,
  String? company,
  String? location,
}) {
  return Job(
    id: id,
    title: title,
    company: company,
    location: location,
    createdAt: DateTime(2026, 1, 1),
    status: JobStatus.toApply,
  );
}

void main() {
  late List<Job> seedJobs;
  late FakeJobRepository repository;
  late JobBloc bloc;

  setUp(() async {
    seedJobs = [
      _job('1', title: 'Flutter Developer', company: 'Acme', location: 'Toronto'),
      _job('2', title: 'Data Analyst', company: 'Globex', location: 'Montreal'),
      _job('3', title: 'Backend Engineer', company: 'Initech', location: 'Vancouver'),
    ];
    repository = FakeJobRepository(seedJobs);
    bloc = JobBloc(jobRepository: repository);
    bloc.add(LoadJobs());
    await bloc.stream.firstWhere(
        (state) => state.status == JobLoadingStatus.success);
  });

  tearDown(() async {
    await bloc.close();
  });

  Future<List<Job>> search(String text) async {
    bloc.add(JobSearched(text));
    final state = await bloc.stream.firstWhere((s) => s.searchText == text);
    return state.jobs;
  }

  test('empty query returns all jobs', () async {
    final result = await search('');
    expect(result.length, 3);
  });

  test('matches title case-insensitively', () async {
    final result = await search('FLUTTER');
    expect(result.map((j) => j.id), ['1']);
  });

  test('matches company case-insensitively', () async {
    final result = await search('globex');
    expect(result.map((j) => j.id), ['2']);
  });

  test('matches location case-insensitively', () async {
    final result = await search('vancouver');
    expect(result.map((j) => j.id), ['3']);
  });

  test('trims whitespace from query', () async {
    final result = await search('  analyst  ');
    expect(result.map((j) => j.id), ['2']);
  });

  test('returns no jobs when nothing matches', () async {
    final result = await search('no-such-job');
    expect(result, isEmpty);
  });

  test('search does not call repository again', () async {
    repository.jobs = [];
    final result = await search('flutter');
    expect(result.map((j) => j.id), ['1']);
  });

  test('filter stays active after LoadJobs', () async {
    await search('acme');
    bloc.add(LoadJobs());
    final state = await bloc.stream.firstWhere((s) =>
        s.status == JobLoadingStatus.success && s.searchText == 'acme');
    expect(state.jobs.map((j) => j.id), ['1']);
    expect(state.allJobs.length, 3);
  });

  test('search while loading keeps status unchanged', () async {
    final result = await search('flutter');
    expect(result.length, 1);
    expect(bloc.state.status, JobLoadingStatus.success);
  });

  test('reorder while filtered updates the full list and keeps the filter',
      () async {
    await search('acme');
    bloc.add(ReorderJob(
      job: seedJobs[2],
      newIndex: 0,
      newStatus: JobStatus.toApply,
    ));
    final state = await bloc.stream.firstWhere(
        (s) => s.allJobs.isNotEmpty && s.allJobs.first.id == '3');
    expect(state.allJobs.map((j) => j.id), ['3', '1', '2']);
    expect(state.allJobs.map((j) => j.position), [0, 1, 2]);
    expect(state.jobs.map((j) => j.id), ['1']);
    expect(state.searchText, 'acme');
  });

  test('copyWith keeps flash fields and can clear them', () {
    const state = JobState(
      errorMessage: 'error',
      lastUploadedResumeUrl: 'url',
      lastGeneratedCoverLetter: 'letter',
      searchText: 'query',
    );

    final kept = state.copyWith(status: JobLoadingStatus.loading);
    expect(kept.errorMessage, 'error');
    expect(kept.lastUploadedResumeUrl, 'url');
    expect(kept.lastGeneratedCoverLetter, 'letter');
    expect(kept.searchText, 'query');

    final cleared = state.copyWith(
      errorMessage: null,
      lastUploadedResumeUrl: null,
      lastGeneratedCoverLetter: null,
      searchText: null,
    );
    expect(cleared.errorMessage, isNull);
    expect(cleared.lastUploadedResumeUrl, isNull);
    expect(cleared.lastGeneratedCoverLetter, isNull);
    expect(cleared.searchText, isNull);
  });

  test('UploadResume sets the url and ClearJobState removes it', () async {
    bloc.add(UploadResume(
      jobId: '1',
      fileBytes: Uint8List.fromList([1, 2, 3]),
      fileName: 'resume.pdf',
    ));
    final uploaded = await bloc.stream.firstWhere(
        (s) => s.lastUploadedResumeUrl != null);
    expect(uploaded.lastUploadedResumeUrl, 'https://example.com/resume.pdf');

    bloc.add(const ClearJobState());
    final cleared = await bloc.stream.firstWhere(
        (s) => s.lastUploadedResumeUrl == null);
    expect(cleared.lastUploadedResumeUrl, isNull);
    expect(cleared.jobs.length, 3);
  });

  test('later LoadJobs does not bring back a cleared upload url', () async {
    bloc.add(UploadResume(
      jobId: '1',
      fileBytes: Uint8List.fromList([1, 2, 3]),
      fileName: 'resume.pdf',
    ));
    await bloc.stream.firstWhere((s) => s.lastUploadedResumeUrl != null);

    bloc.add(const ClearJobState());
    await bloc.stream.firstWhere((s) => s.lastUploadedResumeUrl == null);

    bloc.add(LoadJobs());
    final reloaded = await bloc.stream.firstWhere(
        (s) => s.status == JobLoadingStatus.success);
    expect(reloaded.lastUploadedResumeUrl, isNull);
  });
}
