import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:turla_core/turla_core.dart';

import '../../core/constants/strings.dart';
import '../../features/auth/presentation/bloc/session_bloc.dart';

/// Müşteri ve misafir için alt menülü ana iskelet.
///
/// Dış müşteri (MUS-) sadece "Turum" ve "Profil" sekmelerini görür; tur listesi dalı
/// gizlenir (yönlendirme kuralı da o dala gitmeye izin vermez).
class MainShell extends StatelessWidget {
  const MainShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  /// Dal sırası (app_router): 0 Turlar, 1 Turlarım, 2 Profil.
  static const List<int> _outsideCustomerBranches = [1, 2];

  @override
  Widget build(BuildContext context) {
    final isOutside = context.select((SessionBloc bloc) => bloc.state.isOutsideCustomer);
    final branches = isOutside ? _outsideCustomerBranches : null;
    final current = navigationShell.currentIndex;
    final selected = branches == null
        ? current
        : (branches.contains(current) ? branches.indexOf(current) : 0);

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: AppColors.border, width: AppSizes.borderWidth),
          ),
        ),
        child: NavigationBar(
          selectedIndex: selected,
          onDestinationSelected: (index) {
            final branch = branches == null ? index : branches[index];
            navigationShell.goBranch(branch, initialLocation: branch == current);
          },
          destinations: [
            if (!isOutside)
              const NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                selectedIcon: Icon(Icons.explore),
                label: AppStrings.navTours,
              ),
            NavigationDestination(
              icon: const Icon(Icons.confirmation_number_outlined),
              selectedIcon: const Icon(Icons.confirmation_number),
              label: isOutside ? AppStrings.navMyTour : AppStrings.navMyTickets,
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: AppStrings.navProfile,
            ),
          ],
        ),
      ),
    );
  }
}
