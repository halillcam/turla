import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:turla_core/turla_core.dart';

import '../../../../app/router/app_routes.dart';
import '../cubit/my_tickets_cubit.dart';

/// Dış müşteri (MUS-) Turum sekmesine gelince biletini doğrudan açar: QR okutulmadıysa
/// bilet detayı (QR), okutulduysa aktif tur ekranı. Ekran başına bir kez; geri dönünce
/// liste görünür.
class OutsideCustomerAutoOpen extends StatefulWidget {
  const OutsideCustomerAutoOpen({required this.enabled, required this.child, super.key});

  final bool enabled;
  final Widget child;

  @override
  State<OutsideCustomerAutoOpen> createState() => _OutsideCustomerAutoOpenState();
}

class _OutsideCustomerAutoOpenState extends State<OutsideCustomerAutoOpen> {
  bool _opened = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return BlocListener<MyTicketsCubit, MyTicketsState>(
      listenWhen: (_, current) => !_opened && current.ticketToOpen != null,
      listener: (context, state) {
        final ticket = state.ticketToOpen!;
        _opened = true;
        context.push(
          ticket.status == TicketStatus.checkedIn
              ? AppRoutes.customerActiveTourOf(ticket.departureId)
              : AppRoutes.ticketDetailOf(ticket.id),
        );
      },
      child: widget.child,
    );
  }
}
