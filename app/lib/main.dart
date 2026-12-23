import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

// Fichier créé automatiquement par le robot de construction (tool/gen_firebase_options.js).
import 'firebase_options.dart';
import 'models.dart';
import 'screens/intro_screen.dart';
import 'screens/shell.dart';
import 'services/push.dart';
import 'theme.dart';

/// Notifications reçues app fermée : le système les affiche tout seul.
@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (!kIsWeb) FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
  runApp(const FootyApp());
}

class FootyApp extends StatelessWidget {
  const FootyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Footy Polytech',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      scaffoldMessengerKey: Push.messenger,
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AuthGate(),
    );
  }
}

/// Pas connecté → introduction et inscription. Connecté sans profil → compléter le profil.
/// Sinon → l'application.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, auth) {
        if (auth.connectionState == ConnectionState.waiting) return const Splash();
        final user = auth.data;
        if (user == null) return const IntroScreen();
        return StreamBuilder(
          stream: userRef(user.uid).snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) return const Splash();
            if (!snap.data!.exists) return CompleteProfileScreen(email: user.email ?? '');
            return Shell(me: UserProfile(snap.data!));
          },
        );
      },
    );
  }
}

class Splash extends StatelessWidget {
  const Splash({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.ink,
        body: Center(child: Text('FOOTY POLYTECH', style: big(34, color: C.onInk))),
      );
}
