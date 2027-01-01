import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';

const _posOrder = ['GB', 'DEF', 'MIL', 'ATT'];
const _posTitles = {'GB': 'Gardien', 'DEF': 'Défense', 'MIL': 'Milieu', 'ATT': 'Attaque'};
const maxStarters = 11;
const _pitch = Color(0xFF2F6B3A);
const _pitchLine = Color(0xFF4F8A58);

int _posRank(String pos) {
  final i = _posOrder.indexOf(pos);
  return i < 0 ? 9 : i;
}

/// Tout le monde : les compositions officielles des deux équipes (et les remplacements du direct).
class CompoViewScreen extends StatefulWidget {
  final String matchId;
  final String? firstTeam; // l'équipe affichée en premier (la promo de l'utilisateur, si elle joue)
  const CompoViewScreen({super.key, required this.matchId, this.firstTeam});

  @override
  State<CompoViewScreen> createState() => _CompoViewScreenState();
}

class _CompoViewScreenState extends State<CompoViewScreen> {
  int _tab = 0;
  bool _tabSet = false;
  final Map<String, Future<List<Player>>> _squads = {};

  Future<List<Player>> _squad(String promo) => _squads[promo] ??= Data.playersOfOnce(promo);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder(
          stream: Data.matches.doc(widget.matchId).snapshots(),
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text(friendlyError(snap.error!)));
            if (!snap.hasData) return const Loading();
            if (!snap.data!.exists) return const Center(child: Text('Ce match n\'existe plus.'));
            final m = Game(snap.data!);
            if (!_tabSet) {
              _tabSet = true;
              if (widget.firstTeam == m.away) _tab = 1;
            }
            final team = _tab == 0 ? m.home : m.away;
            return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              ScreenHeader(title: 'Compositions', subtitle: m.title, back: true),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  PillTabs(
                    labels: [promoLabel(m.home), promoLabel(m.away)],
                    index: _tab,
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                  const SizedBox(height: 12),
                  if (!m.hasCompo(team))
                    Panel(child: Text('La compo de ${promoLabel(team)} n\'est pas encore publiée.', style: body(14)))
                  else
                    FutureBuilder<List<Player>>(
                      future: _squad(team),
                      builder: (context, sq) {
                        final byId = {for (final p in sq.data ?? const <Player>[]) p.id: p};
                        return _CompoView(m: m, team: team, byId: byId);
                      },
                    ),
                ]),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _CompoView extends StatelessWidget {
  final Game m;
  final String team;
  final Map<String, Player> byId;
  const _CompoView({required this.m, required this.team, required this.byId});

  String _pos(String pid) => byId[pid]?.pos ?? '';

  /// Un joueur sur le terrain : maillot de sa promo avec son numéro, et son nom dessous.
  Widget _shirt(String pid, int? outAt, {bool onDark = true, int? inAt}) {
    final p = byId[pid];
    return SizedBox(
      width: 74,
      child: Column(children: [
        Stack(clipBehavior: Clip.none, children: [
          Jersey(promo: team, size: 50, label: p != null ? '${p.num}' : ''),
          if (p != null && p.status.isNotEmpty) Positioned(right: -4, top: -4, child: StatusSign(p.status, size: 16)),
          if (outAt != null)
            Positioned(
              left: -6,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(color: C.live, borderRadius: BorderRadius.circular(6)),
                child: Text('↓ ${outAt > 0 ? "$outAt'" : ''}', style: body(10, color: Colors.white, weight: FontWeight.w800)),
              ),
            ),
          if (inAt != null)
            Positioned(
              left: -6,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(color: const Color(0xFF2E7D32), borderRadius: BorderRadius.circular(6)),
                child: Text('↑ ${inAt > 0 ? "$inAt'" : ''}', style: body(10, color: Colors.white, weight: FontWeight.w800)),
              ),
            ),
        ]),
        const SizedBox(height: 4),
        Text(shortName(p?.name ?? m.nameOf(pid)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: body(11, color: onDark ? C.onInk : C.ink, weight: FontWeight.w700)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final xi = m.xiOf(team)..sort((a, b) => _posRank(_pos(a)).compareTo(_posRank(_pos(b))));
    final bench = m.benchOf(team);
    final subs = m.liveSubs.where((s) => s.team == team).toList();
    final outMin = {for (final s in subs) s.out: s.min};
    final inMin = {for (final s in subs) s.inn: s.min};
    final groups = <String, List<String>>{};
    for (final pid in xi) {
      groups.putIfAbsent(_pos(pid).isEmpty ? 'AUTRE' : _pos(pid), () => []).add(pid);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Fond vert pelouse : les maillots noirs (TC2, DIC3) restent bien visibles.
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _pitch,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _pitchLine, width: 2),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            PromoShield(promo: team, width: 44, light: true),
            const SizedBox(width: 12),
            Expanded(child: Text('ONZE DE DÉPART', style: big(20, color: C.onInk))),
            Text('${xi.length}', style: big(20, color: C.gold)),
          ]),
          // De l'attaque (en haut) au gardien (en bas), comme sur un terrain.
          for (final pos in [..._posOrder.reversed, 'AUTRE'])
            if (groups[pos] != null) ...[
              const SizedBox(height: 14),
              Text((_posTitles[pos] ?? 'Autres').toUpperCase(),
                  textAlign: TextAlign.center, style: body(11, color: C.onInkMuted, weight: FontWeight.w800)),
              const SizedBox(height: 6),
              Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
                for (final pid in groups[pos]!) _shirt(pid, outMin[pid]),
              ]),
            ],
        ]),
      ),
      if (bench.isNotEmpty) ...[
        const SectionTitle('Remplaçants'),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final pid in bench) _shirt(pid, null, onDark: false, inAt: inMin[pid]),
        ]),
      ],
      if (subs.isNotEmpty) ...[
        const SectionTitle('Remplacements'),
        for (final s in subs)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '${s.min > 0 ? "${s.min}' · " : ''}${shortName(m.nameOf(s.inn))} remplace ${shortName(m.nameOf(s.out))}',
              style: body(13),
            ),
          ),
      ],
    ]);
  }
}

/// Responsables : choisir le onze de départ et les remplaçants de chaque équipe, puis publier.
class CompoEditScreen extends StatefulWidget {
  final UserProfile me;
  final String matchId;
  const CompoEditScreen({super.key, required this.me, required this.matchId});

  @override
  State<CompoEditScreen> createState() => _CompoEditScreenState();
}

class _CompoEditScreenState extends State<CompoEditScreen> {
  Game? _m;
  final Map<String, List<Player>> _squads = {};
  final Map<String, Map<String, int>> _state = {}; // promo → (id → 0 absent, 1 titulaire, 2 remplaçant)
  int _tab = 0;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final doc = await Data.matches.doc(widget.matchId).get();
      if (!doc.exists) throw StateError('Ce match n\'existe plus.');
      final m = Game(doc);
      final home = await Data.playersOfOnce(m.home);
      final away = await Data.playersOfOnce(m.away);
      if (!mounted) return;
      setState(() {
        _m = m;
        for (final (team, squad) in [(m.home, home), (m.away, away)]) {
          squad.sort((a, b) {
            final c = _posRank(a.pos).compareTo(_posRank(b.pos));
            return c != 0 ? c : a.num.compareTo(b.num);
          });
          _squads[team] = squad;
          final xi = m.xiOf(team).toSet();
          final bench = m.benchOf(team).toSet();
          _state[team] = {for (final p in squad) p.id: xi.contains(p.id) ? 1 : (bench.contains(p.id) ? 2 : 0)};
        }
        if (widget.me.promo == m.away && !m.hasCompo(m.away)) _tab = 1;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  int _count(String team, int v) => (_state[team] ?? const {}).values.where((x) => x == v).length;

  void _cycle(String team, String pid) {
    final st = _state[team]!;
    final next = (st[pid]! + 1) % 3;
    if (next == 1 && _count(team, 1) >= maxStarters) {
      // Onze complet : on passe directement au banc.
      st[pid] = 2;
      toast(context, 'Le onze est complet : joueur ajouté aux remplaçants.');
    } else {
      st[pid] = next;
    }
    setState(() {});
  }

  Future<void> _publish(String team) async {
    final m = _m!;
    final st = _state[team]!;
    final squad = _squads[team]!;
    final xi = [for (final p in squad) if (st[p.id] == 1) p.id];
    final bench = [for (final p in squad) if (st[p.id] == 2) p.id];
    if (xi.isEmpty) return toast(context, 'Choisis au moins un titulaire.');
    if (xi.length < maxStarters) {
      final go = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text('Seulement ${xi.length} titulaires'),
          content: const Text('Tu peux publier quand même et compléter plus tard.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Publier')),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    setState(() => _saving = true);
    final names = {for (final p in squad) if (st[p.id] != 0) p.id: p.name};
    final ok = await run(
      context,
      () => Data.saveCompo(m, team, xi, bench, names, widget.me.name),
      done: 'Compo de ${promoLabel(team)} publiée.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      // On relit le match pour savoir quelle compo est déjà publiée.
      final doc = await Data.matches.doc(widget.matchId).get();
      if (mounted && doc.exists) setState(() => _m = Game(doc));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: SafeArea(child: Loading()));
    if (_error != null || _m == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(children: [
            const ScreenHeader(title: 'Compositions', back: true),
            Padding(padding: const EdgeInsets.all(16), child: Text(_error ?? 'Match introuvable.')),
          ]),
        ),
      );
    }
    final m = _m!;
    final team = _tab == 0 ? m.home : m.away;
    final squad = _squads[team] ?? const <Player>[];
    final st = _state[team] ?? const <String, int>{};
    final xiN = _count(team, 1);
    final benchN = _count(team, 2);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          ScreenHeader(title: 'Publier les compos', subtitle: m.title, back: true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PillTabs(
                labels: [
                  '${promoLabel(m.home)}${m.hasCompo(m.home) ? ' ✓' : ''}',
                  '${promoLabel(m.away)}${m.hasCompo(m.away) ? ' ✓' : ''}',
                ],
                index: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: StatCell('$xiN/$maxStarters', 'titulaires')),
                const SizedBox(width: 8),
                Expanded(child: StatCell('$benchN', 'remplaçants')),
              ]),
              const SizedBox(height: 8),
              Text('Touche un joueur : titulaire, puis remplaçant, puis absent.', style: body(12, color: C.muted)),
              const SizedBox(height: 6),
            ]),
          ),
          Expanded(
            child: squad.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('L\'effectif de ${promoLabel(team)} est vide : ajoute les joueurs dans « Effectifs des promos ».',
                        style: body(13, color: C.live)),
                  )
                : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                    for (var i = 0; i < squad.length; i++) ...[
                      if (i == 0 || squad[i].pos != squad[i - 1].pos)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                          child: Text((_posTitles[squad[i].pos] ?? posLabel(squad[i].pos)).toUpperCase(),
                              style: body(11, color: C.muted, weight: FontWeight.w800)),
                        ),
                      _row(team, squad[i], st[squad[i].id] ?? 0),
                    ],
                  ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: FilledButton(
              onPressed: _saving ? null : () => _publish(team),
              child: Text(_saving
                  ? 'PUBLICATION…'
                  : '${m.hasCompo(team) ? 'METTRE À JOUR' : 'PUBLIER'} LA COMPO ${promoLabel(team).toUpperCase()}'),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _row(String team, Player p, int v) {
    final label = const ['Absent', 'Titulaire', 'Remplaçant'][v];
    final bg = [C.card, C.ink, C.gold][v];
    final fg = [C.muted, C.onInk, C.ink][v];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        button: true,
        label: '${p.name}, $label',
        child: Panel(
          radius: 14,
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          onTap: () => _cycle(team, p.id),
          child: Row(children: [
            SizedBox(width: 30, child: Text('${p.num}', style: big(18))),
            Expanded(child: Text(p.name, style: body(14, weight: FontWeight.w700))),
            if (p.status.isNotEmpty) ...[StatusSign(p.status, size: 16), const SizedBox(width: 6)],
            Container(
              width: 96,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: C.line)),
              child: Text(label, textAlign: TextAlign.center, style: body(12, color: fg, weight: FontWeight.w800)),
            ),
          ]),
        ),
      ),
    );
  }
}
