import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:turla_core/turla_core.dart';
import 'package:turla_mobile/app/shell/main_shell.dart';
import 'package:turla_mobile/core/constants/strings.dart';
import 'package:turla_mobile/features/auth/presentation/bloc/session_bloc.dart';
import 'package:turla_mobile/features/tickets/domain/entities/ticket.dart';
import 'package:turla_mobile/features/tickets/domain/repositories/ticket_repository.dart';
import 'package:turla_mobile/features/tickets/presentation/cubit/my_tickets_cubit.dart';
import 'package:turla_mobile/features/tickets/presentation/widgets/outside_customer_auto_open.dart';

import '../../helpers/fixtures.dart';

class _MockSessionBloc extends MockBloc<SessionEvent, SessionState> implements SessionBloc {}

class _MockTicketRepository extends Mock implements TicketRepository {}

const _outsideProfile = UserProfile(
  id: 'mus-1',
  email: 'mus-1234@staff.turla.app',
  fullName: 'Dış Müşteri',
  role: UserRole.customer,
  isActive: true,
  companyId: 'company-1',
);

void main() {
  group('Turum: doğrudan açılacak bilet', () {
    test('en yakın geçerli bilet seçilir; iptal ve geçmiş seçilmez', () {
      final state = MyTicketsState(
        status: MyTicketsStatus.ready,
        tickets: [
          ticketWith(id: 'late', departureAt: DateTime.utc(2026, 12, 12)),
          ticketWith(id: 'cancelled', status: TicketStatus.cancelled),
          ticketWith(id: 'soon', departureAt: DateTime.utc(2026, 12, 4)),
        ],
      );
      expect(state.ticketToOpen?.id, 'soon');
      expect(const MyTicketsState(status: MyTicketsStatus.ready).ticketToOpen, isNull);
    });
  });

  group('Alt menü', () {
    late _MockSessionBloc session;

    Future<void> pumpShell(WidgetTester tester, SessionState state) async {
      session = _MockSessionBloc();
      when(() => session.state).thenReturn(state);
      final router = GoRouter(
        initialLocation: '/my-tickets',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => MainShell(navigationShell: shell),
            branches: [
              StatefulShellBranch(
                routes: [GoRoute(path: '/tours', builder: (_, _) => const Text('Turlar'))],
              ),
              StatefulShellBranch(
                routes: [GoRoute(path: '/my-tickets', builder: (_, _) => const Text('Bilet'))],
              ),
              StatefulShellBranch(
                routes: [GoRoute(path: '/profile', builder: (_, _) => const Text('Profil ekranı'))],
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        BlocProvider<SessionBloc>.value(
          value: session,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('dış müşteri sadece Turum ve Profil sekmelerini görür', (tester) async {
      await pumpShell(tester, const SessionState.signedIn(_outsideProfile));

      expect(find.text(AppStrings.navTours), findsNothing);
      expect(find.text(AppStrings.navMyTour), findsOneWidget);
      expect(find.text(AppStrings.navProfile), findsOneWidget);

      await tester.tap(find.text(AppStrings.navProfile));
      await tester.pumpAndSettle();
      expect(find.text('Profil ekranı'), findsOneWidget);
    });

    testWidgets('uygulama müşterisi üç sekmeyi görür', (tester) async {
      await pumpShell(tester, SessionState.signedIn(profileWith(UserRole.customer)));

      expect(find.text(AppStrings.navTours), findsOneWidget);
      expect(find.text(AppStrings.navMyTickets), findsOneWidget);
      expect(find.text(AppStrings.navProfile), findsOneWidget);
    });
  });

  group('Turum otomatik açılış', () {
    late _MockTicketRepository repository;
    late StreamController<List<Ticket>> changes;

    setUp(() {
      repository = _MockTicketRepository();
      changes = StreamController<List<Ticket>>.broadcast();
      when(() => repository.changes).thenAnswer((_) => changes.stream);
      when(() => repository.getCachedTickets()).thenAnswer((_) async => const []);
    });

    tearDown(() => changes.close());

    Future<void> pumpList(WidgetTester tester, {required bool enabled}) async {
      final router = GoRouter(
        initialLocation: '/my-tickets',
        routes: [
          GoRoute(
            path: '/my-tickets',
            builder: (_, _) => BlocProvider(
              create: (_) => MyTicketsCubit(repository)..load(),
              child: OutsideCustomerAutoOpen(enabled: enabled, child: const Text('Liste')),
            ),
            routes: [
              GoRoute(path: 'live/:id', builder: (_, s) => Text('Aktif ${s.pathParameters['id']}')),
              GoRoute(path: ':id', builder: (_, s) => Text('Detay ${s.pathParameters['id']}')),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
    }

    testWidgets('QR okutulmadıysa bilet detayı (QR) açılır', (tester) async {
      when(() => repository.refreshTickets()).thenAnswer((_) async => [ticketWith(id: 'k1')]);
      await pumpList(tester, enabled: true);
      expect(find.text('Detay k1'), findsOneWidget);
    });

    testWidgets('QR okutulduysa aktif tur açılır', (tester) async {
      when(
        () => repository.refreshTickets(),
      ).thenAnswer((_) async => [ticketWith(id: 'k1', status: TicketStatus.checkedIn)]);
      await pumpList(tester, enabled: true);
      expect(find.text('Aktif dep-k1'), findsOneWidget);
    });

    testWidgets('uygulama müşterisinde liste açık kalır', (tester) async {
      when(() => repository.refreshTickets()).thenAnswer((_) async => [ticketWith(id: 'k1')]);
      await pumpList(tester, enabled: false);
      expect(find.text('Liste'), findsOneWidget);
    });
  });
}
