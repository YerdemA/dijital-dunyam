import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/projects/data/projects_repository.dart';
import 'package:dijital_dunyam/features/projects/domain/project_cloud.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for a new project's name; pops the created project.
Future<ProjectAccess?> showCreateProjectDialog(
  BuildContext context,
  ProjectsRepository projects,
) {
  final l10n = context.l10n;
  return showDialog<ProjectAccess>(
    context: context,
    builder: (_) => ProjectDialog(
      title: l10n.projectCreateDialog,
      label: l10n.projectName,
      action: l10n.projectCreate,
      maxLength: ProjectDialog.maxNameLength,
      capitalization: TextCapitalization.sentences,
      submit: (name, displayName) =>
          projects.create(name: name, displayName: displayName),
    ),
  );
}

/// Asks for a join code; pops the joined project.
Future<ProjectAccess?> showJoinProjectDialog(
  BuildContext context,
  ProjectsRepository projects,
) {
  final l10n = context.l10n;
  return showDialog<ProjectAccess>(
    context: context,
    builder: (_) => ProjectDialog(
      title: l10n.projectJoinDialog,
      label: l10n.projectCode,
      action: l10n.projectJoin,
      capitalization: TextCapitalization.characters,
      submit: (code, displayName) =>
          projects.join(code: code, displayName: displayName),
    ),
  );
}

/// A required value, the participant's name, and a server call. A failure is
/// shown inside, so nothing typed is lost.
class ProjectDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.label,
    required this.action,
    required this.submit,
    required this.capitalization,
    this.maxLength,
    super.key,
  });

  final String title;
  final String label;
  final String action;
  final int? maxLength;
  final TextCapitalization capitalization;
  final Future<ProjectAccess> Function(String value, String displayName) submit;

  /// Server limits (`projects.name`, `project_members.display_name`).
  static const int maxNameLength = 100;
  static const int maxDisplayNameLength = 60;

  static const ValueKey<String> valueKey = ValueKey('projectDialogValue');
  static const ValueKey<String> submitKey = ValueKey('projectDialogSubmit');

  @override
  State<ProjectDialog> createState() => _ProjectDialogState();
}

class _ProjectDialogState extends State<ProjectDialog> {
  final _value = TextEditingController();
  final _displayName = TextEditingController();
  bool _busy = false;
  ProjectFailure? _failure;

  @override
  void dispose() {
    _value.dispose();
    _displayName.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final value = _value.text.trim();
    if (_busy || value.isEmpty) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final project = await widget.submit(value, _displayName.text.trim());
      if (mounted) Navigator.pop(context, project);
    } on Object catch (e, s) {
      debugPrint('Project dialog failed: $e\n$s');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failure = e is ProjectException ? e.failure : ProjectFailure.server;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final failure = _failure;
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: ProjectDialog.valueKey,
            controller: _value,
            autofocus: true,
            enabled: !_busy,
            textCapitalization: widget.capitalization,
            textInputAction: TextInputAction.next,
            inputFormatters: [
              if (widget.maxLength case final max?)
                LengthLimitingTextInputFormatter(max),
            ],
            decoration: InputDecoration(labelText: widget.label),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _displayName,
            enabled: !_busy,
            textCapitalization: TextCapitalization.words,
            inputFormatters: [
              LengthLimitingTextInputFormatter(
                ProjectDialog.maxDisplayNameLength,
              ),
            ],
            decoration: InputDecoration(labelText: l10n.projectDisplayName),
            onSubmitted: (_) => _submit(),
          ),
          if (failure != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              projectFailureText(l10n, failure),
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.error,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        ValueListenableBuilder(
          valueListenable: _value,
          builder: (context, value, _) => FilledButton(
            key: ProjectDialog.submitKey,
            onPressed: _busy || value.text.trim().isEmpty ? null : _submit,
            child: _busy
                ? const SizedBox.square(
                    dimension: AppSizes.iconSm,
                    child: CircularProgressIndicator(),
                  )
                : Text(widget.action),
          ),
        ),
      ],
    );
  }
}

String projectFailureText(AppLocalizations l10n, ProjectFailure failure) =>
    switch (failure) {
      ProjectFailure.invalidCode => l10n.projectInvalidCode,
      ProjectFailure.network ||
      ProjectFailure.unavailable => l10n.projectCloudUnavailable,
      ProjectFailure.server => l10n.projectGenericError,
    };

String projectRoleLabel(AppLocalizations l10n, ProjectRole role) =>
    switch (role) {
      ProjectRole.owner => l10n.projectRoleOwner,
      ProjectRole.editor => l10n.projectRoleEditor,
      ProjectRole.reader => l10n.projectRoleReader,
    };
