import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/services/auth_services.dart';

class LoginScreen extends StatelessWidget {
  final AuthService authService = AuthService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Bienvenido a KeepSync Sports')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              icon: const Icon(
                Icons.g_mobiledata,
                color: Colors.red,
              ),
              onPressed: () async {
                final success = await authService.signInWithGoogle();
                if (success && context.mounted) {
                  await authService.navigateAfterAuth(context);
                }
              },
              label: Text('Login with Google'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              icon: const Icon(
                Icons.facebook,
                color: Color.fromARGB(255, 2, 39, 70),
              ),
              onPressed: () async {
                final success = await authService.signInWithFacebook();
                if (success && context.mounted) {
                  await authService.navigateAfterAuth(context);
                }
              },
              label: Text('Login with FaceBook'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              icon: const Icon(
                Icons.email_outlined,
                color: Color.fromARGB(255, 2, 39, 70),
              ),
              onPressed: () {
                // final success =
                //     await authService.signInWithEmail('pepa', 'password123');
                // if (success) {
                //   if (context.mounted) {
                //     // Flutter 3.7+ only
                //     Navigator.pushReplacementNamed(context, '/login');
                //   }
                // }
                Navigator.pushReplacementNamed(context, '/login');
              },
              label: Text('Login with E-mail'),
            ),
          ],
        ),
      ),
    );
  }
}
