import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models.dart';

/// Toutes les lectures et écritures dans la base, au même endroit.
class Data {
  static String get uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  // ---------- Adresse EPT (obligatoire pour voter pour le joueur de la semaine) ----------
  static bool get isEptVerified {
    final u = FirebaseAuth.instance.currentUser;
    return u != null && u.emailVerified && (u.email ?? '').toLowerCase().endsWith('@ept.sn');
  }

  static String get authEmail => (FirebaseAuth.instance.currentUser?.email ?? '').toLowerCase();
  static DateTime? get accountCreated => FirebaseAuth.instance.currentUser?.metadata.creationTime?.toUtc();

  static Future<void> sendEptVerification() => FirebaseAuth.instance.currentUser!.sendEmailVerification();

  /// Envoie un lien sur l'adresse EPT : une fois cliqué, elle devient l'adresse du compte.
  static Future<void> changeToEptEmail(String email) =>
      FirebaseAuth.instance.currentUser!.verifyBeforeUpdateEmail(email.trim().toLowerCase());

  static Future<bool> refreshVerification() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return false;
    await u.reload();
    await FirebaseAuth.instance.currentUser?.getIdToken(true);
    return isEptVerified;
  }

  /// Après un changement d'adresse, met le profil à jour.
  static Future<void> syncEmail() async {
    final e = authEmail;
    if (e.isEmpty || uid.isEmpty) return;
    final d = await userRef(uid).get();
    if (d.exists && asStr(d.data()?['email']) != e) await userRef(uid).update({'email': e});
  }

  // ---------- Profil ----------

  static Future<void> createProfile({required String name, required String email, required String promo}) {
    return userRef(uid).set({
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'promo': promo,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> updateProfile(Map<String, dynamic> fields) => userRef(uid).update(fields);

  // ---------- Matchs ----------

  static CollectionReference<Map<String, dynamic>> get matches => fs.collection('matches');

  /// Les derniers matchs et les prochains, du plus récent au plus ancien.
  static Stream<List<Game>> recentMatches({int limit = 12}) => matches
      .orderBy('kickoff', descending: true)
      .limit(limit)
      .snapshots()
      .map((q) => q.docs.map(Game.new).toList());

  /// Matchs à venir (et ceux commencés depuis moins de 3 heures), du plus proche au plus lointain.
  static Stream<List<Game>> upcomingMatches({int limit = 10}) => matches
      .where('kickoff', isGreaterThanOrEqualTo: Timestamp.fromDate(nowSn().subtract(const Duration(hours: 3))))
      .orderBy('kickoff')
      .limit(limit)
      .snapshots()
      .map((q) => q.docs.map(Game.new).toList());

  /// Matchs déjà commencés, du plus récent au plus ancien.
  static Stream<List<Game>> pastMatches({int limit = 10}) => matches
      .where('kickoff', isLessThan: Timestamp.fromDate(nowSn()))
      .orderBy('kickoff', descending: true)
      .limit(limit)
      .snapshots()
      .map((q) => q.docs.map(Game.new).toList());

  /// Matchs d'un jour donné (heure du Sénégal).
  static Stream<List<Game>> matchesOn(DateTime day) {
    final start = DateTime.utc(day.year, day.month, day.day);
    return matches
        .where('kickoff', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('kickoff', isLessThan: Timestamp.fromDate(start.add(const Duration(days: 1))))
        .orderBy('kickoff')
        .snapshots()
        .map((q) => q.docs.map(Game.new).toList());
  }

  static Stream<Game> match(String id) => matches.doc(id).snapshots().map(Game.new);

  // ---------- Votes ----------

  static Future<bool> hasVotedMatch(String matchId) async =>
      (await matches.doc(matchId).collection('votes').doc(uid).get()).exists;

  /// Un vote par personne : le bulletin et le compteur changent ensemble, sinon rien ne change.
  static Future<void> voteMatch(String matchId, String pid) {
    final batch = fs.batch();
    batch.set(matches.doc(matchId).collection('votes').doc(uid), {'pid': pid, 'at': FieldValue.serverTimestamp()});
    batch.update(matches.doc(matchId), {'tally.$pid': FieldValue.increment(1)});
    return batch.commit();
  }

  static DocumentReference<Map<String, dynamic>> week(String wid) => fs.collection('weeks').doc(wid);

  static Future<bool> hasVotedWeek(String wid) async => (await week(wid).collection('votes').doc(uid).get()).exists;

  static Future<void> voteWeek(String wid, String pid) {
    final batch = fs.batch();
    batch.set(week(wid).collection('votes').doc(uid), {'pid': pid, 'at': FieldValue.serverTimestamp()});
    batch.update(week(wid), {'tally.$pid': FieldValue.increment(1)});
    return batch.commit();
  }

  // ---------- Fantasy ----------

  static DocumentReference<Map<String, dynamic>> fantasy(String userId) => fs.collection('fantasy').doc(userId);

  static Future<void> saveFantasy({
    required String teamName,
    required List<String> players,
    required String captain,
    required UserProfile me,
  }) {
    return fantasy(uid).set({
      'teamName': teamName.trim(),
      'players': players,
      'captain': captain,
      'ownerName': me.name,
      'promo': me.promo,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> setCaptain(String pid) =>
      fantasy(uid).update({'captain': pid, 'updatedAt': FieldValue.serverTimestamp()});

  // ---------- Espace responsable ----------

  static CollectionReference<Map<String, dynamic>> get players => fs.collection('players');

  static Stream<List<Player>> playersOf(String promo) => players.where('promo', isEqualTo: promo).snapshots().map((q) {
        final list = q.docs.map(Player.fromDoc).where((p) => p.active).toList();
        list.sort((a, b) => a.num.compareTo(b.num));
        return list;
      });

  static Future<List<Player>> playersOfOnce(String promo) async {
    final q = await players.where('promo', isEqualTo: promo).get();
    final list = q.docs.map(Player.fromDoc).where((p) => p.active).toList();
    list.sort((a, b) => a.num.compareTo(b.num));
    return list;
  }

  static Future<void> savePlayer({
    String? id,
    required String name,
    required String promo,
    required String pos,
    required int num,
    required double price,
    required String byName,
    String status = '',
    String statusNote = '',
  }) async {
    final data = {
      'name': name.trim(),
      'promo': promo,
      'pos': pos,
      'num': num,
      'price': price,
      'status': status,
      'statusNote': status.isEmpty ? '' : statusNote.trim(),
      'active': true,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (id == null) {
      await players.add(data);
      await log(byName, 'a ajouté $name (${promoLabel(promo)})');
    } else {
      await players.doc(id).update(data);
      await log(byName, 'a modifié $name (${promoLabel(promo)})');
    }
  }

  static Future<void> removePlayer(Player p, String byName) async {
    await players.doc(p.id).update({'active': false, 'updatedAt': FieldValue.serverTimestamp()});
    await log(byName, 'a retiré ${p.name} de l\'effectif ${promoLabel(p.promo)}');
  }

  static Future<void> saveMatch({
    String? id,
    required String home,
    required String away,
    required DateTime kickoff,
    required String field,
    required int round,
    required String refereeUid,
    required String refereeName,
    required String byName,
  }) async {
    final data = {
      'home': home,
      'away': away,
      'kickoff': Timestamp.fromDate(kickoff),
      'field': field.trim(),
      'round': round,
      'refereeUid': refereeUid,
      'refereeName': refereeName,
      'voteOpen': Timestamp.fromDate(voteOpenFor(kickoff)),
      'voteClose': Timestamp.fromDate(voteCloseFor(kickoff)),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': uid,
    };
    final title = '${promoLabel(home)} – ${promoLabel(away)}';
    if (id == null) {
      await matches.add({
        ...data,
        'status': 'programme',
        'goals': <Map<String, dynamic>>[],
        'cards': <Map<String, dynamic>>[],
        'lineup': <String>[],
        'names': <String, String>{},
        'tally': <String, int>{},
        'createdAt': FieldValue.serverTimestamp(),
      });
      await log(byName, 'a programmé $title (${dateTimeLabel(kickoff)})');
    } else {
      await matches.doc(id).update(data);
      await log(byName, 'a modifié le programme de $title');
    }
  }

  static Future<void> deleteMatch(Game m, String byName) async {
    await matches.doc(m.id).delete();
    await log(byName, 'a supprimé le match ${m.title}');
  }

  static Future<void> saveResult({
    required Game m,
    required List<Goal> goals,
    required List<CardEvent> cards,
    required List<String> lineup,
    required Map<String, String> names,
    required String byName,
    List<String> starters = const [],
  }) async {
    final wasValidated = m.validated;
    await matches.doc(m.id).update({
      'goals': goals.map((g) => g.toMap()).toList(),
      'cards': cards.map((c) => c.toMap()).toList(),
      'lineup': lineup,
      'starters': starters,
      'names': names,
      'status': 'valide',
      'live.on': false,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': uid,
    });
    final h = goals.where((g) => g.team == m.home).length;
    final a = goals.where((g) => g.team == m.away).length;
    await log(byName, '${wasValidated ? 'a corrigé' : 'a validé'} ${m.title} ($h – $a)');
  }

  // ---------- Direct ----------

  /// Coup d'envoi du direct. Le match reste « programmé » : rien n'est compté avant la validation.
  static Future<void> startLive(Game m, String byName) async {
    await matches.doc(m.id).update({
      'live.on': true,
      'live.start': FieldValue.serverTimestamp(),
      'live.by': byName,
    });
    await log(byName, 'a lancé le direct de ${m.title}');
  }

  /// Arrête le direct sans rien valider (erreur, match annulé…). Les buts saisis sont gardés.
  static Future<void> stopLive(Game m, String byName) async {
    await matches.doc(m.id).update({'live.on': false});
    await log(byName, 'a arrêté le direct de ${m.title}');
  }

  /// Publie (ou corrige) la composition d'une équipe : onze de départ et remplaçants.
  static Future<void> saveCompo(Game m, String team, List<String> xi, List<String> bench, Map<String, String> names, String byName) async {
    await matches.doc(m.id).update({
      'compo.$team.xi': xi,
      'compo.$team.subs': bench,
      'compo.$team.at': FieldValue.serverTimestamp(),
      for (final e in names.entries) 'compo.names.${e.key}': e.value,
    });
    await log(byName, 'a publié la compo de ${promoLabel(team)} pour ${m.title}');
  }

  /// Ajoute ou retire un remplacement du direct (transaction, comme pour les buts).
  static Future<void> editLiveSubs(String matchId, {Sub? add, int? removeAt, Map<String, String> names = const {}}) async {
    final ref = matches.doc(matchId);
    await fs.runTransaction((t) async {
      final m = Game(await t.get(ref));
      final subs = [...m.liveSubs];
      if (add != null) subs.add(add);
      if (removeAt != null && removeAt >= 0 && removeAt < subs.length) subs.removeAt(removeAt);
      subs.sort((a, b) => a.min.compareTo(b.min));
      t.update(ref, {
        'live.subs': subs.map((x) => x.toMap()).toList(),
        for (final e in names.entries) 'live.names.${e.key}': e.value,
      });
    });
  }

  /// Ajoute ou retire un but du direct (relit le match pour ne pas écraser un but ajouté par un autre responsable).
  static Future<void> editLiveGoals(String matchId, {Goal? add, int? removeAt, Map<String, String> names = const {}}) async {
    final ref = matches.doc(matchId);
    await fs.runTransaction((t) async {
      final m = Game(await t.get(ref));
      final goals = [...m.liveGoals];
      if (add != null) goals.add(add);
      if (removeAt != null && removeAt >= 0 && removeAt < goals.length) goals.removeAt(removeAt);
      goals.sort((a, b) => a.min.compareTo(b.min));
      t.update(ref, {
        'live.goals': goals.map((g) => g.toMap()).toList(),
        for (final e in names.entries) 'live.names.${e.key}': e.value,
      });
    });
  }

  // ---------- Responsables ----------

  static Stream<List<UserProfile>> staff() => fs
      .collection('users')
      .where('role', whereIn: ['admin', 'responsable'])
      .snapshots()
      .map((q) => q.docs.map(UserProfile.new).toList());

  static Future<List<UserProfile>> findUserByEmail(String email) async {
    final q = await fs.collection('users').where('email', isEqualTo: email.trim().toLowerCase()).limit(5).get();
    return q.docs.map(UserProfile.new).toList();
  }

  static Future<void> setRole(UserProfile u, String role, String byName) async {
    await userRef(u.uid).update({'role': role});
    await log(byName, role.isEmpty ? 'a retiré le rôle de responsable à ${u.name}' : 'a nommé ${u.name} responsable');
  }

  // ---------- Historique ----------

  // ---------- Pronostic « qui va l'emporter » (un par personne, avant le coup d'envoi) ----------
  static Stream<String?> myPick(String mid) =>
      matches.doc(mid).collection('picks').doc(uid).snapshots().map((d) => d.exists ? asStr(d.data()?['p']) : null);

  static Future<void> pickWinner(String mid, String side) async {
    final b = fs.batch();
    b.set(matches.doc(mid).collection('picks').doc(uid), {'p': side, 'at': FieldValue.serverTimestamp()});
    b.update(matches.doc(mid), {'picks.$side': FieldValue.increment(1)});
    await b.commit();
  }

  // ---------- Commentaires d'un match ----------
  static Stream<List<Comment>> comments(String mid, {int limit = 50}) => matches
      .doc(mid)
      .collection('comments')
      .orderBy('at', descending: true)
      .limit(limit)
      .snapshots()
      .map((q) => q.docs.map(Comment.new).toList());

  static Future<void> addComment(String mid, String text, UserProfile me) => matches.doc(mid).collection('comments').add({
        'uid': uid,
        'name': me.name,
        'promo': me.promo,
        'text': text.trim(),
        'at': FieldValue.serverTimestamp(),
      });

  static Future<void> deleteComment(String mid, String id) => matches.doc(mid).collection('comments').doc(id).delete();

  // ---------- Sondages des administrateurs ----------
  static CollectionReference<Map<String, dynamic>> get _polls => fs.collection('polls');

  static Stream<List<Poll>> polls() => _polls
      .orderBy('createdAt', descending: true)
      .limit(30)
      .snapshots()
      .map((q) => q.docs.map(Poll.new).toList());

  /// Le sondage en cours le plus récent auquel la personne n'a pas encore répondu.
  static Future<Poll?> pollToAnswer() async {
    final q = await _polls.where('active', isEqualTo: true).limit(5).get();
    final list = q.docs.map(Poll.new).toList()
      ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
    for (final p in list) {
      final v = await _polls.doc(p.id).collection('votes').doc(uid).get();
      if (!v.exists) return p;
    }
    return null;
  }

  static Future<void> answerPoll(String id, int option) async {
    final b = fs.batch();
    b.set(_polls.doc(id).collection('votes').doc(uid), {'o': option, 'at': FieldValue.serverTimestamp()});
    b.update(_polls.doc(id), {'counts.$option': FieldValue.increment(1)});
    await b.commit();
  }

  static Future<void> createPoll(String question, List<String> options, String byName) async {
    await _polls.add({
      'question': question,
      'options': options,
      'counts': <String, int>{},
      'active': true,
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': byName,
    });
    await log(byName, 'a lancé le sondage « $question »');
  }

  static Future<void> setPollActive(String id, bool active, String byName) async {
    await _polls.doc(id).update({'active': active});
    await log(byName, active ? 'a rouvert un sondage' : 'a fermé un sondage');
  }

  static Future<void> deletePoll(String id, String byName) async {
    await _polls.doc(id).delete();
    await log(byName, 'a supprimé un sondage');
  }

  // ---------- Mode maintenance (administrateur) ----------
  static Future<void> setMaintenance(bool on, String message, String byName, {String apkUrl = '', String updateNote = ''}) async {
    await appConfigRef.set({
      'maintenance': on,
      'message': message.trim(),
      'apkUrl': apkUrl.trim(),
      'updateNote': updateNote.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await log(byName, on ? 'a activé le mode maintenance' : 'a désactivé le mode maintenance');
  }

  // ---------- Avis des utilisateurs (un avis par personne, modifiable) ----------
  static Future<void> sendFeedback({
    required int rating,
    required String likes,
    required String wants,
    required UserProfile me,
    required int minutes,
    required String platform,
  }) =>
      fs.collection('feedback').doc(uid).set({
        'rating': rating,
        'likes': likes.trim(),
        'wants': wants.trim(),
        'name': me.name,
        'promo': me.promo,
        'minutes': minutes,
        'platform': platform,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  static Stream<List<Map<String, dynamic>>> feedbacks() => fs
      .collection('feedback')
      .orderBy('updatedAt', descending: true)
      .limit(300)
      .snapshots()
      .map((q) => q.docs.map((d) => d.data()).toList());

  static Future<void> log(String byName, String text) => fs.collection('logs').add({
        'at': FieldValue.serverTimestamp(),
        'by': uid,
        'byName': byName,
        'text': text,
      });

  static Stream<List<Map<String, dynamic>>> logs({int limit = 15}) => fs
      .collection('logs')
      .orderBy('at', descending: true)
      .limit(limit)
      .snapshots()
      .map((q) => q.docs.map((d) => d.data()).toList());
}
