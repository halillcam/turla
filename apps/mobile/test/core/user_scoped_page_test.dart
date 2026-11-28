import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:turla_core/turla_core.dart';
import 'package:turla_mobile/core/widgets/user_scoped_page.dart';
import 'package:turla_mobile/features/auth/presentation/bloc/session_bloc.dart';

class _MockSessionBloc extends MockBloc<SessionEvent, SessionState> implements SessionBloc {}

UserProfile _profile(String id) =>
    UserProfile(id: id, email: '$id@x.com', fullName: id, role: UserRole.customer, isActive: true);

void main() {
  late _MockSessionBloc session;
  late StreamController<SessionState> states;
  late GoRouter router;
  late StatefulNavigationShell shell;

  setUp(() {
    session = _MockSessionBloc();
    states = StreamController<SessionState>.broadcast();
    final first = SessionState.signedIn(_profile('a'));
    when(() => session.state).thenReturn(first);
    whenListen(session, states.stream, initialState: first);

    router = GoRouter(
      initialLocation: '/tickets',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, navigationShell) {
            shell = navigationShell;
            return Scaffold(body: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/tickets',
                  builder: (_, _) => const Text('Liste'),
                  routes: [
                    GoRoute(
                      path: 'detail',
                      builder: (_, _) => const UserScopedPage(child: Text('A hesabının bileti')),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [GoRoute(path: '/profile', builder: (_, _) => const Text('Profil'))],
            ),
          ],
        ),
      ],
    );
  });

  tearDown(() async {
    await states.close();
    router.dispose();
  });

  Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(
    BlocProvider<SessionBloc>.value(
      value: session,
      child: MaterialApp.router(routerConfig: router),
    ),
  );

  testWidgets('hesap değişince başka sekmede açık kalan bilet detayı kapanır', (tester) async {
    await pumpApp(tester);
    router.go('/tickets/detail');
    await tester.pumpAndSettle();
    expect(find.text('A hesabının bileti'), findsOneWidget);

    // Alt menüden Profil sekmesine geçip çıkış yapar, başka hesapla girer.
    shell.goBranch(1);
    await tester.pumpAndSettle();
    const guest = SessionState.guest();
    when(() => session.state).thenReturn(guest);
    states.add(guest);
    await tester.pumpAndSettle();
    final other = SessionState.signedIn(_profile('b'));
    when(() => session.state).thenReturn(other);
    states.add(other);
    await tester.pumpAndSettle();

    // Alt menüden Turlarım: sekme son açık sayfasına döner (gerçek uygulamadaki gibi).
    shell.goBranch(0);
    await tester.pumpAndSettle();
    expect(find.text('A hesabının bileti'), findsNothing);
    expect(find.text('Liste'), findsOneWidget);
  });

  testWidgets('aynı hesabın profili yenilenince sayfa açık kalır', (tester) async {
    await pumpApp(tester);
    router.go('/tickets/detail');
    await tester.pumpAndSettle();

    final refreshed = SessionState.signedIn(_profile('a').copyWithPhoneForTest());
    when(() => session.state).thenReturn(refreshed);
    states.add(refreshed);
    await tester.pumpAndSettle();

    expect(find.text('A hesabının bileti'), findsOneWidget);
  });
}

extension on UserProfile {
  UserProfile copyWithPhoneForTest() => UserProfile(
    id: id,
    email: email,
    fullName: fullName,
    role: role,
    isActive: isActive,
    phone: '0555',
  );
}
