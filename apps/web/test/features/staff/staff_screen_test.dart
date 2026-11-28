import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:turla_core/turla_core.dart';
import 'package:turla_web/core/constants/strings.dart';
import 'package:turla_web/core/di/injection.dart';
import 'package:turla_web/features/staff/domain/entities/staff_member.dart';
import 'package:turla_web/features/staff/domain/repositories/account_repository.dart';
import 'package:turla_web/features/staff/presentation/cubit/staff_cubit.dart';
import 'package:turla_web/features/staff/presentation/screens/staff_screen.dart';

class _MockAccounts extends Mock implements AccountRepository {}

const _guide = StaffMember(
  id: 'g1',
  fullName: 'Demo Rehber',
  role: UserRole.guide,
  isActive: true,
  loginId: 'REH-1702',
);

void main() {
  late _MockAccounts accounts;

  setUp(() {
    accounts = _MockAccounts();
    when(
      () => accounts.listMembers('c1', roles: StaffCubit.managedRoles),
    ).thenAnswer((_) async => [_guide]);
    getIt.registerFactoryParam<StaffCubit, String, void>(
      (companyId, _) => StaffCubit(companyId: companyId, accountRepository: accounts),
    );
  });

  tearDown(() => getIt.reset());

  testWidgets(
    'personel sayfası: sadece liste ve şifre sıfırlama; hesap tarih penceresinden açılır',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.panel,
          home: const Scaffold(body: StaffScreen(companyId: 'c1')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Demo Rehber'), findsOneWidget);
      expect(find.text(AppStrings.resetPassword), findsOneWidget);
      expect(find.text(AppStrings.newGuide), findsNothing);
      expect(find.text(AppStrings.newCustomer), findsNothing);
      expect(find.text(AppStrings.makePassive), findsNothing);
      expect(find.text(AppStrings.guidesTourHint), findsOneWidget);
    },
  );
}
