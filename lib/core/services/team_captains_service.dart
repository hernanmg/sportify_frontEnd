import 'package:sportify_amateur/core/common/dio_client.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';

class TeamCaptain {
  final int playerId;
  final int? userId;
  final String name;

  /// 1 = capitán, 2 = segundo capitán, 3 = tercer capitán.
  final int rank;
  final bool acting;
  final DateTime? actingUntil;

  const TeamCaptain({
    required this.playerId,
    required this.userId,
    required this.name,
    required this.rank,
    required this.acting,
    required this.actingUntil,
  });

  factory TeamCaptain.fromJson(Map<String, dynamic> json) => TeamCaptain(
        playerId: (json['playerId'] as num).toInt(),
        userId: (json['userId'] as num?)?.toInt(),
        name: json['name']?.toString() ?? 'Jugador',
        rank: (json['rank'] as num).toInt(),
        acting: json['acting'] == true,
        actingUntil:
            DateTime.tryParse(json['actingUntil']?.toString() ?? '')?.toLocal(),
      );

  static String rankLabel(int rank) => switch (rank) {
        1 => 'Capitán',
        2 => 'Segundo capitán',
        _ => 'Tercer capitán',
      };

  String get actingLabel {
    final until = actingUntil;
    if (until == null) return 'Con permisos de capitán por tiempo indefinido';
    return 'Con permisos de capitán hasta el ${formatDate(until)}';
  }

  static String formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

class TeamCaptaincy {
  final bool canManage;
  final List<TeamCaptain> captains;

  const TeamCaptaincy({this.canManage = false, this.captains = const []});

  factory TeamCaptaincy.fromJson(Map<String, dynamic> json) => TeamCaptaincy(
        canManage: json['canManage'] == true,
        captains: (json['captains'] as List? ?? [])
            .map((c) => TeamCaptain.fromJson(Map<String, dynamic>.from(c)))
            .toList()
          ..sort((a, b) => a.rank.compareTo(b.rank)),
      );

  TeamCaptain? forPlayer(int playerId, {int? userId}) {
    for (final c in captains) {
      if (c.playerId == playerId) return c;
      if (userId != null && c.userId == userId) return c;
    }
    return null;
  }

  TeamCaptain? forRank(int rank) {
    for (final c in captains) {
      if (c.rank == rank) return c;
    }
    return null;
  }
}

class TeamCaptainsService {
  final _dio = DioClient.instance;

  Future<TeamCaptaincy> get(int teamId) =>
      _call(() async => (await _dio.get('/team-captains/$teamId')).data);

  Future<TeamCaptaincy> setRank(int teamId, int playerId, int? rank) =>
      _call(() async => (await _dio.put(
            '/team-captains/$teamId/$playerId',
            data: {'rank': rank},
          ))
              .data);

  Future<TeamCaptaincy> setActing(
    int teamId,
    int playerId, {
    required bool acting,
    DateTime? until,
  }) =>
      _call(() async => (await _dio.put(
            '/team-captains/$teamId/$playerId/acting',
            data: {
              'acting': acting,
              'until': until?.toUtc().toIso8601String(),
            },
          ))
              .data);

  Future<TeamCaptaincy> _call(Future<dynamic> Function() request) async {
    try {
      final data = await request();
      return TeamCaptaincy.fromJson(Map<String, dynamic>.from(data as Map));
    } catch (e) {
      throw AppException.from(e);
    }
  }
}
