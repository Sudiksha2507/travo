import 'package:material_ui/material_ui.dart';

import '../models/ride_models.dart';
import '../state/travo_controller.dart';
import '../theme/travo_theme.dart';
import '../widgets/demo_controls_sheet.dart';
import 'pages/create_pool_page.dart';
import 'pages/find_rides_page.dart';
import 'pages/home_page.dart';
import 'pages/live_map_page.dart';
import 'pages/my_trips_page.dart';
import 'pages/profile_page.dart';
import 'trip_share_screen.dart';

class AppShell extends StatelessWidget {
  final TravoController controller;

  const AppShell({super.key, required this.controller});

  static const List<
      ({AppTab tab, String label, IconData icon, IconData selectedIcon})>
      _navItems = [
    (
      tab: AppTab.home,
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    (
      tab: AppTab.rides,
      label: 'Rides',
      icon: Icons.directions_car_outlined,
      selectedIcon: Icons.directions_car_rounded,
    ),
    (
      tab: AppTab.trips,
      label: 'Trips',
      icon: Icons.luggage_outlined,
      selectedIcon: Icons.luggage_rounded,
    ),
    (
      tab: AppTab.profile,
      label: 'Profile',
      icon: Icons.person_outline,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  void _triggerSos(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.shield_rounded,
          color: TravoColors.accentCoral,
          size: 36,
        ),
        title: const Text('Send SOS alert?'),
        content: Text(
          'This will share your live location and route details with 2 saved contacts (${controller.emergencyContacts}).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              messenger.showSnackBar(
                const SnackBar(
                  content: Text('Location sent to 2 saved contacts'),
                ),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: TravoColors.accentCoral,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.shield_rounded, size: 18),
            label: const Text('Send SOS'),
          ),
        ],
      ),
    );
  }

  Widget _buildSosFab(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 48,
      child: FloatingActionButton.small(
        heroTag: 'travo_sos_fab',
        tooltip: 'SOS safety alert',
        backgroundColor: TravoColors.accentCoral,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: () => _triggerSos(context),
        child: const Icon(Icons.shield_rounded, size: 22),
      ),
    );
  }

  Widget _buildFloatingActions(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton.extended(
          heroTag: 'travo_demo_controls_fab',
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onPressed: () => showDemoControlsSheet(context, controller),
          icon: const Icon(Icons.bolt_rounded, size: 20),
          label: const Text('Demo controls'),
        ),
        const SizedBox(width: 10),
        _buildSosFab(context),
      ],
    );
  }

  void _openCreatePool(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeCtx) => ListenableBuilder(
          listenable: controller,
          builder: (ctx, _) => Scaffold(
            appBar: AppBar(title: const Text('Travo — Travel Together')),
            body: CreatePoolPage(controller: controller),
            floatingActionButton: _buildSosFab(routeCtx),
          ),
        ),
      ),
    );
  }

  void _openLiveMap(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeCtx) => ListenableBuilder(
          listenable: controller,
          builder: (ctx, _) => Scaffold(
            appBar: AppBar(title: const Text('Travo — Live Route Map')),
            body: LiveMapPage(controller: controller),
            floatingActionButton: _buildSosFab(routeCtx),
          ),
        ),
      ),
    );
  }

  void _openTripShare(
    BuildContext context,
    MatchResult match, {
    Place? customPickup,
    Place? customDrop,
  }) {
    final p = customPickup ?? controller.pickup ?? match.driver.route.first;
    final d = customDrop ?? controller.drop ?? match.driver.route.last;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LiveTripShareScreen(
          match: match,
          pickup: p,
          drop: d,
          allDrivers: controller.drivers,
          controller: controller,
          onTriggerSos: () => _triggerSos(context),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final colorScheme = Theme.of(context).colorScheme;
        final selectedIndex = controller.currentTab.index;

        Widget body;
        if (controller.loadingInitial) {
          body = const Center(child: CircularProgressIndicator());
        } else if (controller.loadError != null) {
          body = Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                margin: const EdgeInsets.all(20),
                color: colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        controller.loadError!,
                        style: TextStyle(color: colorScheme.onErrorContainer),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton.icon(
                          onPressed: controller.loadInitialData,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        } else {
          body = switch (controller.currentTab) {
            AppTab.home => HomePage(
                controller: controller,
                onOpenCreatePool: () => _openCreatePool(context),
                onOpenLiveMap: () => _openLiveMap(context),
              ),
            AppTab.rides => FindRidesPage(
                controller: controller,
                onShareTrip: (m) => _openTripShare(context, m),
                onOpenCreatePool: () => _openCreatePool(context),
                onOpenLiveMap: () => _openLiveMap(context),
              ),
            AppTab.trips => MyTripsPage(
                controller: controller,
                onOpenSharedTrip: (trip) => _openTripShare(
                  context,
                  trip.match,
                  customPickup: trip.pickup,
                  customDrop: trip.drop,
                ),
                onOpenLiveMap: () => _openLiveMap(context),
              ),
            AppTab.profile => ProfilePage(controller: controller),
          };
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 720;

            return Scaffold(
              appBar: AppBar(
                title: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: TravoColors.primaryIndigo,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.commute_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text('Travo'),
                  ],
                ),
                actions: [
                  IconButton(
                    tooltip: controller.themeMode == ThemeMode.dark
                        ? 'Switch to light theme'
                        : 'Switch to dark theme',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: Icon(
                      controller.themeMode == ThemeMode.dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                    ),
                    onPressed: controller.toggleTheme,
                  ),
                ],
              ),
              body: isDesktop
                  ? Row(
                      children: [
                        NavigationRail(
                          selectedIndex: selectedIndex,
                          onDestinationSelected: (idx) =>
                              controller.setTab(_navItems[idx].tab),
                          extended: constraints.maxWidth >= 1040,
                          labelType: constraints.maxWidth >= 1040
                              ? NavigationRailLabelType.none
                              : NavigationRailLabelType.all,
                          destinations: [
                            for (final item in _navItems)
                              NavigationRailDestination(
                                icon: Icon(item.icon),
                                selectedIcon: Icon(item.selectedIcon),
                                label: Text(item.label),
                              ),
                          ],
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: body),
                      ],
                    )
                  : body,
              floatingActionButton: _buildFloatingActions(context),
              bottomNavigationBar: isDesktop
                  ? null
                  : NavigationBar(
                      selectedIndex: selectedIndex,
                      labelBehavior:
                          NavigationDestinationLabelBehavior.alwaysShow,
                      onDestinationSelected: (idx) =>
                          controller.setTab(_navItems[idx].tab),
                      destinations: [
                        for (final item in _navItems)
                          NavigationDestination(
                            icon: Icon(item.icon),
                            selectedIcon: Icon(item.selectedIcon),
                            label: item.label,
                          ),
                      ],
                    ),
            );
          },
        );
      },
    );
  }
}
