import 'package:flutter/material.dart';
import 'package:sportify_amateur/models/user.dart';
import 'package:sportify_amateur/widgets/player_avatar.dart';

class UserDetailScreen extends StatelessWidget {
  final User user;

  const UserDetailScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(user.name),
      ),
      body: Center(
        child: Card(
          elevation: 8.0, // Sombra para el efecto flotante
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0), // Bordes redondeados
          ),
          margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 32.0),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PlayerAvatar(
                  avatarUrl: user.avatarUrl,
                  displayName: user.displayName,
                  radius: 50,
                ),
                const SizedBox(height: 20),
                Text(
                  user.name,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  user.email,
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const Divider(
                  height: 30,
                  thickness: 1,
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Roles:',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ...user.roles.map((role) {
                  return ListTile(
                    leading: const Icon(Icons.check, color: Colors.green),
                    title: Text(role.name),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
