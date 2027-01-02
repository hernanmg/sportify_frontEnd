import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sportify_amateur/core/common/themes_provider.dart';
import 'package:sportify_amateur/core/common/team_branding_provider.dart';
import 'package:sportify_amateur/core/theme/keepsync_colors.dart';
import 'package:sportify_amateur/core/services/auth_services.dart';
import 'package:sportify_amateur/core/services/auth_storage_services.dart';
import 'package:sportify_amateur/core/services/role_service.dart';
import 'package:sportify_amateur/core/utils/user_capabilities.dart';
import 'package:sportify_amateur/features/dashboard/team_membership_banner.dart';
import 'package:sportify_amateur/features/dashboard/dt_home_dashboard.dart';
import 'package:sportify_amateur/features/dashboard/player_home_dashboard.dart';
import 'package:sportify_amateur/features/onboarding/dt_guided_tour.dart';
import 'package:sportify_amateur/features/help/home_help_search_bar.dart';
import 'package:sportify_amateur/features/dashboard/quick_access_section.dart';
import 'package:sportify_amateur/features/shell/app_shell_scope.dart';
import 'package:sportify_amateur/widgets/keepsync_brand_logo.dart';
import 'package:sportify_amateur/widgets/smooth_header_gradient.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _role;
  bool _roleLoaded = false;
  String? _userName;
  bool _helpSearchOpen = false;
  final _quickAccessKey = GlobalKey<QuickAccessSectionState>();

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TeamBrandingProvider>().load();
      }
    });
  }

  Future<void> _load() async {
    final auth = AuthStorageService();
    final syncedRole = await AuthService().syncStoredRoleFromServer();
    final role = syncedRole ?? await auth.getRole();
    final name = await auth.getUserName();
    if (mounted) {
      setState(() {
        _role = role;
        _roleLoaded = true;
        _userName = name;
      });
      if (role == 'dt') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) DtGuidedTour.maybeShow(context, role: role);
        });
      }
    }
  }

  bool get _isTeamStaff => UserCapabilities.isStaff(_role);

  bool get _isPlayer =>
      _role != null && UserCapabilities.isPlayer(_role) && !_isTeamStaff;

  void _openHelp(String query) {
    Navigator.pushNamed(
      context,
      '/help',
      arguments: {'query': query},
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.themeMode == ThemeMode.dark;

    final canAddQuickAccess =
        _quickAccessKey.currentState?.canAddMore ?? _roleLoaded;

    return Scaffold(
      floatingActionButton: canAddQuickAccess
          ? Padding(
              padding: const EdgeInsets.only(bottom: kAppShellBottomInset),
              child: FloatingActionButton.small(
                tooltip: 'Agregar acceso rápido',
                onPressed: () => _quickAccessKey.currentState?.openEditor(),
                child: const Icon(Icons.add, size: 20),
              ),
            )
          : null,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: _userName != null && _userName!.isNotEmpty ? 148 : 128,
            pinned: true,
            stretch: false,
            elevation: 0,
            scrolledUnderElevation: 0,
            surfaceTintColor: Colors.transparent,
            iconTheme: const IconThemeData(color: Colors.white),
            actionsIconTheme: const IconThemeData(color: Colors.white),
            actions: [
              HomeHelpSearchBar(
                expanded: _helpSearchOpen,
                onExpandedChanged: (v) => setState(() => _helpSearchOpen = v),
                onSearch: _openHelp,
              ),
              IconButton(
                icon: const Icon(Icons.account_circle),
                onPressed: () => Navigator.pushNamed(context, '/profile'),
              ),
              Switch(
                value: isDark,
                onChanged: themeProvider.toggleTheme,
              ),
            ],
            flexibleSpace: Stack(
              fit: StackFit.expand,
              children: [
                SmoothHeaderGradient.ink(),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    height: 80,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.38),
                        ],
                      ),
                    ),
                  ),
                ),
                FlexibleSpaceBar(
                  stretchModes: const [],
                  centerTitle: false,
                  titlePadding: const EdgeInsetsDirectional.only(
                    start: 16,
                    bottom: 14,
                  ),
                  title: _userName != null && _userName!.isNotEmpty
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const KeepSyncBrandLogo.mark(height: 28),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Hola, $_userName',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_role != null && _role!.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: KeepSyncColors.volt,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  RoleService.getRoleDisplayName(_role!),
                                  style: const TextStyle(
                                    color: KeepSyncColors.onVolt,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        )
                      : const Align(
                          alignment: Alignment.centerLeft,
                          child: KeepSyncBrandLogo.wordmarkOnDark(height: 28),
                        ),
                  background: const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const TeamMembershipBanner(),
                  if (_isTeamStaff) ...[
                    const SizedBox(height: 8),
                    const DtHomeDashboard(),
                  ],
                  if (_isPlayer) ...[
                    const SizedBox(height: 8),
                    const PlayerHomeDashboard(),
                  ],
                  const SizedBox(height: 8),
                  if (_roleLoaded)
                    QuickAccessSection(
                      key: _quickAccessKey,
                      role: _role,
                      onRoleChanged: (role) => setState(() => _role = role),
                      onAvailabilityChanged: () {
                        if (mounted) setState(() {});
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
