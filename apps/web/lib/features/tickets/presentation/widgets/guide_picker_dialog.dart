import 'package:flutter/material.dart';
import 'package:turla_core/turla_core.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/constants/strings.dart';
import '../../../../core/utils/failure_messages.dart';
import '../../../staff/domain/entities/staff_member.dart';
import '../../../tours/domain/entities/departure.dart';
import '../utils/participant_display.dart';

/// Tarihin tur sorumlusunu seçme penceresi ("Atanmadı" da seçilebilir).
Future<void> showGuidePickerDialog(
  BuildContext context, {
  required List<StaffMember> guides,
  required String? currentGuideId,
  required Future<ActionResult<Departure>> Function(String? guideId) onSubmit,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) =>
      _GuidePickerDialog(guides: guides, currentGuideId: currentGuideId, onSubmit: onSubmit),
);

class _GuidePickerDialog extends StatefulWidget {
  const _GuidePickerDialog({
    required this.guides,
    required this.currentGuideId,
    required this.onSubmit,
  });

  final List<StaffMember> guides;
  final String? currentGuideId;
  final Future<ActionResult<Departure>> Function(String? guideId) onSubmit;

  @override
  State<_GuidePickerDialog> createState() => _GuidePickerDialogState();
}

class _GuidePickerDialogState extends State<_GuidePickerDialog> {
  late String? _guideId = widget.guides.any((g) => g.id == widget.currentGuideId)
      ? widget.currentGuideId
      : null;
  bool _submitting = false;
  String? _error;

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final result = await widget.onSubmit(_guideId);
    if (!mounted) return;
    if (result.isSuccess) {
      Navigator.pop(context);
    } else {
      setState(() {
        _submitting = false;
        _error = result.failure!.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text(AppStrings.changeGuideTitle),
      content: SizedBox(
        width: AppSizes.dialogWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.guides.isEmpty)
              Text(AppStrings.noActiveGuides, style: textTheme.bodySmall)
            else
              DropdownButtonFormField<String?>(
                style: PanelTextStyles.body,
                initialValue: _guideId,
                menuMaxHeight: AppSizes.dropdownMenuMaxHeight,
                decoration: const InputDecoration(labelText: AppStrings.departureGuideLabel),
                items: [
                  const DropdownMenuItem<String?>(child: Text(AppStrings.noGuide)),
                  for (final guide in widget.guides)
                    DropdownMenuItem<String?>(value: guide.id, child: Text(guide.optionLabel)),
                ],
                onChanged: _submitting ? null : (value) => setState(() => _guideId = value),
              ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(_error!, style: textTheme.bodyMedium?.copyWith(color: AppColors.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text(AppStrings.cancel),
        ),
        if (widget.guides.isNotEmpty)
          FilledButton(onPressed: _submitting ? null : _submit, child: const Text(AppStrings.save)),
      ],
    );
  }
}
