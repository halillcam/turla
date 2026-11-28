import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:turla_core/turla_core.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/constants/strings.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/utils/failure_messages.dart';
import '../../../../core/widgets/dialogs.dart';
import '../../../../core/widgets/panel_page.dart';
import '../../../../core/widgets/status_view.dart';
import '../../domain/entities/staff_member.dart';
import '../cubit/staff_cubit.dart';
import '../widgets/account_form_dialog.dart';
import '../widgets/member_table.dart';

/// Tur sorumluları ve dışarıdan eklenen müşteriler: liste ve şifre sıfırlama.
/// Hesaplar bir tur tarihinin penceresinden açılır ("Yeni tur sorumlusu", "Dış müşteri ekle").
class StaffScreen extends StatelessWidget {
  const StaffScreen({required this.companyId, super.key});

  final String companyId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<StaffCubit>(param1: companyId)..load(),
      child: const _StaffView(),
    );
  }
}

class _StaffView extends StatelessWidget {
  const _StaffView();

  Future<void> _resetPassword(BuildContext context, StaffCubit cubit, StaffMember member) async {
    final confirmed = await showConfirmDialog(
      context,
      title: AppStrings.resetPasswordTitle,
      message: '${member.fullName} (${member.loginId})\n\n${AppStrings.resetPasswordMessage}',
      confirmLabel: AppStrings.resetPasswordConfirm,
    );
    if (!confirmed || !context.mounted) return;
    final result = await cubit.resetPassword(member);
    if (!context.mounted) return;
    if (result.isSuccess) {
      await showPasswordResetDialog(context, member, result.value!);
    } else {
      showMessage(context, result.failure!.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StaffCubit>().state;
    final cubit = context.read<StaffCubit>();

    return DefaultTabController(
      length: 2,
      child: PanelPage(
        title: AppStrings.staffTitle,
        child: switch (state.status) {
          LoadStatus.initial || LoadStatus.loading => const StatusView.loading(),
          LoadStatus.failure => StatusView.message(
            message: state.loadFailure!.message,
            onAction: cubit.load,
          ),
          LoadStatus.ready => Column(
            children: [
              const TabBar(
                tabs: [
                  Tab(text: AppStrings.guidesTab),
                  Tab(text: AppStrings.customersTab),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _HintedTable(
                      hint: AppStrings.guidesTourHint,
                      table: MemberTable(
                        members: state.guides,
                        emptyMessage: AppStrings.guidesEmpty,
                        enabled: !state.isBusy,
                        onResetPassword: (m) => _resetPassword(context, cubit, m),
                      ),
                    ),
                    _HintedTable(
                      hint: AppStrings.customersTourHint,
                      table: MemberTable(
                        members: state.customers,
                        emptyMessage: AppStrings.customersEmpty,
                        enabled: !state.isBusy,
                        onResetPassword: (m) => _resetPassword(context, cubit, m),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        },
      ),
    );
  }
}

/// Üstte yol tarifi bandı, altta tablo.
class _HintedTable extends StatelessWidget {
  const _HintedTable({required this.hint, required this.table});

  final String hint;
  final Widget table;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: AppPaddings.verticalLg,
          child: ToneBanner(message: hint),
        ),
        Expanded(child: table),
      ],
    );
  }
}
