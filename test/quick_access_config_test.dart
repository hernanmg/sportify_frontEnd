import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportify_amateur/core/common/themes.dart';
import 'package:sportify_amateur/features/dashboard/quick_access_config.dart';
import 'package:sportify_amateur/features/dashboard/quick_access_section.dart';

const _roles = [
  'player',
  'guest',
  'team_captain',
  'dt',
  'super_admin',
  'manager',
  'admin',
  'tesorero',
  'delegado',
  'custom',
  null,
];

void main() {
  group('valores por defecto', () {
    test('jugador solo ve Gestión deportiva', () {
      expect(QuickAccessConfig.defaults('player'), [QuickAccess.sports]);
    });

    test('staff ve Gestión deportiva y Finanzas', () {
      for (final role in [
        'team_captain',
        'dt',
        'super_admin',
        'manager',
        'admin'
      ]) {
        expect(
          QuickAccessConfig.defaults(role),
          [QuickAccess.sports, QuickAccess.finance],
          reason: role,
        );
      }
    });

    test('tesorería e invitados tienen un único acceso', () {
      expect(QuickAccessConfig.defaults('tesorero'), [QuickAccess.finance]);
      expect(QuickAccessConfig.defaults('delegado'), [QuickAccess.finance]);
      expect(QuickAccessConfig.defaults('guest'), [QuickAccess.myEvents]);
    });

    test('todos los roles pueden agregar más accesos', () {
      for (final role in _roles) {
        expect(
          QuickAccessConfig.available(role).length,
          greaterThan(QuickAccessConfig.defaults(role).length),
          reason: '$role',
        );
      }
    });
  });

  group('permisos y filtrado', () {
    test('respeta los permisos de cada rol', () {
      final player = QuickAccessConfig.available('player');
      expect(player, contains(QuickAccess.finance));
      expect(player, isNot(contains(QuickAccess.teamPanel)));
      expect(player, isNot(contains(QuickAccess.teams)));

      final captain = QuickAccessConfig.available('team_captain');
      expect(captain, contains(QuickAccess.convocations));
      expect(captain, isNot(contains(QuickAccess.quotas)));

      final treasurer = QuickAccessConfig.available('tesorero');
      expect(
          treasurer, containsAll([QuickAccess.quotas, QuickAccess.teamPanel]));
      expect(treasurer, isNot(contains(QuickAccess.convocations)));

      expect(QuickAccessConfig.available('dt'),
          isNot(contains(QuickAccess.teams)));
      expect(QuickAccessConfig.available('super_admin'),
          contains(QuickAccess.teams));
    });

    test('filtra ids guardados sin permiso, desconocidos o duplicados', () {
      expect(
        QuickAccessConfig.resolve(
          ['teams', 'finance', 'no_existe', 'finance', 'sports'],
          'player',
        ),
        [QuickAccess.finance, QuickAccess.sports],
      );
    });

    test('vuelve a los valores por defecto si nada guardado es válido', () {
      expect(QuickAccessConfig.resolve(null, 'dt'),
          QuickAccessConfig.defaults('dt'));
      expect(
          QuickAccessConfig.resolve(['teams'], 'player'), [QuickAccess.sports]);
      expect(QuickAccessConfig.resolve([], 'player'), isEmpty);
    });
  });

  group('persistencia', () {
    const store = QuickAccessStore();
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('guarda por usuario y por rol, y permite restablecer', () async {
      await store.save('1', 'player', [QuickAccess.sports, QuickAccess.help]);
      expect(await store.load('1', 'player'),
          [QuickAccess.sports, QuickAccess.help]);
      expect(await store.load('2', 'player'), [QuickAccess.sports]);
      expect(await store.load('1', 'guest'), [QuickAccess.myEvents]);

      await store.reset('1', 'player');
      expect(await store.load('1', 'player'), [QuickAccess.sports]);
    });

    test('filtra al leer lo guardado', () async {
      SharedPreferences.setMockInitialValues({
        QuickAccessStore.keyFor('1', 'player'): ['audit', 'calendar'],
      });
      expect(await store.load('1', 'player'), [QuickAccess.calendar]);
    });
  });

  for (final entry in {'claro': lightTheme, 'oscuro': darkTheme}.entries) {
    testWidgets('agrega, quita y restablece en tema ${entry.key}',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: entry.value,
        home: Scaffold(
          body: SingleChildScrollView(
            child:
                QuickAccessSection(role: 'player', loadUserId: () async => '1'),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Gestión deportiva'), findsOneWidget);
      expect(find.text('Finanzas'), findsNothing);

      final financeToggle = find.byKey(const ValueKey('toggle_finance'));
      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();
      await tester.tap(financeToggle);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Listo'));
      await tester.pumpAndSettle();
      expect(find.text('Finanzas'), findsOneWidget);
      expect(
        await const QuickAccessStore().load('1', 'player'),
        [QuickAccess.sports, QuickAccess.finance],
      );

      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      await tester.tap(financeToggle);
      await tester.pumpAndSettle();
      expect(await const QuickAccessStore().load('1', 'player'),
          [QuickAccess.sports]);

      await tester.tap(find.byKey(const ValueKey('toggle_sports')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restablecer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Listo'));
      await tester.pumpAndSettle();
      expect(find.text('Gestión deportiva'), findsOneWidget);
      expect(find.text('Finanzas'), findsNothing);
    });
  }
}
