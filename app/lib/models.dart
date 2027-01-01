import 'package:cloud_firestore/cloud_firestore.dart';

final fs = FirebaseFirestore.instance;

// ---------- Promos et postes ----------

/// Codes des promos (dans la base) et leur nom affiché.
const promoCodes = ['TC1', 'TC2', 'DIC1', 'DIC2', 'DIC3'];
const promoChoices = ['TC1', 'TC2', 'DIC1', 'DIC2', 'DIC3', 'AUTRE'];

String promoLabel(String? code) {
  switch (code) {
    case 'TC1':
      return 'TC 1';
    case 'TC2':
      return 'TC 2';
    case 'DIC1':
      return 'DIC 1';
    case 'DIC2':
      return 'DIC 2';
    case 'DIC3':
      return 'DIC 3';
    case 'AUTRE':
      return 'Autre';
    default:
      return code ?? '';
  }
}

const positions = ['ATT', 'MIL', 'DEF', 'GB'];

String posLabel(String pos) {
  switch (pos) {
    case 'ATT':
      return 'Attaquant';
    case 'MIL':
      return 'Milieu';
    case 'DEF':
      return 'Défenseur';
    case 'GB':
      return 'Gardien';
    default:
      return pos;
  }
}

// ---------- Fantasy : règles ----------

const fantasyBudget = 40.0;
const fantasyTeamSize = 5; // 1 gardien + 4 joueurs de champ
const fantasyMaxPerPromo = 2;

const scoringRules = [
  ['Titulaire / remplaçant entré en jeu', '+2 / +1'],
  ['But (attaquant / milieu / défenseur ou gardien)', '+4 / +5 / +6'],
  ['Passe décisive', '+3'],
  ['Aucun but encaissé (défenseur, gardien)', '+4'],
  ['Homme du match', '+3'],
  ['Carton jaune / rouge', '−1 / −3'],
];

// ---------- Petites aides de lecture ----------

int asInt(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double asDouble(Object? v) => v is num ? v.toDouble() : double.tryParse('$v'.replaceAll(',', '.')) ?? 0;
String asStr(Object? v) => v == null ? '' : '$v';
Map<String, dynamic> asMap(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<dynamic> asList(Object? v) => v is List ? v : const [];
DateTime? asDate(Object? v) => v is Timestamp ? v.toDate().toUtc() : null;

String fmtPrice(double p) => p.toStringAsFixed(1).replaceAll('.', ',');

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
}

/// Nom court pour le terrain de la fantasy : « O. Diallo ».
String shortName(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.length < 2) return name;
  return '${parts.first.substring(0, 1)}. ${parts.sublist(1).join(' ')}';
}

// ---------- Dates (heure du Sénégal = UTC) ----------

DateTime nowSn() => DateTime.now().toUtc();

/// Semaine ISO, par exemple 2026-W52 : la même que celle calculée par le serveur.
String weekId(DateTime d) {
  final day = DateTime.utc(d.year, d.month, d.day);
  final thursday = day.add(Duration(days: 4 - day.weekday));
  final yearStart = DateTime.utc(thursday.year, 1, 1);
  final week = (thursday.difference(yearStart).inDays ~/ 7) + 1;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}

const _days = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];
const _months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];

String hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String dayLabel(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
String dateTimeLabel(DateTime d) => '${dayLabel(d)} · ${hhmm(d)}';

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

// ---------- Utilisateur ----------

DocumentReference<Map<String, dynamic>> userRef(String uid) => fs.collection('users').doc(uid);

class UserProfile {
  final String uid;
  final String name;
  final String email;
  final String promo;
  final String role; // '', 'responsable' ou 'admin'
  final bool notifRappels;
  final bool notifPromo;

  UserProfile(DocumentSnapshot<Map<String, dynamic>> d)
      : uid = d.id,
        name = asStr(d.data()?['name']),
        email = asStr(d.data()?['email']),
        promo = asStr(d.data()?['promo']),
        role = asStr(d.data()?['role']),
        notifRappels = d.data()?['notifRappels'] != false,
        notifPromo = d.data()?['notifPromo'] != false;

  bool get isAdmin => role == 'admin';
  bool get isStaff => role == 'admin' || role == 'responsable';
  bool get hasPromoTeam => promoCodes.contains(promo);
}

// ---------- Joueurs ----------

class Player {
  final String id;
  final String name;
  final String promo;
  final String pos;
  final int num;
  final double price;
  final bool active;
  /// '' = disponible, 'indispo' = incertain ou indisponible (panneau jaune), 'blesse' = blessé (panneau rouge).
  final String status;
  final String statusNote;
  // Statistiques de la saison (calculées par le serveur).
  final int mj, b, pd, hdm, cj, cr, fpts;

  Player({
    required this.id,
    required this.name,
    required this.promo,
    required this.pos,
    required this.num,
    required this.price,
    this.active = true,
    this.status = '',
    this.statusNote = '',
    this.mj = 0,
    this.b = 0,
    this.pd = 0,
    this.hdm = 0,
    this.cj = 0,
    this.cr = 0,
    this.fpts = 0,
  });

  factory Player.fromMap(String id, Map<String, dynamic> m) => Player(
        id: id,
        name: asStr(m['name']),
        promo: asStr(m['promo']),
        pos: asStr(m['pos']),
        num: asInt(m['num']),
        price: asDouble(m['price']),
        active: m['active'] != false,
        status: asStr(m['status']),
        statusNote: asStr(m['statusNote'] ?? m['note']),
        mj: asInt(m['mj']),
        b: asInt(m['b']),
        pd: asInt(m['pd']),
        hdm: asInt(m['hdm']),
        cj: asInt(m['cj']),
        cr: asInt(m['cr']),
        fpts: asInt(m['fpts']),
      );

  factory Player.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) => Player.fromMap(d.id, d.data() ?? {});
}

// ---------- Matchs ----------

class Goal {
  final String team; // code de la promo qui marque
  final String scorer; // id du joueur, vide pour un but contre son camp
  final String assist; // id du passeur, vide sinon
  final int min;
  Goal({required this.team, required this.scorer, this.assist = '', this.min = 0});
  factory Goal.fromMap(Map<String, dynamic> m) =>
      Goal(team: asStr(m['team']), scorer: asStr(m['scorer']), assist: asStr(m['assist']), min: asInt(m['min']));
  Map<String, dynamic> toMap() => {'team': team, 'scorer': scorer, 'assist': assist, 'min': min};
}

class CardEvent {
  final String pid;
  final String team;
  final String color; // 'jaune' ou 'rouge'
  final int min;
  CardEvent({required this.pid, required this.team, required this.color, this.min = 0});
  factory CardEvent.fromMap(Map<String, dynamic> m) =>
      CardEvent(pid: asStr(m['pid']), team: asStr(m['team']), color: asStr(m['color']), min: asInt(m['min']));
  Map<String, dynamic> toMap() => {'pid': pid, 'team': team, 'color': color, 'min': min};
}

/// Remplacement pendant le direct : [out] sort, [inn] entre.
class Sub {
  final String team, out, inn;
  final int min;
  const Sub({required this.team, required this.out, required this.inn, this.min = 0});
  factory Sub.fromMap(Map<String, dynamic> m) =>
      Sub(team: asStr(m['team']), out: asStr(m['out']), inn: asStr(m['in']), min: asInt(m['min']));
  Map<String, dynamic> toMap() => {'team': team, 'out': out, 'in': inn, 'min': min};
}

class Game {
  final String id;
  final String home, away;
  final DateTime kickoff;
  final String field;
  final int round;
  final String status; // 'programme' ou 'valide'
  final List<Goal> goals;
  final List<CardEvent> cards;
  final List<String> lineup;
  final String refereeUid, refereeName;
  final DateTime? voteOpen, voteClose;
  final Map<String, int> tally;
  final Map<String, int> picks; // pronostics « qui va l'emporter » : home / draw / away
  final String hdm; // id de l'homme du match une fois le vote clos
  final Map<String, dynamic> names; // id → nom, pour afficher sans relire les joueurs
  // Direct : rempli pendant le match par un responsable, sans valider le match.
  final bool liveOn;
  final DateTime? liveStart;
  final List<Goal> liveGoals;
  final Map<String, dynamic> liveNames;
  final List<Sub> liveSubs;
  // Compositions officielles : compo[promo] = {xi: [ids], subs: [ids]}.
  final Map<String, dynamic> compo;
  final List<String> starters; // titulaires, enregistrés à la validation (points fantasy)

  Game(DocumentSnapshot<Map<String, dynamic>> d)
      : id = d.id,
        home = asStr(d.data()?['home']),
        away = asStr(d.data()?['away']),
        kickoff = asDate(d.data()?['kickoff']) ?? nowSn(),
        field = asStr(d.data()?['field']),
        round = asInt(d.data()?['round']),
        status = asStr(d.data()?['status']),
        goals = asList(d.data()?['goals']).map((g) => Goal.fromMap(asMap(g))).toList(),
        cards = asList(d.data()?['cards']).map((c) => CardEvent.fromMap(asMap(c))).toList(),
        lineup = asList(d.data()?['lineup']).map((e) => '$e').toList(),
        refereeUid = asStr(d.data()?['refereeUid']),
        refereeName = asStr(d.data()?['refereeName']),
        voteOpen = asDate(d.data()?['voteOpen']),
        voteClose = asDate(d.data()?['voteClose']),
        tally = asMap(d.data()?['tally']).map((k, v) => MapEntry(k, asInt(v))),
        picks = asMap(d.data()?['picks']).map((k, v) => MapEntry(k, asInt(v))),
        hdm = asStr(d.data()?['hdm']),
        names = asMap(d.data()?['names']),
        liveOn = asMap(d.data()?['live'])['on'] == true,
        liveStart = asDate(asMap(d.data()?['live'])['start']),
        liveGoals = asList(asMap(d.data()?['live'])['goals']).map((g) => Goal.fromMap(asMap(g))).toList(),
        liveNames = asMap(asMap(d.data()?['live'])['names']),
        liveSubs = asList(asMap(d.data()?['live'])['subs']).map((x) => Sub.fromMap(asMap(x))).toList(),
        compo = asMap(d.data()?['compo']),
        starters = asList(d.data()?['starters']).map((e) => '$e').toList();

  bool get validated => status == 'valide';
  int get homeScore => goals.where((g) => g.team == home).length;
  int get awayScore => goals.where((g) => g.team == away).length;
  String get title => '${promoLabel(home)} – ${promoLabel(away)}';
  String get score => '$homeScore – $awayScore';
  String nameOf(String pid) {
    var n = asStr(names[pid]);
    if (n.isEmpty) n = asStr(liveNames[pid]);
    if (n.isEmpty) n = asStr(asMap(compo['names'])[pid]);
    return n.isEmpty ? 'Joueur' : n;
  }

  List<String> xiOf(String team) => asList(asMap(compo[team])['xi']).map((e) => '$e').toList();
  List<String> benchOf(String team) => asList(asMap(compo[team])['subs']).map((e) => '$e').toList();
  bool hasCompo(String team) => xiOf(team).isNotEmpty;
  bool get anyCompo => hasCompo(home) || hasCompo(away);

  /// Joueurs sur le terrain d'une équipe pendant le direct (onze de départ ± remplacements).
  List<String> onPitch(String team) {
    final on = [...xiOf(team)];
    for (final s in liveSubs.where((s) => s.team == team)) {
      on.remove(s.out);
      if (s.inn.isNotEmpty && !on.contains(s.inn)) on.add(s.inn);
    }
    return on;
  }

  /// Match en cours de direct (pas encore validé).
  bool get isLive => liveOn && !validated;
  int get liveHome => liveGoals.where((g) => g.team == home).length;
  int get liveAway => liveGoals.where((g) => g.team == away).length;

  /// Minute de jeu depuis le coup d'envoi du direct (0 si pas commencé).
  int get liveMinute {
    if (liveStart == null) return 0;
    final m = nowSn().difference(liveStart!).inMinutes + 1;
    return m < 1 ? 1 : m;
  }

  bool get votesOpen {
    final now = nowSn();
    return validated && voteOpen != null && voteClose != null && !now.isBefore(voteOpen!) && now.isBefore(voteClose!);
  }

  bool get votesClosed => voteClose != null && !nowSn().isBefore(voteClose!);
  int get totalVotes => tally.values.fold(0, (a, b) => a + b);
}

/// Heures du vote pour l'homme du match : de 20:00 à 23:55 le jour du match.
DateTime voteOpenFor(DateTime kickoff) => DateTime.utc(kickoff.year, kickoff.month, kickoff.day, 20, 0);
DateTime voteCloseFor(DateTime kickoff) => DateTime.utc(kickoff.year, kickoff.month, kickoff.day, 23, 55);

// ---------- Classement (calculé par le serveur dans stats/season) ----------

class Standing {
  final String promo;
  final int j, g, n, p, bp, bc, pts;
  Standing(Map<String, dynamic> m)
      : promo = asStr(m['promo']),
        j = asInt(m['j']),
        g = asInt(m['g']),
        n = asInt(m['n']),
        p = asInt(m['p']),
        bp = asInt(m['bp']),
        bc = asInt(m['bc']),
        pts = asInt(m['pts']);
  int get diff => bp - bc;
  String get diffLabel => diff > 0 ? '+$diff' : (diff < 0 ? '−${-diff}' : '0');
}

/// Journées à partir desquelles la fantasy et les effectifs s'ouvrent (journées validées).
const fantasyOpensAfterRound = 1; // « Créer mon équipe » dès la 2e journée
const fantasyRankingAfterRound = 2; // classement fantasy après la 2e journée
const squadsAfterRound = 0; // effectifs visibles tout de suite (mettre 1 pour attendre la J1)

const playerStatuses = ['', 'indispo', 'blesse'];
const playerStatusLabels = {'': 'Disponible', 'indispo': 'Incertain / indisponible', 'blesse': 'Blessé'};

class SeasonStats {
  final List<Standing> standings;
  final Map<String, Player> players;
  final int round;
  final Map<String, dynamic> lastWeek;

  SeasonStats(DocumentSnapshot<Map<String, dynamic>> d)
      : standings = asList(d.data()?['standings']).map((e) => Standing(asMap(e))).toList(),
        players = asMap(d.data()?['players']).map((k, v) => MapEntry(k, Player.fromMap(k, asMap(v)))),
        round = asInt(d.data()?['round']),
        lastWeek = asMap(d.data()?['lastWeek']);

  Standing? standingOf(String promo) {
    for (final s in standings) {
      if (s.promo == promo) return s;
    }
    return null;
  }

  int rankOf(String promo) {
    for (var i = 0; i < standings.length; i++) {
      if (standings[i].promo == promo) return i + 1;
    }
    return 0;
  }
}

DocumentReference<Map<String, dynamic>> get seasonRef => fs.collection('stats').doc('season');
DocumentReference<Map<String, dynamic>> get fantasyRankingRef => fs.collection('stats').doc('fantasy');
DocumentReference<Map<String, dynamic>> get appConfigRef => fs.collection('config').doc('app');

/// Un sondage lancé par les administrateurs.
class Poll {
  final String id, question;
  final List<String> options;
  final Map<String, int> counts;
  final bool active;
  final DateTime? createdAt;
  Poll(DocumentSnapshot<Map<String, dynamic>> d)
      : id = d.id,
        question = asStr(d.data()?['question']),
        options = asList(d.data()?['options']).map((e) => asStr(e)).toList(),
        counts = asMap(d.data()?['counts']).map((k, v) => MapEntry(k, asInt(v))),
        active = d.data()?['active'] == true,
        createdAt = asDate(d.data()?['createdAt']);
  int countOf(int i) => counts['$i'] ?? 0;
  int get total => counts.values.fold(0, (a, b) => a + b);
}

/// Un commentaire sous un match.
class Comment {
  final String id, uid, name, promo, text;
  final DateTime? at;
  Comment(DocumentSnapshot<Map<String, dynamic>> d)
      : id = d.id,
        uid = asStr(d.data()?['uid']),
        name = asStr(d.data()?['name']),
        promo = asStr(d.data()?['promo']),
        text = asStr(d.data()?['text']),
        at = asDate(d.data()?['at']);
}

DocumentReference<Map<String, dynamic>> get fantasyConfigRef => fs.collection('config').doc('fantasy');
