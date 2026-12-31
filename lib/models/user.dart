import 'package:sportify_amateur/models/role.dart';

class User {
  final int id;
  final String name;
  final String email;
  final String? username;
  final String? firstName;
  final String? lastName;
  final String? avatarUrl;
  final List<Role> roles;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  User({
    required this.id,
    required this.name,
    required this.email,
    this.username,
    this.firstName,
    this.lastName,
    this.avatarUrl,
    required this.roles,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    final first = json['firstName']?.toString() ?? json['first_name']?.toString();
    final last = json['lastName']?.toString() ?? json['last_name']?.toString();
    final composed = [first, last]
        .where((p) => p != null && p.trim().isNotEmpty)
        .map((p) => p!.trim())
        .join(' ');
    final rawName = json['name']?.toString().trim() ?? '';
    final username = json['username']?.toString();
    return User(
      id: json['id'],
      name: rawName.isNotEmpty
          ? rawName
          : (composed.isNotEmpty ? composed : (username ?? '')),
      email: json['email']?.toString() ?? '',
      username: username,
      firstName: first,
      lastName: last,
      avatarUrl: _parseAvatarUrl(json['avatarUrl'] ?? json['avatar_url']),
      roles: json['userRoles'] != null
          ? (json['userRoles'] as List)
              .map((userRole) => Role.fromJson(userRole['role']))
              .toList()
          : [],
      isActive: json['isActive'] ?? true,
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt: DateTime.parse(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'username': username,
      'roles': roles.map((role) => role.toJson()).toList(),
      'isActive': isActive,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static String? _parseAvatarUrl(dynamic raw) {
    final url = raw?.toString().trim();
    if (url == null || url.isEmpty || url == 'null') return null;
    return url;
  }

  String get displayName => name.isNotEmpty ? name : (username ?? email);

  bool hasRole(String roleName) {
    return roles.any((role) => role.name == roleName);
  }

  bool hasAnyRole(List<String> roleNames) {
    return roles.any((role) => roleNames.contains(role.name));
  }
}
