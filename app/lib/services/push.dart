import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../models.dart';

/// Onglets de la barre du bas.
class Tabs {
  static const home = 0, classements = 1, votes = 2, fantasy = 3;
}

/// Notifications : le serveur envoie à des « sujets » (tout le monde, les rappels, une promo).
/// L'app s'abonne aux bons sujets selon les choix de l'utilisateur.
class Push {
  static final ValueNotifier<int> tab = ValueNotifier<int>(Tabs.home);
  static final GlobalKey<ScaffoldMessengerState> messenger = GlobalKey<ScaffoldMessengerState>();
  static bool _started = false;

  static Future<void> init(UserProfile me) async {
    if (kIsWeb) return;
    if (!_started) {
      _started = true;
      FirebaseMessaging.onMessageOpenedApp.listen(_open);
      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n == null) return;
        messenger.currentState?.showSnackBar(SnackBar(
          content: Text('${n.title ?? ''}\n${n.body ?? ''}'.trim()),
          action: SnackBarAction(label: 'Voir', onPressed: () => _open(m)),
        ));
      });
      try {
        await FirebaseMessaging.instance.requestPermission();
        final initial = await FirebaseMessaging.instance.getInitialMessage();
        if (initial != null) _open(initial);
      } catch (_) {}
    }
    await syncTopics(me);
  }

  /// Abonnements : « all » pour tous, « rappels » et « promo_XXX » selon les réglages.
  static Future<void> syncTopics(UserProfile me) async {
    if (kIsWeb) return;
    final m = FirebaseMessaging.instance;
    try {
      await m.subscribeToTopic('all');
      if (me.notifRappels) {
        await m.subscribeToTopic('rappels');
      } else {
        await m.unsubscribeFromTopic('rappels');
      }
      for (final p in promoCodes) {
        if (me.notifPromo && me.promo == p) {
          await m.subscribeToTopic('promo_$p');
        } else {
          await m.unsubscribeFromTopic('promo_$p');
        }
      }
    } catch (_) {
      // Pas de réseau : on réessaiera au prochain lancement.
    }
  }

  static Future<void> unsubscribeAll() async {
    if (kIsWeb) return;
    final m = FirebaseMessaging.instance;
    try {
      await m.unsubscribeFromTopic('all');
      await m.unsubscribeFromTopic('rappels');
      for (final p in promoCodes) {
        await m.unsubscribeFromTopic('promo_$p');
      }
    } catch (_) {}
  }

  static void _open(RemoteMessage m) {
    switch ('${m.data['route'] ?? ''}') {
      case 'classements':
        tab.value = Tabs.classements;
      case 'votes':
        tab.value = Tabs.votes;
      case 'fantasy':
        tab.value = Tabs.fantasy;
      default:
        tab.value = Tabs.home;
    }
  }
}
