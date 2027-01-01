import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'programmer_screen.dart';

/// Saisir (ou corriger) un match : feuille de match, buts, cartons. Le score se déduit des buts.
class SaisieScreen extends StatefulWidget {
  final UserProfile me;
  final String matchId;
  const SaisieScreen({super.key, required this.me, required this.matchId});

  @override
  State<SaisieScreen> createState() => _SaisieScreenState();
}

class _SaisieScreenState extends State<SaisieScreen> {
  Game? _m;
  List<Player> _homeSquad = [];
  List<Player> _awaySquad = [];
  final List<Goal> _goals = [];
  final List<CardEvent> _cards = [];
  final Set<String> _lineup = {};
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
        _homeSquad = home;
        _awaySquad = away;
        // Fin d'un direct : les buts saisis pendant le match sont repris (buteurs et passeurs cochés).
        final fromLive = m.goals.isEmpty && m.liveGoals.isNotEmpty && !m.validated;
        _goals
          ..clear()
          ..addAll(fromLive ? m.liveGoals : m.goals);
        _cards
          ..clear()
          ..addAll(m.cards);
        _lineup
          ..clear()
          ..addAll(m.lineup);
        // Compos publiées : titulaires et remplaçants entrés en jeu sont pré-cochés.
        if (!m.validated && m.lineup.isEmpty) {
          for (final team in [m.home, m.away]) {
            _lineup.addAll(m.xiOf(team));
          }
          for (final x in m.liveSubs) {
            if (x.inn.isNotEmpty) _lineup.add(x.inn);
          }
        }
        if (fromLive) {
          for (final g in m.liveGoals) {
            if (g.scorer.isNotEmpty) _lineup.add(g.scorer);
            if (g.assist.isNotEmpty) _lineup.add(g.assist);
          }
        }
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

  Map<String, Player> get _byId => {for (final p in [..._homeSquad, ..._awaySquad]) p.id: p};

  String _name(String pid) {
    if (pid.isEmpty) return 'But contre son camp';
    return _byId[pid]?.name ?? _m?.nameOf(pid) ?? 'Joueur';
  }

  List<Player> _squad(String team) => team == _m!.home ? _homeSquad : _awaySquad;

  Future<void> _addGoal() async {
    final m = _m!;
    var team = m.home;
    String scorer = '';
    String assist = '';
    final minute = TextEditingController();
    final result = await showModalBottomSheet<Goal>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final squad = _squad(team);
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('AJOUTER UN BUT', style: big(24)),
            const SizedBox(height: 12),
            PillTabs(
              labels: [promoLabel(m.home), promoLabel(m.away)],
              index: team == m.home ? 0 : 1,
              anton: true,
              onChanged: (i) => set(() {
                team = i == 0 ? m.home : m.away;
                scorer = '';
                assist = '';
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('scorer$team'),
              initialValue: scorer,
              decoration: const InputDecoration(labelText: 'Buteur'),
              items: [
                const DropdownMenuItem(value: '', child: Text('But contre son camp')),
                for (final p in squad) DropdownMenuItem(value: p.id, child: Text('${p.num} · ${p.name}')),
              ],
              onChanged: (v) => set(() => scorer = v ?? ''),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              key: ValueKey('assist$team'),
              initialValue: assist,
              decoration: const InputDecoration(labelText: 'Passeur décisif'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Pas de passe décisive')),
                for (final p in squad) DropdownMenuItem(value: p.id, child: Text('${p.num} · ${p.name}')),
              ],
              onChanged: (v) => set(() => assist = v ?? ''),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: minute,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Minute (facultatif)'),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () {
                if (assist.isNotEmpty && assist == scorer) {
                  toast(c, 'Le buteur ne peut pas être son propre passeur.');
                  return;
                }
                Navigator.pop(c, Goal(team: team, scorer: scorer, assist: assist, min: int.tryParse(minute.text.trim()) ?? 0));
              },
              child: const Text('AJOUTER'),
            ),
          ]),
        );
      }),
    );
    if (result == null) return;
    setState(() {
      _goals.add(result);
      _goals.sort((a, b) => a.min.compareTo(b.min));
      if (result.scorer.isNotEmpty) _lineup.add(result.scorer);
      if (result.assist.isNotEmpty) _lineup.add(result.assist);
    });
  }

  Future<void> _addCard() async {
    final m = _m!;
    var team = m.home;
    String pid = '';
    var color = 'jaune';
    final minute = TextEditingController();
    final result = await showModalBottomSheet<CardEvent>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final squad = _squad(team);
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('AJOUTER UN CARTON', style: big(24)),
            const SizedBox(height: 12),
            PillTabs(
              labels: [promoLabel(m.home), promoLabel(m.away)],
              index: team == m.home ? 0 : 1,
              anton: true,
              onChanged: (i) => set(() {
                team = i == 0 ? m.home : m.away;
                pid = '';
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('card$team'),
              initialValue: pid.isEmpty ? null : pid,
              decoration: const InputDecoration(labelText: 'Joueur'),
              items: [for (final p in squad) DropdownMenuItem(value: p.id, child: Text('${p.num} · ${p.name}'))],
              onChanged: (v) => set(() => pid = v ?? ''),
            ),
            const SizedBox(height: 10),
            PillTabs(
              labels: const ['Jaune', 'Rouge'],
              index: color == 'jaune' ? 0 : 1,
              onChanged: (i) => set(() => color = i == 0 ? 'jaune' : 'rouge'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: minute,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Minute (facultatif)'),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () {
                if (pid.isEmpty) {
                  toast(c, 'Choisis le joueur.');
                  return;
                }
                Navigator.pop(c, CardEvent(pid: pid, team: team, color: color, min: int.tryParse(minute.text.trim()) ?? 0));
              },
              child: const Text('AJOUTER'),
            ),
          ]),
        );
      }),
    );
    if (result == null) return;
    setState(() {
      _cards.add(result);
      _lineup.add(result.pid);
    });
  }

  Future<void> _validate() async {
    final m = _m!;
    if (_lineup.isEmpty) return toast(context, 'Coche dans la feuille de match les joueurs qui ont joué.');
    final names = <String, String>{};
    for (final pid in _lineup) {
      names[pid] = _name(pid);
    }
    // Titulaires (+2 en fantasy) : le onze publié ; sans compo, tous ceux qui ont joué comptent comme titulaires.
    final starters = <String>[];
    for (final team in [m.home, m.away]) {
      final squadIds = _squad(team).map((p) => p.id).toSet();
      final played = _lineup.where(squadIds.contains);
      starters.addAll(m.hasCompo(team) ? played.where(m.xiOf(team).contains) : played);
    }
    setState(() => _saving = true);
    final ok = await run(
      context,
      () => Data.saveResult(
        m: m,
        goals: List.of(_goals),
        cards: List.of(_cards),
        lineup: _lineup.toList(),
        starters: starters,
        names: names,
        byName: widget.me.name,
      ),
      done: m.validated ? 'Correction enregistrée.' : 'Match validé.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: SafeArea(child: Loading()));
    if (_error != null || _m == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(children: [
            const ScreenHeader(title: 'Saisir le match', back: true),
            Empty(_error ?? 'Match introuvable.'),
          ]),
        ),
      );
    }
    final m = _m!;
    final h = _goals.where((g) => g.team == m.home).length;
    final a = _goals.where((g) => g.team == m.away).length;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          ScreenHeader(
            title: m.validated ? 'Corriger le match' : 'Saisir le match',
            subtitle: 'Journée ${m.round} · ${dateTimeLabel(m.kickoff)}',
            back: true,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Panel(
                dark: true,
                child: Row(children: [
                  Expanded(child: Text(promoLabel(m.home).toUpperCase(), textAlign: TextAlign.center, style: big(22, color: C.onInk))),
                  Text('$h – $a', style: big(44, color: C.onInk)),
                  Expanded(child: Text(promoLabel(m.away).toUpperCase(), textAlign: TextAlign.center, style: big(22, color: C.onInk))),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                child: Text('Le score se calcule tout seul à partir des buts ajoutés ci-dessous.', style: body(12, color: C.muted)),
              ),
              if (!m.validated && m.kickoff.isAfter(nowSn())) ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(builder: (_) => ProgrammerScreen(me: widget.me, match: m))),
                  child: const Text('Modifier la date ou le terrain'),
                ),
              ],
              const SectionTitle('Buts'),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (_goals.isEmpty) Text('Aucun but pour l\'instant.', style: body(13, color: C.muted)),
                  for (var i = 0; i < _goals.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                      decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        SizedBox(width: 38, child: Text(_goals[i].min > 0 ? '${_goals[i].min}\'' : '—', style: big(16))),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(_name(_goals[i].scorer), style: body(14, weight: FontWeight.w700)),
                            Text(_goals[i].assist.isEmpty ? 'Sans passe décisive' : 'Passe : ${_name(_goals[i].assist)}',
                                style: body(12, color: C.muted)),
                          ]),
                        ),
                        Text(promoLabel(_goals[i].team), style: body(12, weight: FontWeight.w800)),
                        IconButton(
                          tooltip: 'Supprimer ce but',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _goals.removeAt(i)),
                        ),
                      ]),
                    ),
                  OutlinedButton(onPressed: _addGoal, child: const Text('+ Ajouter un but')),
                ]),
              ),
              const SectionTitle('Cartons'),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (_cards.isEmpty) Text('Aucun carton.', style: body(13, color: C.muted)),
                  for (var i = 0; i < _cards.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                      decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        Container(
                          width: 14,
                          height: 20,
                          decoration: BoxDecoration(
                            color: _cards[i].color == 'rouge' ? const Color(0xFFB91C1C) : C.gold,
                            border: Border.all(color: C.ink),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${_name(_cards[i].pid)} · ${promoLabel(_cards[i].team)}${_cards[i].min > 0 ? ' · ${_cards[i].min}\'' : ''}',
                            style: body(14, weight: FontWeight.w700),
                          ),
                        ),
                        Text(_cards[i].color.toUpperCase(), style: body(12, weight: FontWeight.w800)),
                        IconButton(
                          tooltip: 'Supprimer ce carton',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _cards.removeAt(i)),
                        ),
                      ]),
                    ),
                  OutlinedButton(onPressed: _addCard, child: const Text('+ Ajouter un carton')),
                ]),
              ),
              const SectionTitle('Feuille de match'),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(m.anyCompo
                        ? 'Coche tous les joueurs qui ont joué. Les titulaires de la compo marquent 2 points fantasy, les remplaçants entrés en jeu 1 point.'
                        : 'Coche tous les joueurs qui ont joué : sans compo publiée, ils comptent comme titulaires (2 points fantasy).',
                    style: body(12, color: C.muted)),
              ),
              for (final team in [m.home, m.away]) ...[
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(promoLabel(team).toUpperCase(), style: big(18)),
                    const SizedBox(height: 8),
                    if (_squad(team).isEmpty)
                      Text('L\'effectif de ${promoLabel(team)} est vide : ajoute les joueurs dans « Effectifs des promos ».',
                          style: body(13, color: C.live)),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final p in _squad(team))
                        FilterChip(
                          label: Text('${p.num} · ${shortName(p.name)}'),
                          selected: _lineup.contains(p.id),
                          onSelected: (on) => setState(() => on ? _lineup.add(p.id) : _lineup.remove(p.id)),
                          selectedColor: C.ink,
                          checkmarkColor: C.onInk,
                          labelStyle: body(12, color: _lineup.contains(p.id) ? C.onInk : C.ink, weight: FontWeight.w700),
                          backgroundColor: C.bg,
                        ),
                    ]),
                  ]),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 6),
              FilledButton(
                onPressed: _saving ? null : _validate,
                child: Text(m.validated ? 'ENREGISTRER LA CORRECTION' : 'VALIDER LE MATCH'),
              ),
              const SizedBox(height: 8),
              Text(
                'Après validation : classement, buteurs, statistiques et points fantasy sont recalculés au prochain passage du robot '
                '(30 min au plus). Les votes pour l\'homme du match s\'ouvrent à 20:00. Chaque modification est enregistrée dans l\'historique.',
                style: body(12, color: C.muted),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
