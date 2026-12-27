import 'dart:ui' show PlatformDispatcher;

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
import 'screens/match_poll.dart';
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

  // Au lieu d'une page blanche, toute erreur grave s'affiche en clair à l'écran.
  ErrorWidget.builder = (details) => ErrorScreen(details.exception, inline: true);
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Erreur : $error\n$stack');
    if (!_started) runApp(ErrorScreen(error));
    return true;
  };

  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    if (!kIsWeb) FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
  } catch (e, s) {
    debugPrint('Erreur au démarrage : $e\n$s');
    runApp(ErrorScreen(e));
    return;
  }
  _started = true;
  runApp(const FootyApp());
}

bool _started = false;

/// Écran affiché quand l'app ne peut pas démarrer : le message aide à trouver la cause.
class ErrorScreen extends StatelessWidget {
  const ErrorScreen(this.error, {super.key, this.inline = false});
  final Object error;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      color: const Color(0xFFEDE3CF),
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Oups, Footy Polytech n\'a pas pu s\'afficher',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF121212))),
            const SizedBox(height: 12),
            const Text(
                'Recharge la page. Si ça continue, essaie un autre navigateur ou une fenêtre privée, '
                'puis envoie ce message à un responsable :',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Color(0xFF5A5040))),
            const SizedBox(height: 16),
            SelectableText('$error',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, fontFamily: 'monospace', color: Color(0xFFC2410C))),
          ],
        ),
      ),
    );
    if (inline) return Material(child: body);
    return MaterialApp(debugShowCheckedModeBanner: false, home: Material(child: body));
  }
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
      // Sur ordinateur : l'app reste à la largeur d'un téléphone, centrée sur fond beige.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        if (mq.size.width <= 520) return child!;
        return ColoredBox(
          color: C.line,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: MediaQuery(
                data: mq.copyWith(size: Size(480, mq.size.height)),
                child: ClipRect(child: child!),
              ),
            ),
          ),
        );
      },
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
        if (auth.hasError) return ErrorScreen(auth.error!, inline: true);
        if (auth.connectionState == ConnectionState.waiting) return const Splash();
        final user = auth.data;
        if (user == null) return const IntroScreen();
        return StreamBuilder(
          stream: userRef(user.uid).snapshots(),
          builder: (context, snap) {
            if (snap.hasError) return ErrorScreen(snap.error!, inline: true);
            if (!snap.hasData) return const Splash();
            if (!snap.data!.exists) return CompleteProfileScreen(email: user.email ?? '');
            final me = UserProfile(snap.data!);
            return MaintenanceGate(me: me, child: Shell(me: me));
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
