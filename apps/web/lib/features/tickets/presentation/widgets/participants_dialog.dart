import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:turla_core/turla_core.dart';

import '../../../../core/bloc/load_status.dart';
import '../../../../core/constants/strings.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/utils/failure_messages.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/dialogs.dart';
import '../../../../core/widgets/status_view.dart';
import '../../../chat/presentation/widgets/departure_chat_dialog.dart';
import '../../../tours/domain/entities/departure.dart';
import '../../domain/entities/participant_ticket.dart';
import '../cubit/participants_cubit.dart';
import '../utils/participant_display.dart';
import 'guide_picker_dialog.dart';
import 'issue_ticket_dialog.dart';
import 'person_account_dialog.dart';
import 'participants_table.dart';

/// Pencere kapanınca tarih tablosunun yerelde güncellenmesi için: güncel tarih
/// (tur sorumlusu değişmiş olabilir) ve satılan koltuk (liste yüklenemediyse null).
class ParticipantsDialogResult {
  const ParticipantsDialogResult({required this.departure, this.soldSeats});

  final Departure departure;
  final int? soldSeats;
}

/// Tarihin merkezi: tur sorumlusu, katılımcılar / biletler, dış müşteri ekleme, sohbet.
Future<ParticipantsDialogResult?> showParticipantsDialog(
  BuildContext context, {
  required String companyId,
  required Departure departure,
}) => showDialog<ParticipantsDialogResult>(
  context: context,
  builder: (_) => BlocProvider(
    create: (_) => getIt<ParticipantsCubit>(param1: companyId, param2: departure)..load(),
    child: const _ParticipantsDialog(),
  ),
);

class _ParticipantsDialog extends StatelessWidget {
  const _ParticipantsDialog();

  Future<void> _issue(BuildContext context) async {
    final cubit = context.read<ParticipantsCubit>();
    await showIssueTicketDialog(
      context,
      customers: cubit.state.customers,
      onSubmit: (customerId, passengerName) async {
        final result = await cubit.issue(customerId: customerId, passengerName: passengerName);
        if (result.isSuccess && context.mounted) showMessage(context, AppStrings.ticketIssued);
        return result;
      },
    );
  }

  Future<void> _addOutsideCustomer(BuildContext context) async {
    final cubit = context.read<ParticipantsCubit>();
    final added = await showPersonAccountDialog(
      context,
      title: AppStrings.addOutsideCustomerTitle,
      hint: AppStrings.addOutsideCustomerHint,
      submitLabel: AppStrings.addOutsideCustomerSubmit,
      onSubmit: (fullName, phone) => cubit.addOutsideCustomer(fullName: fullName, phone: phone),
    );
    if (added == null || !context.mounted) return;
    await showNewLoginDialog(
      context,
      title: AppStrings.outsideCustomerAddedTitle,
      login: added,
      hint: AppStrings.outsideCustomerAddedHint,
      failedHint: AppStrings.outsideCustomerTicketFailed,
    );
  }

  Future<void> _addGuide(BuildContext context) async {
    final cubit = context.read<ParticipantsCubit>();
    final added = await showPersonAccountDialog(
      context,
      title: AppStrings.newGuideTitle,
      hint: AppStrings.newGuideHint,
      submitLabel: AppStrings.newGuideSubmit,
      onSubmit: (fullName, phone) => cubit.addGuide(fullName: fullName, phone: phone),
    );
    if (added == null || !context.mounted) return;
    await showNewLoginDialog(
      context,
      title: AppStrings.guideAddedTitle,
      login: added,
      hint: AppStrings.guideAddedHint,
      failedHint: AppStrings.guideAssignFailed,
    );
  }

  Future<void> _changeGuide(BuildContext context) async {
    final cubit = context.read<ParticipantsCubit>();
    await showGuidePickerDialog(
      context,
      guides: cubit.state.guides,
      currentGuideId: cubit.departure.guideId,
      onSubmit: (guideId) async {
        final result = await cubit.changeGuide(guideId);
        if (result.isSuccess && context.mounted) showMessage(context, AppStrings.guideChanged);
        return result;
      },
    );
  }

  Future<void> _cancel(BuildContext context, ParticipantTicket ticket) async {
    final cubit = context.read<ParticipantsCubit>();
    final confirmed = await showConfirmDialog(
      context,
      title: AppStrings.cancelTicketTitle,
      message: '${ticket.passengerName}\n\n${AppStrings.cancelTicketMessage}',
      confirmLabel: AppStrings.cancelTicket,
      isDestructive: true,
    );
    if (!confirmed) return;
    final result = await cubit.cancel(ticket.id);
    if (context.mounted) {
      showMessage(context, result.isSuccess ? AppStrings.ticketCancelled : result.failure!.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ParticipantsCubit>();
    final state = context.watch<ParticipantsCubit>().state;
    final departure = state.departure;
    final isReady = state.status == LoadStatus.ready;
    final isOpen = departure.status == DepartureStatus.scheduled;
    final canAct = isReady && !state.isBusy && isOpen;
    final guide = state.guide;
    final canEditGuide = isReady && !state.isBusy && departure.isEditable;

    return AlertDialog(
      title: Text(
        '${AppStrings.participantsTitle} · ${Formatters.dateTime(departure.departureAt)}',
      ),
      content: SizedBox(
        width: AppSizes.wideDialogWidth,
        height: AppSizes.wideDialogHeight,
        child: switch (state.status) {
          LoadStatus.initial || LoadStatus.loading => const StatusView.loading(),
          LoadStatus.failure => StatusView.message(
            message: state.loadFailure!.message,
            onAction: cubit.load,
          ),
          LoadStatus.ready => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.badge_outlined, size: AppSizes.iconMd),
                  const SizedBox(width: AppSpacing.sm),
                  const Text(
                    '${AppStrings.departureGuideLabel}: ',
                    style: PanelTextStyles.bodyStrong,
                  ),
                  Expanded(
                    child: Text(
                      guide?.optionLabel ?? AppStrings.noGuide,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: canEditGuide ? () => _changeGuide(context) : null,
                    child: const Text(AppStrings.changeGuide),
                  ),
                  TextButton.icon(
                    onPressed: canEditGuide ? () => _addGuide(context) : null,
                    icon: const Icon(Icons.person_add_alt_outlined),
                    label: const Text(AppStrings.newGuideButton),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${AppStrings.soldSeatsLabel}: ${state.soldSeats} / ${departure.capacity}',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showDepartureChatDialog(context, departure: departure),
                    icon: const Icon(Icons.forum_outlined),
                    label: const Text(AppStrings.chatButton),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Tooltip(
                    message: isOpen ? AppStrings.issueTicketHint : AppStrings.issueTicketClosed,
                    child: OutlinedButton.icon(
                      onPressed: canAct ? () => _issue(context) : null,
                      icon: const Icon(Icons.confirmation_number_outlined),
                      label: const Text(AppStrings.issueTicket),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Tooltip(
                    message: isOpen
                        ? AppStrings.addOutsideCustomerHint
                        : AppStrings.issueTicketClosed,
                    child: FilledButton.icon(
                      onPressed: canAct ? () => _addOutsideCustomer(context) : null,
                      icon: const Icon(Icons.person_add_alt_1_outlined),
                      label: const Text(AppStrings.addOutsideCustomer),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: state.tickets.isEmpty
                    ? const StatusView.message(message: AppStrings.participantsEmpty)
                    : ParticipantsTable(
                        tickets: state.sortedTickets,
                        canCancel: !state.isBusy && departure.isEditable,
                        onCancel: (ticket) => _cancel(context, ticket),
                      ),
              ),
            ],
          ),
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(
            context,
            ParticipantsDialogResult(
              departure: departure,
              soldSeats: isReady ? state.soldSeats : null,
            ),
          ),
          child: const Text(AppStrings.close),
        ),
      ],
    );
  }
}
