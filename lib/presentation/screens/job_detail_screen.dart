import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import '../../data/models/job_model.dart';
import '../../logic/blocs/job_bloc.dart';
import '../../logic/blocs/job_state.dart';
import '../../logic/blocs/job_event.dart';
import '../../data/services/guest_storage_service.dart';
import '../widgets/account_request_dialog.dart';
import '../widgets/resumes_dialog.dart';

class JobDetailScreen extends StatefulWidget {
  final Job? job;
  final bool isGuestMode;

  const JobDetailScreen({
    super.key,
    this.job,
    this.isGuestMode = false,
  });

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  final FocusNode _titleFocusNode = FocusNode();

  late TextEditingController _companyController;
  final FocusNode _companyFocusNode = FocusNode();

  late TextEditingController _locationController;
  final FocusNode _locationFocusNode = FocusNode();

  late TextEditingController _payRangeController;
  final FocusNode _payRangeFocusNode = FocusNode();

  late TextEditingController _descriptionController;
  final FocusNode _descriptionFocusNode = FocusNode();

  final FocusNode _statusFocusNode = FocusNode();
  final FocusNode _sourceFocusNode = FocusNode();
  final FocusNode _createdAtFocusNode = FocusNode();
  final FocusNode _closingDateFocusNode = FocusNode();

  late JobStatus _status;
  late JobSource _source;
  DateTime? _closingDate;
  late DateTime _createdAt;
  String? _resumeUrl;
  String? _coverLetter;
  late final String _tempJobId;
  bool _hasBeenSaved = false; // Track if job has been saved to DB

  final List<JobStatus> _statuses = JobStatus.values;
  final List<JobSource> _sources = JobSource.values;

  @override
  void initState() {
    super.initState();
    _tempJobId = const Uuid().v4();
    _titleController = TextEditingController(text: widget.job?.title ?? '');
    _companyController = TextEditingController(text: widget.job?.company ?? '');
    _locationController =
        TextEditingController(text: widget.job?.location ?? '');
    _payRangeController =
        TextEditingController(text: widget.job?.payRange ?? '');
    _descriptionController =
        TextEditingController(text: widget.job?.description ?? '');
    _status = widget.job?.status ?? JobStatus.toApply;
    _source = widget.job?.source ?? JobSource.linkedIn;

    _closingDate = widget.job?.closingDate;
    _createdAt = widget.job?.createdAt ?? DateTime.now();
    _resumeUrl = widget.job?.resumeUrl;
    _coverLetter = widget.job?.coverLetter;
    _hasBeenSaved =
        widget.job != null; // If editing existing job, it's already saved

    // Clear any stale BLoC state from previous screen visits
    context.read<JobBloc>().add(const ClearJobState());
  }

  @override
  void dispose() {
    _titleController.dispose();
    _titleFocusNode.dispose();
    _companyController.dispose();
    _companyFocusNode.dispose();
    _locationController.dispose();
    _locationFocusNode.dispose();
    _payRangeController.dispose();
    _payRangeFocusNode.dispose();
    _descriptionController.dispose();
    _descriptionFocusNode.dispose();
    _createdAtFocusNode.dispose();
    _closingDateFocusNode.dispose();
    _statusFocusNode.dispose();
    _sourceFocusNode.dispose();

    super.dispose();
  }

  void _saveJob() {
    if (_formKey.currentState!.validate()) {
      final job = Job(
        id: widget.job?.id ?? _tempJobId,
        title: _titleController.text,
        company: _companyController.text,
        source: _source,
        location: _locationController.text,
        payRange: _payRangeController.text,
        description: _descriptionController.text,
        status: _status,
        createdAt: _createdAt,
        closingDate: _closingDate,
        coverLetter: _coverLetter,
        resumeUrl: _resumeUrl,
      );

      // Use AddJob only if never saved before, otherwise use UpdateJob
      if (!_hasBeenSaved) {
        context.read<JobBloc>().add(AddJob(job));
        _hasBeenSaved = true; // Mark as saved
      } else {
        context.read<JobBloc>().add(UpdateJob(job));
      }

      // Don't pop - stay on page and show toast
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Job saved successfully!')),
      );
    }
  }

  void _deleteJob() {
    if (widget.job != null) {
      context.read<JobBloc>().add(DeleteJob(widget.job!.id));
      Navigator.pop(context);
    }
  }

  Future<void> _generateCoverLetter() async {
    // Construct the job object first to use in checks and generation
    final job = Job(
      id: widget.job?.id ?? _tempJobId,
      title: _titleController.text,
      company: _companyController.text,
      source: _source,
      location: _locationController.text,
      payRange: _payRangeController.text,
      description: _descriptionController.text,
      status: _status,
      createdAt: _createdAt,
      closingDate: _closingDate,
      resumeUrl: _resumeUrl,
    );

    if (_status != JobStatus.toApply) {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Cannot Generate Cover Letter'),
          content: const Text(
              'The generated cover letter can only be modified when the job is in To Apply status.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    if (widget.isGuestMode) {
      final guestService = GuestStorageService();
      final canGenerate = await guestService.canGenerateCoverLetter();

      if (!canGenerate && mounted) {
        showDialog(
          context: context,
          builder: (context) => const AccountRequestDialog(),
        );
        return;
      }

      // If allowed, increment count
      await guestService.incrementGenerationCount();
    }

    if (!mounted) return;
    context.read<JobBloc>().add(GenerateCoverLetter(job));
  }

  Future<void> _uploadResume() async {
    if (!widget.isGuestMode) {
      final url = await showDialog<String>(
        context: context,
        builder: (context) => const ResumesDialog(),
      );

      if (!mounted) return;
      if (url != null) {
        setState(() {
          _resumeUrl = url;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Resume Linked!')),
        );
        _saveJob();
      }
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx'],
      withData: true, // Important for Web
    );

    if (!mounted) return;
    if (result != null) {
      final file = result.files.single;
      if (file.bytes != null) {
        final jobId = widget.job?.id ?? _tempJobId;

        context.read<JobBloc>().add(UploadResume(
              jobId: jobId,
              fileBytes: file.bytes!,
              fileName: file.name,
            ));
      }
    }
  }

  Future<void> _selectDate(BuildContext context,
      {required bool isClosingDate}) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate:
          isClosingDate ? (_closingDate ?? DateTime.now()) : _createdAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2101),
    );
    if (picked != null) {
      setState(() {
        if (isClosingDate) {
          _closingDate = picked;
        } else {
          _createdAt = picked;
        }
      });
    }
  }

  Future<void> _launchUrl(Uri url) async {
    if (!await launchUrl(url)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not launch ${url.toString()}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.job != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Job' : 'Add Job'),
        actions: [
          if (isEditing)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _deleteJob,
            ),
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saveJob,
          ),
        ],
      ),
      body: BlocListener<JobBloc, JobState>(
        listener: (context, state) {
          if (state.lastUploadedResumeUrl != null) {
            final resumeUrl = state.lastUploadedResumeUrl!;
            // Clear the one-time value first, so later state changes do not
            // run this block again (it calls _saveJob, which emits more state).
            context.read<JobBloc>().add(const ClearJobState());
            setState(() {
              _resumeUrl = resumeUrl;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Resume uploaded successfully!')),
            );

            // Auto-save the job after resume upload
            _saveJob();
          }
          if (state.lastGeneratedCoverLetter != null) {
            final coverLetter = state.lastGeneratedCoverLetter!;
            // Clear the one-time value so the snackbar shows only once.
            context.read<JobBloc>().add(const ClearJobState());
            setState(() {
              _coverLetter = coverLetter;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Cover Letter generated successfully!')),
            );
          }
          if (state.status == JobLoadingStatus.failure &&
              state.errorMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error: ${state.errorMessage}')),
            );
          }
        },
        child: Form(
          key: _formKey,
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth > 900) {
                return _buildDesktopLayout();
              } else {
                return _buildMobileLayout();
              }
            },
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 1,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                FocusScope(
                  node: FocusScopeNode(
                    debugLabel: 'MyFormFocusScope',
                  ),
                  child: Column(
                    children: [
                      ..._buildInfoFields(),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saveJob,
                    icon: const Icon(Icons.save),
                    label: const Text('Save Job'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          flex: 2,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Description',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 15,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'Paste job description here...',
                  ),
                ),
                const SizedBox(height: 16),
                BlocBuilder<JobBloc, JobState>(
                  builder: (context, state) {
                    return OutlinedButton.icon(
                      onPressed: state.isUploading ? null : _uploadResume,
                      icon: state.isUploading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.upload_file),
                      label: Text(
                        state.isUploading
                            ? 'Uploading...'
                            : (_resumeUrl != null
                                ? 'Resume Uploaded'
                                : 'Upload Resume'),
                      ),
                    );
                  },
                ),
                if (_resumeUrl != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        Text(
                          'Resume linked',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: Colors.green),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () {
                            _launchUrl(Uri.parse(_resumeUrl!));
                          },
                          icon: const Icon(Icons.download, size: 16),
                          label: const Text('Download'),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          flex: 2,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Cover Letter',
                        style: Theme.of(context).textTheme.titleMedium),
                    Row(
                      children: [
                        if (_coverLetter != null && _coverLetter!.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.copy, size: 18),
                            onPressed: () {
                              Clipboard.setData(
                                  ClipboardData(text: _coverLetter!));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Cover letter copied to clipboard!')),
                              );
                            },
                            tooltip: 'Copy to clipboard',
                          ),
                        BlocBuilder<JobBloc, JobState>(
                          builder: (context, state) {
                            return FilledButton.icon(
                              onPressed: state.isGenerating
                                  ? null
                                  : _generateCoverLetter,
                              icon: state.isGenerating
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.auto_awesome),
                              label: Text(state.isGenerating
                                  ? 'Generating...'
                                  : 'Generate'),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest
                        .withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant),
                  ),
                  constraints: const BoxConstraints(minHeight: 300),
                  child: SelectableText(
                    _coverLetter ?? 'No cover letter generated yet.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          ..._buildInfoFields(),
          const SizedBox(height: 24),
          TextFormField(
            controller: _descriptionController,
            maxLines: 10,
            decoration: const InputDecoration(
              labelText: 'Description',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          BlocBuilder<JobBloc, JobState>(
            builder: (context, state) {
              return OutlinedButton.icon(
                onPressed: state.isUploading ? null : _uploadResume,
                icon: state.isUploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_file),
                label: Text(
                  state.isUploading
                      ? 'Uploading...'
                      : (_resumeUrl != null
                          ? 'Resume Uploaded'
                          : 'Upload Resume'),
                ),
              );
            },
          ),
          if (_resumeUrl != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Text(
                    'Resume linked',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: Colors.green),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () {
                      _launchUrl(Uri.parse(_resumeUrl!));
                    },
                    icon: const Icon(Icons.download, size: 16),
                    label: const Text('Download'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Cover Letter',
                  style: Theme.of(context).textTheme.titleMedium),
              Row(
                children: [
                  if (_coverLetter != null && _coverLetter!.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _coverLetter!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content:
                                  Text('Cover letter copied to clipboard!')),
                        );
                      },
                      tooltip: 'Copy to clipboard',
                    ),
                  BlocBuilder<JobBloc, JobState>(
                    builder: (context, state) {
                      return FilledButton.icon(
                        onPressed:
                            state.isGenerating ? null : _generateCoverLetter,
                        icon: state.isGenerating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.auto_awesome),
                        label: Text(
                            state.isGenerating ? 'Generating...' : 'Generate'),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            _coverLetter ?? 'No cover letter generated yet.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saveJob,
              icon: const Icon(Icons.save),
              label: const Text('Save Job'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildInfoFields() {
    return [
      TextFormField(
        focusNode: _titleFocusNode,
        controller: _titleController,
        decoration: const InputDecoration(labelText: 'Job Title'),
        validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
      ),
      const SizedBox(height: 16),
      TextFormField(
        focusNode: _companyFocusNode,
        controller: _companyController,
        decoration: const InputDecoration(labelText: 'Company'),
      ),
      const SizedBox(height: 16),
      DropdownButtonFormField<JobSource>(
        focusNode: _sourceFocusNode,
        initialValue: _source,
        decoration: const InputDecoration(labelText: 'Source'),
        items: _sources
            .map((s) => DropdownMenuItem(value: s, child: Text(s.displayName)))
            .toList(),
        onChanged: (value) {
          if (value != null) setState(() => _source = value);
        },
      ),
      const SizedBox(height: 16),
      DropdownButtonFormField<JobStatus>(
        focusNode: _statusFocusNode,
        initialValue: _status,
        decoration: const InputDecoration(labelText: 'Status'),
        items: _statuses
            .map((s) => DropdownMenuItem(value: s, child: Text(s.displayName)))
            .toList(),
        onChanged: (value) {
          if (value != null) setState(() => _status = value);
        },
      ),
      const SizedBox(height: 16),
      TextFormField(
        focusNode: _locationFocusNode,
        controller: _locationController,
        decoration: const InputDecoration(labelText: 'Location'),
      ),
      const SizedBox(height: 16),
      TextFormField(
        focusNode: _payRangeFocusNode,
        controller: _payRangeController,
        decoration: const InputDecoration(labelText: 'Pay Range'),
      ),
      const SizedBox(height: 16),
      InkWell(
        focusNode: _closingDateFocusNode,
        onTap: () => _selectDate(context, isClosingDate: true),
        child: InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Closing Date',
            suffixIcon: Icon(Icons.calendar_today),
          ),
          child: Text(
            _closingDate != null
                ? "${_closingDate!.year}-${_closingDate!.month}-${_closingDate!.day}"
                : 'Select Date',
          ),
        ),
      ),
      const SizedBox(height: 16),
      InkWell(
        focusNode: _createdAtFocusNode,
        onTap: () => _selectDate(context, isClosingDate: false),
        child: InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Created On',
            suffixIcon: Icon(Icons.calendar_today),
          ),
          child: Text(
            "${_createdAt.year}-${_createdAt.month}-${_createdAt.day}",
          ),
        ),
      ),
    ];
  }
}
