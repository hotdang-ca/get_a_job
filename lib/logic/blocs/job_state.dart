import 'package:equatable/equatable.dart';
import '../../data/models/job_model.dart';

const Object _unset = Object();

enum JobLoadingStatus { initial, loading, success, failure }

class JobState extends Equatable {
  final JobLoadingStatus status;
  final List<Job> allJobs;
  final List<Job> jobs;
  final String? errorMessage;
  final String? lastUploadedResumeUrl;
  final String? lastGeneratedCoverLetter;
  final bool isUploading;
  final bool isGenerating;
  final String? searchText;

  const JobState({
    this.status = JobLoadingStatus.initial,
    this.allJobs = const [],
    this.jobs = const [],
    this.errorMessage,
    this.lastUploadedResumeUrl,
    this.lastGeneratedCoverLetter,
    this.isUploading = false,
    this.isGenerating = false,
    this.searchText,
  });

  JobState copyWith({
    JobLoadingStatus? status,
    List<Job>? allJobs,
    List<Job>? jobs,
    Object? errorMessage = _unset,
    Object? lastUploadedResumeUrl = _unset,
    Object? lastGeneratedCoverLetter = _unset,
    bool? isUploading,
    bool? isGenerating,
    Object? searchText = _unset,
  }) {
    return JobState(
      status: status ?? this.status,
      allJobs: allJobs ?? this.allJobs,
      jobs: jobs ?? this.jobs,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      lastUploadedResumeUrl: identical(lastUploadedResumeUrl, _unset)
          ? this.lastUploadedResumeUrl
          : lastUploadedResumeUrl as String?,
      lastGeneratedCoverLetter: identical(lastGeneratedCoverLetter, _unset)
          ? this.lastGeneratedCoverLetter
          : lastGeneratedCoverLetter as String?,
      isUploading: isUploading ?? this.isUploading,
      isGenerating: isGenerating ?? this.isGenerating,
      searchText:
          identical(searchText, _unset) ? this.searchText : searchText as String?,
    );
  }

  @override
  List<Object?> get props => [
        status,
        allJobs,
        jobs,
        errorMessage,
        lastUploadedResumeUrl,
        lastGeneratedCoverLetter,
        isUploading,
        isGenerating,
        searchText,
      ];
}
