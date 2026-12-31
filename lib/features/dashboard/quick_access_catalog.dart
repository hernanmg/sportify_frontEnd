import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sportify_amateur/core/common/active_workspace_provider.dart';
import 'package:sportify_amateur/core/common/themes.dart';
import 'package:sportify_amateur/core/services/team_service.dart';
import 'package:sportify_amateur/core/utils/user_capabilities.dart';
import 'package:sportify_amateur/features/audit/audit_log_screen.dart';
import 'package:sportify_amateur/features/dashboard/quick_access_config.dart';
import 'package:sportify_amateur/features/onboarding/team_onboarding_screen.dart';
import 'package:sportify_amateur/features/reports/reports_hub_screen.dart';
import 'package:sportify_amateur/features/shell/app_shell_scope.dart';
import 'package:sportify_amateur/features/sponsors/sponsors_screen.dart';
import 'package:sportify_amateur/features/sports/sports_management_args.dart';
import 'package:sportify_amateur/models/my_team_option.dart';

enum QuickAccessTone { green, blue, warm, neutral }

extension QuickAccessToneColor on QuickAccessTone {
  /// Tonos con contraste suficiente en tema claro y oscuro.
  Color resolve(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    switch (this) {
      case QuickAccessTone.green:
        return isDark
            ? KeepSyncColors.financePositiveDark
            : KeepSyncColors.financePositiveLight;
      case QuickAccessTone.blue:
        return isDark ? KeepSyncColors.codeKeyword : KeepSyncColors.pitchBlue;
      case QuickAccessTone.warm:
        return isDark
            ? KeepSyncColors.codeString
            : Color.lerp(KeepSyncColors.codeString, KeepSyncColors.ink, 0.5)!;
      case QuickAccessTone.neutral:
        return isDark ? KeepSyncColors.mutedDark : KeepSyncColors.mutedLight;
    }
  }
}

class QuickAccessInfo {
  const QuickAccessInfo(this.icon, this.title, this.subtitle, this.tone);

  final IconData icon;
  final String title;
  final String subtitle;
  final QuickAccessTone tone;
}

extension QuickAccessPresentation on QuickAccess {
  QuickAccessInfo info(String? role) {
    switch (this) {
      case QuickAccess.sports:
        return QuickAccessInfo(
          Icons.sports_soccer,
          'Gestión deportiva',
          UserCapabilities.canManageRoster(role)
              ? 'Plantel, eventos, convocatorias'
              : UserCapabilities.isPlayer(role)
                  ? 'Tu ficha, dorsal y plantel'
                  : 'Plantel del equipo',
          QuickAccessTone.green,
        );
      case QuickAccess.finance:
        return QuickAccessInfo(
          Icons.payments_outlined,
          'Finanzas',
          UserCapabilities.canManageTeamFinance(role)
              ? 'Caja, movimientos y cuotas'
              : 'Tu cuenta y tus cuotas',
          QuickAccessTone.green,
        );
      case QuickAccess.myEvents:
        return const QuickAccessInfo(
          Icons.event_available,
          'Mis eventos',
          'Sociales y confirmaciones',
          QuickAccessTone.blue,
        );
      case QuickAccess.calendar:
        return const QuickAccessInfo(
          Icons.calendar_month_outlined,
          'Calendario del equipo',
          'Eventos y cumpleaños del plantel',
          QuickAccessTone.blue,
        );
      case QuickAccess.myMatches:
        return const QuickAccessInfo(
          Icons.how_to_vote_outlined,
          'Mis partidos',
          'Tus convocatorias y partidos',
          QuickAccessTone.green,
        );
      case QuickAccess.convocations:
        return const QuickAccessInfo(
          Icons.campaign_outlined,
          'Convocatorias',
          'Armá y seguí las convocatorias',
          QuickAccessTone.green,
        );
      case QuickAccess.playerStatus:
        return const QuickAccessInfo(
          Icons.health_and_safety_outlined,
          'Estado de jugadores',
          'Lesiones, aptos y cuotas',
          QuickAccessTone.warm,
        );
      case QuickAccess.attendance:
        return const QuickAccessInfo(
          Icons.fact_check_outlined,
          'Asistencias',
          'Presentismo del plantel',
          QuickAccessTone.green,
        );
      case QuickAccess.teamPanel:
        return const QuickAccessInfo(
          Icons.dashboard_customize_outlined,
          'Panel del equipo',
          'Cuotas pendientes, caja del mes, asistencias',
          QuickAccessTone.blue,
        );
      case QuickAccess.quotas:
        return const QuickAccessInfo(
          Icons.groups_outlined,
          'Cuotas del plantel',
          'Quién pagó y quién debe',
          QuickAccessTone.green,
        );
      case QuickAccess.reports:
        return const QuickAccessInfo(
          Icons.assessment_outlined,
          'Informes',
          'Reportes del equipo',
          QuickAccessTone.blue,
        );
      case QuickAccess.sponsors:
        return const QuickAccessInfo(
          Icons.business_outlined,
          'Patrocinadores',
          'Sponsors del equipo',
          QuickAccessTone.warm,
        );
      case QuickAccess.invite:
        return const QuickAccessInfo(
          Icons.person_add_alt_1_outlined,
          'Alta en buena fe',
          'Invitá jugadores al equipo',
          QuickAccessTone.green,
        );
      case QuickAccess.audit:
        return const QuickAccessInfo(
          Icons.history,
          'Auditoría',
          'Historial de cambios del equipo',
          QuickAccessTone.neutral,
        );
      case QuickAccess.teams:
        return const QuickAccessInfo(
          Icons.groups_3_outlined,
          'Gestión de equipos',
          'Clubes, deportes, categorías, duplicados',
          QuickAccessTone.blue,
        );
      case QuickAccess.adminConfig:
        return const QuickAccessInfo(
          Icons.admin_panel_settings_outlined,
          'Configuración general',
          'Usuarios, roles y permisos',
          QuickAccessTone.warm,
        );
      case QuickAccess.joinTeam:
        return const QuickAccessInfo(
          Icons.vpn_key_outlined,
          'Unirme con código',
          'Sumate a un equipo con una invitación',
          QuickAccessTone.warm,
        );
      case QuickAccess.notifications:
        return const QuickAccessInfo(
          Icons.notifications_outlined,
          'Notificaciones',
          'Avisos y novedades',
          QuickAccessTone.warm,
        );
      case QuickAccess.profile:
        return const QuickAccessInfo(
          Icons.account_circle_outlined,
          'Perfil',
          'Tus datos y configuración',
          QuickAccessTone.neutral,
        );
      case QuickAccess.help:
        return const QuickAccessInfo(
          Icons.help_outline,
          'Centro de ayuda',
          'Guías paso a paso',
          QuickAccessTone.warm,
        );
    }
  }

  Future<void> open(BuildContext context) async {
    final nav = Navigator.of(context);
    Future<void> push(String route, [Object? args]) =>
        nav.pushNamed<void>(route, arguments: args);
    Future<void> pushScreen(Widget screen) =>
        nav.push<void>(MaterialPageRoute<void>(builder: (_) => screen));
    Future<void> tab(int index, String fallback) async {
      final shell = AppShellScope.maybeOf(context);
      if (shell != null) {
        shell.selectTab(index);
      } else {
        await push(fallback);
      }
    }

    Future<void> withTeam(String route) async {
      final teamId = await _resolveTeamId(context);
      if (teamId != null && nav.mounted) {
        await push(route, {'teamId': teamId});
      }
    }

    switch (this) {
      case QuickAccess.sports:
        await tab(0, '/sports/roster');
      case QuickAccess.finance:
        await tab(1, '/finances');
      case QuickAccess.myEvents:
        await tab(3, '/my-events');
      case QuickAccess.calendar:
        await push('/sports/calendar');
      case QuickAccess.myMatches:
        await push('/sports/my-matches');
      case QuickAccess.convocations:
        await push(
          '/sports/roster',
          const SportsManagementArgs(initialTabIndex: 2),
        );
      case QuickAccess.playerStatus:
        await push('/sports/roster', SportsManagementArgs.playerStatus());
      case QuickAccess.attendance:
        await withTeam('/sports/attendance');
      case QuickAccess.teamPanel:
        await push('/sports/admin-panel');
      case QuickAccess.quotas:
        await withTeam('/finances/quota-overview');
      case QuickAccess.reports:
        await pushScreen(const ReportsHubScreen());
      case QuickAccess.sponsors:
        await pushScreen(const SponsorsScreen());
      case QuickAccess.invite:
        await pushScreen(const TeamOnboardingScreen());
      case QuickAccess.audit:
        await pushScreen(const AuditLogScreen());
      case QuickAccess.teams:
        await push('/teams');
      case QuickAccess.adminConfig:
        await push('/profile/admin');
      case QuickAccess.joinTeam:
        await push('/join-team');
      case QuickAccess.notifications:
        await push('/notifications');
      case QuickAccess.profile:
        await push('/profile');
      case QuickAccess.help:
        await push('/help');
    }
  }
}

Future<int?> _resolveTeamId(BuildContext context) async {
  final workspace = context.read<ActiveWorkspaceProvider>();
  final active = workspace.teamId;
  if (active != null) return active;

  final messenger = ScaffoldMessenger.of(context);
  try {
    var teams = workspace.teamOptions;
    if (teams.isEmpty) {
      teams = MyTeamOption.dedupeByTeamId(await TeamService().getMyTeams());
    }
    if (!context.mounted) return null;
    if (teams.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No tenés equipos asignados')),
      );
      return null;
    }
    if (teams.length == 1) return teams.first.teamId;
    final picked = await showModalBottomSheet<MyTeamOption>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final t in teams)
              ListTile(
                title: Text(t.listLabel(teams)),
                onTap: () => Navigator.pop(ctx, t),
              ),
          ],
        ),
      ),
    );
    return picked?.teamId;
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('No pudimos cargar tus equipos')),
    );
    return null;
  }
}
