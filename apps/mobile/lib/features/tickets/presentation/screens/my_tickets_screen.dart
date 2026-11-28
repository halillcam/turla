import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/presentation/utils/auth_navigation.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/strings.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/widgets/page_header.dart';
import '../../../notifications/presentation/widgets/notification_bell.dart';
import '../../../auth/presentation/bloc/session_bloc.dart';
import '../cubit/my_tickets_cubit.dart';
import '../widgets/guest_tickets_view.dart';
import '../widgets/my_tickets_list.dart';
import '../widgets/outside_customer_auto_open.dart';

/// Turlarım: yaklaşan ve geçmiş biletler.
class MyTicketsScreen extends StatelessWidget {
  const MyTicketsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = context.select((SessionBloc bloc) => bloc.state.profile?.id);
    final isOutside = context.select((SessionBloc bloc) => bloc.state.isOutsideCustomer);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: isOutside ? AppStrings.myTourTitle : AppStrings.myTicketsTitle,
              trailing: const NotificationBell(),
            ),
            Expanded(child: _body(context, userId, isOutside: isOutside)),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, String? userId, {required bool isOutside}) {
    return userId == null
        ? GuestTicketsView(onLogin: () => AuthNavigation.openLogin(context))
        // Hesap değişirse liste baştan yüklenir.
        : BlocProvider(
            key: ValueKey(userId),
            create: (_) => getIt<MyTicketsCubit>()..load(),
            child: OutsideCustomerAutoOpen(
              enabled: isOutside,
              child: BlocBuilder<MyTicketsCubit, MyTicketsState>(
                builder: (context, state) => MyTicketsList(
                  state: state,
                  onRefresh: context.read<MyTicketsCubit>().refresh,
                  onTicketTap: (ticket) => context.push(AppRoutes.ticketDetailOf(ticket.id)),
                  onBrowseTours: isOutside ? null : () => context.go(AppRoutes.tours),
                  emptyMessage: isOutside ? AppStrings.noAssignedTour : AppStrings.noTickets,
                ),
              ),
            ),
          );
  }
}
