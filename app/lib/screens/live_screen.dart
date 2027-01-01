import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'compo_screen.dart';
import 'saisie_screen.dart';

/// Carte « EN DIRECT » de l'accueil : score et buts, mis à jour instantanément pour tout le monde.
class LiveCard extends StatefulWidget {
  final Game match;
  final VoidCallback? onTap; // responsables : ouvre la saisie en direct
  const LiveCard({super.key, required this.match, this.onTap});

  @override
  State<LiveCard> createState() => _LiveCardState();
}

class _LiveCardState extends State<LiveCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // La minute avance toute seule.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.match;
    final minute = m.liveMinute;
    return Panel(
      dark: true,
      onTap: widget.onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const LiveTag(),
          const SizedBox(width: 8),
          if (minute > 0 && minute <= 120) Text("$minute'", style: big(18, color: C.onInk)),
          const Spacer(),
          if (widget.onTap != null) Text('Saisir', style: body(12, color: C.onInkMuted, weight: FontWeight.w700)),
          if (widget.onTap != null) const Icon(Icons.chevron_right, color: C.onInkMuted),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(promoLabel(m.home), textAlign: TextAlign.center, style: big(24, color: C.onInk))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(color: C.live, borderRadius: BorderRadius.circular(10)),
            child: Text('${m.liveHome} – ${m.liveAway}', style: big(30, color: Colors.white)),
          ),
          Expanded(child: Text(promoLabel(m.away), textAlign: TextAlign.center, style: big(24, color: C.onInk))),
        ]),
        if (m.liveGoals.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final g in m.liveGoals)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(children: [
                const Icon(Icons.sports_soccer, size: 14, color: C.onInkMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${g.min > 0 ? "${g.min}' · " : ''}${g.scorer.isEmpty ? 'But contre son camp' : m.nameOf(g.scorer)} (${promoLabel(g.team)})'
                    '${g.assist.isEmpty ? '' : ' · passe de ${shortName(m.nameOf(g.assist))}'}',
                    style: body(12, color: C.onInk),
                  ),
                ),
              ]),
            ),
        ],
        if (m.liveSubs.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final x in m.liveSubs)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(children: [
                const Icon(Icons.swap_horiz, size: 14, color: C.onInkMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${x.min > 0 ? "${x.min}' · " : ''}${shortName(m.nameOf(x.inn))} remplace ${shortName(m.nameOf(x.out))} (${promoLabel(x.team)})',
                    style: body(12, color: C.onInkMuted),
                  ),
                ),
              ]),
            ),
        ],
        if (m.field.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(m.field, style: body(11, color: C.onInkMuted)),
        ],
      ]),
    );
  }
}

/// Pastille rouge « EN DIRECT » qui clignote doucement.
class LiveTag extends StatefulWidget {
  const LiveTag({super.key});
  @override
  State<LiveTag> createState() => _LiveTagState();
}

class _LiveTagState extends State<LiveTag> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: C.live, borderRadius: BorderRadius.circular(6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        FadeTransition(
          opacity: Tween(begin: 0.3, end: 1.0).animate(_c),
          child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
        ),
        const SizedBox(width: 5),
        Text('EN DIRECT', style: body(11, color: Colors.white, weight: FontWeight.w800)),
      ]),
    );
  }
}

/// Responsables : saisie pendant le match (coup d'envoi, buts, fin du match).
class LiveControlScreen extends StatefulWidget {
  final UserProfile me;
  final String matchId;
  const LiveControlScreen({super.key, required this.me, required this.matchId});

  @override
  State<LiveControlScreen> createState() => _LiveControlScreenState();
}

class _LiveControlScreenState extends State<LiveControlScreen> {
  final Map<String, List<Player>> _squads = {};
  bool _busy = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<List<Player>> _squad(String promo) async => _squads[promo] ??= await Data.playersOfOnce(promo);

  Future<void> _run(Future<void> Function() f) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addGoal(Game m, String team) async {
    List<Player> squad;
    try {
      squad = await _squad(team);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
      return;
    }
    if (!mounted) return;
    String scorer = '';
    String assist = '';
    final minute = TextEditingController(text: m.liveMinute > 0 ? '${m.liveMinute}' : '');
    final goal = await showModalBottomSheet<Goal>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('BUT ${promoLabel(team).toUpperCase()}', style: big(26)),
            const SizedBox(height: 4),
            Text('Tu peux laisser le buteur vide et le corriger à la fin du match.', style: body(12, color: C.muted)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: scorer,
              decoration: const InputDecoration(labelText: 'Buteur'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Inconnu / contre son camp')),
                for (final p in squad) DropdownMenuItem(value: p.id, child: Text('${p.num} · ${p.name}')),
              ],
              onChanged: (v) => set(() => scorer = v ?? ''),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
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
              decoration: const InputDecoration(labelText: 'Minute'),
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
              child: const Text('VALIDER LE BUT'),
            ),
          ]),
        ),
      ),
    );
    if (goal == null) return;
    final byId = {for (final p in squad) p.id: p.name};
    await _run(() => Data.editLiveGoals(m.id, add: goal, names: {
          if (goal.scorer.isNotEmpty) goal.scorer: byId[goal.scorer] ?? '',
          if (goal.assist.isNotEmpty) goal.assist: byId[goal.assist] ?? '',
        }));
  }

  Future<void> _addSub(Game m, String team) async {
    List<Player> squad;
    try {
      squad = await _squad(team);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
      return;
    }
    if (!mounted) return;
    final byId = {for (final p in squad) p.id: p};
    // Avec une compo : sortants = joueurs sur le terrain, entrants = banc pas encore entré. Sans compo : tout l'effectif.
    final pitch = m.onPitch(team);
    final entered = m.liveSubs.where((x) => x.team == team).map((x) => x.inn).toSet();
    final outs = m.hasCompo(team) ? [for (final id in pitch) if (byId[id] != null) byId[id]!] : squad;
    final ins = m.hasCompo(team)
        ? [for (final id in m.benchOf(team)) if (byId[id] != null && !entered.contains(id) && !pitch.contains(id)) byId[id]!]
        : squad;
    String out = '';
    String inn = '';
    final minute = TextEditingController(text: m.liveMinute > 0 ? '${m.liveMinute}' : '');
    final sub = await showModalBottomSheet<Sub>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('REMPLACEMENT ${promoLabel(team).toUpperCase()}', style: big(24)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: out.isEmpty ? null : out,
              decoration: const InputDecoration(labelText: 'Joueur qui sort'),
              items: [for (final p in outs) DropdownMenuItem(value: p.id, child: Text('${p.num} · ${p.name}'))],
              onChanged: (v) => set(() => out = v ?? ''),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: inn.isEmpty ? null : inn,
              decoration: const InputDecoration(labelText: 'Joueur qui entre'),
              items: [for (final p in ins) DropdownMenuItem(value: p.id, child: Text('${p.num} · ${p.name}'))],
              onChanged: (v) => set(() => inn = v ?? ''),
            ),
            if (m.hasCompo(team) && ins.isEmpty) ...[
              const SizedBox(height: 6),
              Text('Plus personne sur le banc de la compo publiée.', style: body(12, color: C.live)),
            ],
            const SizedBox(height: 10),
            TextField(controller: minute, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Minute')),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () {
                if (out.isEmpty || inn.isEmpty) {
                  toast(c, 'Choisis le joueur qui sort et celui qui entre.');
                  return;
                }
                if (out == inn) {
                  toast(c, 'Ce sont deux joueurs différents.');
                  return;
                }
                Navigator.pop(c, Sub(team: team, out: out, inn: inn, min: int.tryParse(minute.text.trim()) ?? 0));
              },
              child: const Text('VALIDER LE REMPLACEMENT'),
            ),
          ]),
        ),
      ),
    );
    if (sub == null) return;
    await _run(() => Data.editLiveSubs(m.id, add: sub, names: {
          sub.out: byId[sub.out]?.name ?? '',
          sub.inn: byId[sub.inn]?.name ?? '',
        }));
  }

  Future<bool> _confirm(String title, String text, String ok) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(ok)),
          ],
        ),
      ) ==
      true;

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
            return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              ScreenHeader(title: 'Match en direct', subtitle: m.title, back: true),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _body(m)),
              ),
            ]);
          },
        ),
      ),
    );
  }

  List<Widget> _body(Game m) {
    if (m.validated) {
      return [
        const Panel(child: Text('Ce match est déjà validé. Pour corriger le score, passe par « Saisir le match ».')),
      ];
    }
    if (!m.liveOn) {
      return [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('PRÊT POUR LE COUP D\'ENVOI ?', style: big(22)),
            const SizedBox(height: 6),
            Text(
              'Dès que tu lances le direct, tout le monde voit le score sur l\'accueil. '
              'Ajoute chaque but au moment où il est marqué. Rien ne compte au classement avant la validation, à la fin du match.',
              style: body(13, color: C.muted),
            ),
            if (m.liveGoals.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Les ${m.liveGoals.length} but(s) déjà saisis sont gardés.', style: body(13, color: C.muted)),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: const Text('COUP D\'ENVOI'),
              onPressed: _busy ? null : () => _run(() => Data.startLive(m, widget.me.name)),
            ),
          ]),
        ),
      ];
    }
    return [
      LiveCard(match: m),
      const SizedBox(height: 14),
      Row(children: [
        for (final team in [m.home, m.away]) ...[
          if (team == m.away) const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 64), backgroundColor: C.live, foregroundColor: Colors.white),
              onPressed: _busy ? null : () => _addGoal(m, team),
              child: Text('+ BUT ${promoLabel(team).toUpperCase()}', textAlign: TextAlign.center),
            ),
          ),
        ],
      ]),
      const SizedBox(height: 8),
      Row(children: [
        for (final team in [m.home, m.away]) ...[
          if (team == m.away) const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: Text('CHANGEMENT ${promoLabel(team).toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: _busy ? null : () => _addSub(m, team),
            ),
          ),
        ],
      ]),
      const SizedBox(height: 6),
      TextButton.icon(
        icon: const Icon(Icons.groups_outlined, size: 18),
        label: Text(m.anyCompo ? 'Voir ou corriger les compos' : 'Publier les compos'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => CompoEditScreen(me: widget.me, matchId: m.id)),
        ),
      ),
      if (m.liveSubs.isNotEmpty) ...[
        const SectionTitle('Remplacements'),
        for (var i = 0; i < m.liveSubs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
              radius: 14,
              child: Row(children: [
                Expanded(
                  child: Text(
                    '${m.liveSubs[i].min > 0 ? "${m.liveSubs[i].min}' · " : ''}'
                    '${shortName(m.nameOf(m.liveSubs[i].inn))} ↔ ${shortName(m.nameOf(m.liveSubs[i].out))} (${promoLabel(m.liveSubs[i].team)})',
                    style: body(14, weight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Retirer ce remplacement',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _busy
                      ? null
                      : () async {
                          if (await _confirm('Retirer ce remplacement ?', 'Il disparaît du direct pour tout le monde.', 'Retirer')) {
                            await _run(() => Data.editLiveSubs(m.id, removeAt: i));
                          }
                        },
                ),
              ]),
            ),
          ),
      ],
      if (m.liveGoals.isNotEmpty) ...[
        const SectionTitle('Buts saisis'),
        for (var i = 0; i < m.liveGoals.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
              radius: 14,
              child: Row(children: [
                Expanded(
                  child: Text(
                    '${m.liveGoals[i].min > 0 ? "${m.liveGoals[i].min}' · " : ''}'
                    '${m.liveGoals[i].scorer.isEmpty ? 'Buteur inconnu' : m.nameOf(m.liveGoals[i].scorer)} (${promoLabel(m.liveGoals[i].team)})',
                    style: body(14, weight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Retirer ce but',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _busy
                      ? null
                      : () async {
                          if (await _confirm('Retirer ce but ?', 'Le score sera mis à jour pour tout le monde.', 'Retirer')) {
                            await _run(() => Data.editLiveGoals(m.id, removeAt: i));
                          }
                        },
                ),
              ]),
            ),
          ),
      ],
      const SizedBox(height: 18),
      FilledButton.icon(
        icon: const Icon(Icons.flag_outlined),
        label: const Text('FIN DU MATCH'),
        onPressed: _busy
            ? null
            : () async {
                if (!await _confirm(
                  'Fin du match ?',
                  'Tu vas compléter la feuille de match : les buts, les titulaires et les remplaçants entrés sont déjà remplis. Vérifie, ajoute les cartons, puis valide. '
                      'Le direct reste affiché jusqu\'à la validation.',
                  'Continuer',
                )) {
                  return;
                }
                if (!mounted) return;
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(builder: (_) => SaisieScreen(me: widget.me, matchId: m.id)),
                );
              },
      ),
      const SizedBox(height: 6),
      TextButton(
        onPressed: _busy
            ? null
            : () async {
                if (await _confirm(
                  'Arrêter le direct ?',
                  'Le score disparaît de l\'accueil, sans rien valider (match annulé, erreur…). Les buts saisis sont gardés.',
                  'Arrêter',
                )) {
                  await _run(() => Data.stopLive(m, widget.me.name));
                }
              },
        child: const Text('Arrêter le direct sans valider'),
      ),
    ];
  }
}
