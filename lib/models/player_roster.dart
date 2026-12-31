import 'package:sportify_amateur/core/utils/category_label.dart';
import 'package:sportify_amateur/models/team.dart';

class PlayerRoster {
  final int id;
  final int playerId;
  final int teamId;
  final int jerseyNumber;
  final DateTime? medicalCertificateDate;
  final DateTime? medicalCertificateExpires;
  final bool isEnabled;
  final String position;
  final String documentNumber;
  final String? emergencyContact;
  final String season;
  final String category;
  final String medicalStatus;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Relaciones
  final Player? player;
  final Team? team;

  PlayerRoster({
    required this.id,
    required this.playerId,
    required this.teamId,
    required this.jerseyNumber,
    this.medicalCertificateDate,
    this.medicalCertificateExpires,
    required this.isEnabled,
    required this.position,
    required this.documentNumber,
    this.emergencyContact,
    required this.season,
    required this.category,
    required this.medicalStatus,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.player,
    this.team,
  });

  factory PlayerRoster.fromJson(Map<String, dynamic> json) {
    return PlayerRoster(
      id: json['id'] ?? 0,
      playerId: json['playerId'] ?? json['player_id'] ?? 0,
      teamId: json['teamId'] ?? json['team_id'] ?? 0,
      jerseyNumber: json['jerseyNumber'] ?? json['jersey_number'] ?? 0,
      medicalCertificateDate: json['medicalCertificateDate'] != null
          ? DateTime.parse(json['medicalCertificateDate'])
          : json['medical_certificate_date'] != null
              ? DateTime.parse(json['medical_certificate_date'])
              : null,
      medicalCertificateExpires: json['medicalCertificateExpires'] != null
          ? DateTime.parse(json['medicalCertificateExpires'])
          : json['medical_certificate_expires'] != null
              ? DateTime.parse(json['medical_certificate_expires'])
              : null,
      isEnabled: json['isEnabled'] ?? json['is_enabled'] ?? true,
      position: json['position'] ?? 'player',
      documentNumber: json['documentNumber'] ?? json['document_number'] ?? '',
      emergencyContact: json['emergencyContact'] ?? json['emergency_contact'],
      season: json['season'] ?? '',
      category: _categoryFromJson(json),
      medicalStatus:
          json['medicalStatus'] ?? json['medical_status'] ?? 'pending',
      notes: json['notes'],
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : json['created_at'] != null
              ? DateTime.parse(json['created_at'])
              : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'])
          : json['updated_at'] != null
              ? DateTime.parse(json['updated_at'])
              : DateTime.now(),
      player: json['player'] != null ? Player.fromJson(json['player']) : null,
      team: json['team'] != null ? Team.fromJson(json['team']) : null,
    );
  }

  static String _categoryFromJson(Map<String, dynamic> json) {
    final ref = json['categoryRef'] ?? json['category_ref'];
    if (ref is Map) {
      final fromRef = CategoryLabels.short(ref['name']?.toString());
      if (fromRef.isNotEmpty) return fromRef;
    }
    return CategoryLabels.short(json['category']?.toString());
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'playerId': playerId,
      'teamId': teamId,
      'jerseyNumber': jerseyNumber,
      'medicalCertificateDate': medicalCertificateDate?.toIso8601String(),
      'medicalCertificateExpires': medicalCertificateExpires?.toIso8601String(),
      'isEnabled': isEnabled,
      'position': position,
      'documentNumber': documentNumber,
      'emergencyContact': emergencyContact,
      'season': season,
      'category': category,
      'medicalStatus': medicalStatus,
      'notes': notes,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'player': player?.toJson(),
      'team': team?.toJson(),
    };
  }

  // Helpers
  bool get isGuestPlayer => player?.userId == null;
  bool get hasAppAccount => !isGuestPlayer;

  String get playerName => player?.name ?? 'Jugador #$playerId';
  String get categoryDisplay => CategoryLabels.short(category);
  String? get avatarUrl => player?.avatarUrl;
  String get teamName => team?.name ?? 'Equipo #$teamId';

  bool get isMedicalCertificateValid {
    if (medicalCertificateExpires == null) return false;
    return medicalCertificateExpires!.isAfter(DateTime.now());
  }

  bool get isPlaceholderDocument =>
      documentNumber.trim().startsWith('USR-');

  String get displayDocument =>
      isPlaceholderDocument ? 'DNI sin cargar' : documentNumber;

  /// Etiqueta única de apto (evita "pendiente" arriba y "válido" abajo).
  String get medicalSummaryLabel {
    if (medicalStatus == 'rejected') return 'Apto rechazado';
    if (medicalCertificateExpires == null) {
      return medicalStatusDisplayName;
    }
    if (!isMedicalCertificateValid) {
      return 'Apto vencido';
    }
    if (medicalStatus != 'approved') {
      return 'Falta aprobación del CT';
    }
    return 'Apto vigente';
  }

  bool get medicalSummaryPositive =>
      medicalStatus == 'approved' && isMedicalCertificateValid;

  bool get canPlay =>
      isEnabled && medicalStatus == 'approved' && isMedicalCertificateValid;

  String get positionDisplayName {
    switch (position) {
      case 'goalkeeper':
        return 'Arquero';
      case 'defender':
        return 'Defensor';
      case 'midfielder':
        return 'Mediocampo';
      case 'forward':
        return 'Delantero';
      default:
        return 'Jugador';
    }
  }

  String get medicalStatusDisplayName {
    switch (medicalStatus) {
      case 'pending':
        return 'Apto pendiente';
      case 'approved':
        return 'Aprobado';
      case 'expired':
        return 'Vencido';
      case 'rejected':
        return 'Rechazado';
      default:
        return 'Desconocido';
    }
  }
}

// Necesitamos importar estos modelos
class Player {
  final int id;
  final int? userId;
  final String name;
  final String? email;
  final String? avatarUrl;
  final String? guestFirstName;
  final String? guestLastName;

  Player({
    required this.id,
    this.userId,
    required this.name,
    this.email,
    this.avatarUrl,
    this.guestFirstName,
    this.guestLastName,
  });

  bool get isGuest => userId == null;

  factory Player.fromJson(Map<String, dynamic> json) {
    final id = json['id'] ?? 0;
    final user = json['user'];
    final guestFirst =
        json['guestFirstName']?.toString() ?? json['guest_first_name']?.toString();
    final guestLast =
        json['guestLastName']?.toString() ?? json['guest_last_name']?.toString();

    String? avatar;
    if (user is Map) {
      final u = user['avatarUrl'] ?? user['avatar_url'];
      final parsed = u?.toString().trim();
      if (parsed != null && parsed.isNotEmpty && parsed != 'null') {
        avatar = parsed;
      }
    }

    String name;
    if (guestFirst != null && guestFirst.isNotEmpty ||
        guestLast != null && guestLast.isNotEmpty) {
      name = [guestFirst, guestLast]
          .where((p) => p != null && p.isNotEmpty)
          .join(' ')
          .trim();
    } else if (user is Map) {
      name = [user['firstName'], user['lastName']]
              .where((p) => p != null && p.toString().isNotEmpty)
              .join(' ')
              .trim()
              .isNotEmpty
          ? [user['firstName'], user['lastName']]
              .where((p) => p != null && p.toString().isNotEmpty)
              .map((p) => p.toString())
              .join(' ')
          : (user['username']?.toString() ?? 'Jugador $id');
    } else {
      name = json['name']?.toString() ?? 'Jugador $id';
    }

    return Player(
      id: id,
      userId: json['user_id'] as int? ??
          json['userId'] as int? ??
          (user is Map ? user['id'] as int? : null),
      name: name,
      email: user is Map ? user['email'] as String? : json['email'] as String?,
      avatarUrl: avatar,
      guestFirstName: guestFirst,
      guestLastName: guestLast,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'name': name,
        'email': email,
        'avatarUrl': avatarUrl,
        'guestFirstName': guestFirstName,
        'guestLastName': guestLastName,
      };
}

// Usar Team del servicio importado
