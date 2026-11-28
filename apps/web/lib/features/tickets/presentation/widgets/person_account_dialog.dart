import 'package:flutter/material.dart';
import 'package:turla_core/turla_core.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/constants/strings.dart';
import '../../../../core/utils/failure_messages.dart';
import '../../../../core/utils/validators.dart';
import '../cubit/participants_cubit.dart';

/// Tarih penceresinden hesap açma formu (dış müşteri ya da tur sorumlusu): ad soyad +
/// telefon. [onSubmit] başarılıysa sonuç döner, değilse hata pencerede kalır.
Future<NewLogin?> showPersonAccountDialog(
  BuildContext context, {
  required String title,
  required String hint,
  required String submitLabel,
  required Future<ActionResult<NewLogin>> Function(String fullName, String phone) onSubmit,
}) => showDialog<NewLogin>(
  context: context,
  barrierDismissible: false,
  builder: (_) =>
      _PersonAccountDialog(title: title, hint: hint, submitLabel: submitLabel, onSubmit: onSubmit),
);

/// Açılan hesabın giriş kimliği ve geçici şifresi (bir kez gösterilir). İkinci adım
/// (bilet kesme / tarihe atama) başarısızsa [failedHint] kırmızıyla gösterilir.
Future<void> showNewLoginDialog(
  BuildContext context, {
  required String title,
  required NewLogin login,
  required String hint,
  required String failedHint,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: SizedBox(
      width: AppSizes.dialogWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            '${AppStrings.accountCreatedLoginId}: ${login.loginId}',
            style: PanelTextStyles.mono,
          ),
          const SizedBox(height: AppSpacing.sm),
          SelectableText(
            '${AppStrings.temporaryPasswordLabel}: ${login.password}',
            style: PanelTextStyles.mono,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            login.completed ? hint : failedHint,
            style: login.completed ? null : PanelTextStyles.body.copyWith(color: AppColors.error),
          ),
        ],
      ),
    ),
    actions: [
      FilledButton(onPressed: () => Navigator.pop(context), child: const Text(AppStrings.close)),
    ],
  ),
);

class _PersonAccountDialog extends StatefulWidget {
  const _PersonAccountDialog({
    required this.title,
    required this.hint,
    required this.submitLabel,
    required this.onSubmit,
  });

  final String title;
  final String hint;
  final String submitLabel;
  final Future<ActionResult<NewLogin>> Function(String fullName, String phone) onSubmit;

  @override
  State<_PersonAccountDialog> createState() => _PersonAccountDialogState();
}

class _PersonAccountDialogState extends State<_PersonAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final result = await widget.onSubmit(_name.text, _phone.text);
    if (!mounted) return;
    if (result.isSuccess) {
      Navigator.pop(context, result.value);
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
      title: Text(widget.title),
      content: SizedBox(
        width: AppSizes.dialogWidth,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.hint, style: textTheme.bodySmall),
              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                controller: _name,
                enabled: !_submitting,
                autofocus: true,
                decoration: const InputDecoration(labelText: AppStrings.fullNameLabel),
                validator: Validators.name,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _phone,
                enabled: !_submitting,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: AppStrings.phoneLabel),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(_error!, style: textTheme.bodyMedium?.copyWith(color: AppColors.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(onPressed: _submitting ? null : _submit, child: Text(widget.submitLabel)),
      ],
    );
  }
}
