import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';

/// Fantasy : mon équipe de 5 (capitaine x2) et le classement des meilleurs pointeurs.
class FantasyScreen extends StatefulWidget {
  final UserProfile me;
  const FantasyScreen({super.key, required this.me});

  @override
  State<FantasyScreen> createState() => _FantasyScreenState();
}

class _FantasyScreenState extends State<FantasyScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: seasonRef.snapshots(),
      builder: (context, seasonSnap) {
        final season = seasonSnap.hasData ? SeasonStats(seasonSnap.data!) : null;
        return StreamBuilder(
          stream: Data.fantasy(Data.uid).snapshots(),
          builder: (context, teamSnap) {
            final team = teamSnap.data?.data();
            return StreamBuilder(
              stream: fantasyConfigRef.snapshots(),
              builder: (context, cfgSnap) {
                final cfg = cfgSnap.data?.data() ?? <String, dynamic>{};
                final locked = cfg['locked'] == true;
                final nextLock = asDate(cfg['nextLock']);
                final total = asInt(team?['total']);
                final rank = asInt(team?['rank']);
                return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                  ScreenHeader(
                    title: 'Fantasy',
                    subtitle: team == null ? 'Compose ton équipe' : asStr(team['teamName']),
                    actions: [
                      if (team != null)
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text('$total pts', style: big(28)),
                          if (rank > 0) Text('${rank}e', style: body(12, color: C.muted)),
                        ]),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      PillTabs(
                        labels: const ['Mon équipe', 'Classement fantasy'],
                        index: _tab,
                        onChanged: (i) => setState(() => _tab = i),
                      ),
                      const SizedBox(height: 12),
                      if (season == null)
                        const Loading()
                      else if (_tab == 0)
                        ..._myTeam(context, season, team, locked, nextLock)
                      else
                        _Ranking(round: season.round),
                    ]),
                  ),
                ]);
              },
            );
          },
        );
      },
    );
  }

  String _lockLabel(bool locked, DateTime? nextLock) {
    if (locked) return 'verrouillé jusqu\'à lundi';
    if (nextLock == null) return 'modifiable';
    return 'jusqu\'au ${dayLabel(nextLock)} ${hhmm(nextLock)}';
  }

  List<Widget> _myTeam(BuildContext context, SeasonStats season, Map<String, dynamic>? team, bool locked, DateTime? nextLock) {
    void openBuilder() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TeamBuilderScreen(me: widget.me, season: season, team: team, locked: locked)));

    if (team == null) {
      return [
        Panel(
          dark: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('TON ÉQUIPE DE RÊVE', style: big(26, color: C.onInk)),
            const SizedBox(height: 8),
            Text(
                'Choisis 1 gardien et 4 joueurs du campus avec un budget de ${fantasyBudget.toInt()}, 2 joueurs par promo au plus. '
                'Ils marquent des points selon leurs vrais matchs.',
                style: body(14, color: C.onInkMuted)),
            const SizedBox(height: 14),
            if (season.round < fantasyOpensAfterRound) ...[
              // Pas encore ouvert : les prix sortent après la première journée.
              Opacity(
                opacity: .35,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    disabledBackgroundColor: C.bg,
                    disabledForegroundColor: C.ink,
                  ),
                  onPressed: null,
                  child: const Text('CRÉER MON ÉQUIPE'),
                ),
              ),
              const SizedBox(height: 8),
              Text('Disponible dès la deuxième journée', textAlign: TextAlign.center, style: body(13, color: C.onInkMuted, weight: FontWeight.w700)),
            ] else
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: C.bg, foregroundColor: C.ink),
                onPressed: locked ? null : openBuilder,
                child: Text(locked ? 'ÉQUIPES VERROUILLÉES JUSQU\'À LUNDI' : 'CRÉER MON ÉQUIPE'),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        const _Scoring(),
      ];
    }

    final ids = asList(team['players']).map((e) => '$e').toList();
    final captain = asStr(team['captain']);
    final picked = ids.map((id) => season.players[id]).whereType<Player>().toList();
    final spent = picked.fold<double>(0, (a, p) => a + p.price);
    final gk = picked.where((p) => p.pos == 'GB').toList();
    const order = {'ATT': 0, 'MIL': 1, 'DEF': 2, 'GB': 3};
    final field = picked.where((p) => p.pos != 'GB').toList()..sort((a, b) => (order[a.pos] ?? 9).compareTo(order[b.pos] ?? 9));

    Widget slot(Player p) {
      final isCap = p.id == captain;
      final pts = isCap ? p.fpts * 2 : p.fpts;
      return Semantics(
        button: !locked,
        label: '${p.name}, ${promoLabel(p.promo)}, $pts points${isCap ? ', capitaine' : ''}',
        child: GestureDetector(
          onTap: locked || isCap ? null : () => run(context, () => Data.setCaptain(p.id), done: '${p.name} est ton capitaine.'),
          child: SizedBox(
            width: 100,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(clipBehavior: Clip.none, children: [
                Jersey(promo: p.promo),
                if (isCap)
                  Positioned(
                    right: -6,
                    top: -4,
                    child: Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: C.live, shape: BoxShape.circle),
                      child: Text('C', style: body(12, color: Colors.white, weight: FontWeight.w800)),
                    ),
                  ),
                if (p.status.isNotEmpty) Positioned(left: -6, top: -4, child: StatusSign(p.status, size: 22)),
              ]),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(6)),
                child: Text(shortName(p.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: body(11, weight: FontWeight.w700)),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: C.ink,
                  border: Border.all(color: C.inkBorder),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('$pts pts', style: body(11, color: C.onInk, weight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      );
    }

    final rows = <List<Player>>[
      field.take(2).toList(),
      field.skip(2).take(2).toList(),
      gk,
    ];

    return [
      Row(children: [
        Expanded(child: StatCell(fmtPrice(spent), 'budget utilisé / ${fantasyBudget.toInt()}')),
        const SizedBox(width: 8),
        Expanded(child: StatCell('${asInt(team['last'])}', 'pts dernière journée')),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              FittedBox(child: Text(locked ? 'VERROUILLÉE' : 'MODIFIABLE', style: big(18, color: C.onInk))),
              const SizedBox(height: 2),
              Text(_lockLabel(locked, nextLock), textAlign: TextAlign.center, style: body(11, color: C.onInkMuted)),
            ]),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      Container(
        height: 380,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: C.ink, width: 3),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A1814), Color(0xFF121212), Color(0xFF1A1814), Color(0xFF121212)],
            stops: [0, .5, .5, 1],
            tileMode: TileMode.repeated,
          ),
        ),
        child: Stack(children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: C.onInk.withValues(alpha: .3), width: 2),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.onInk.withValues(alpha: .3), width: 2)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (final r in rows)
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (final p in r) slot(p)]),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          locked
              ? 'Les équipes sont verrouillées pendant les matchs de la semaine. Tu pourras changer lundi.'
              : 'Touche un joueur pour en faire ton capitaine : ses points comptent double.',
          style: body(12, color: C.muted),
        ),
      ),
      if (picked.length < ids.length) ...[
        const SizedBox(height: 8),
        Text('Un de tes joueurs n\'est plus dans un effectif : remplace-le.', style: body(13, color: C.live, weight: FontWeight.w700)),
      ],
      const SizedBox(height: 12),
      OutlinedButton(onPressed: locked ? null : openBuilder, child: const Text('Modifier mon équipe')),
      const SizedBox(height: 12),
      const _Scoring(),
    ];
  }
}

class _Scoring extends StatelessWidget {
  const _Scoring();
  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('COMMENT ON MARQUE DES POINTS', style: big(18)),
        const SizedBox(height: 8),
        for (final r in scoringRules)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(child: Text(r[0], style: body(13))),
              Text(r[1], style: body(13, weight: FontWeight.w800)),
            ]),
          ),
        const SizedBox(height: 4),
        Text('Le capitaine marque double.', style: body(13, weight: FontWeight.w700)),
      ]),
    );
  }
}

class _Ranking extends StatelessWidget {
  final int round;
  const _Ranking({required this.round});

  @override
  Widget build(BuildContext context) {
    if (round < fantasyRankingAfterRound) return const Empty('Le classement apparaîtra après la deuxième journée.');
    return StreamBuilder(
      stream: fantasyRankingRef.snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const Loading();
        final d = snap.data!.data() ?? <String, dynamic>{};
        final rows = asList(d['rows']).map((e) => asMap(e)).toList();
        final best = asMap(d['best']);
        if (rows.isEmpty) return const Empty('Le classement apparaîtra après la première journée.');
        final me = Data.uid;
        TextStyle h = body(11, color: C.onInk, weight: FontWeight.w700);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (best.isNotEmpty)
            Panel(
              dark: true,
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Kicker('Meilleur pointeur · ${asStr(d['lastLabel'])}', color: C.onInkMuted),
                    Text(asStr(best['team']).toUpperCase(), style: big(22, color: C.onInk)),
                    Text('${asStr(best['owner'])} · ${promoLabel(asStr(best['promo']))}', style: body(12, color: C.onInkMuted)),
                  ]),
                ),
                Column(children: [
                  Text('${asInt(best['last'])}', style: big(34, color: C.onInk, height: 1)),
                  Text('pts', style: body(11, color: C.onInkMuted)),
                ]),
              ]),
            ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              color: C.card,
              child: Column(children: [
                Container(
                  color: C.ink,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(children: [
                    SizedBox(width: 34, child: Text('#', style: h)),
                    Expanded(child: Text('Équipe', style: h)),
                    SizedBox(width: 48, child: Text('Journée', textAlign: TextAlign.center, style: h)),
                    SizedBox(width: 50, child: Text('Total', textAlign: TextAlign.right, style: h)),
                  ]),
                ),
                for (final r in rows)
                  Container(
                    color: asStr(r['uid']) == me ? C.ink : null,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(children: [
                      SizedBox(width: 34, child: Text('${asInt(r['rank'])}', style: big(18, color: asStr(r['uid']) == me ? C.onInk : C.ink))),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(asStr(r['team']),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: body(14, color: asStr(r['uid']) == me ? C.onInk : C.ink, weight: FontWeight.w700)),
                          Text('${asStr(r['owner'])} · ${promoLabel(asStr(r['promo']))}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: body(11, color: asStr(r['uid']) == me ? C.onInkMuted : C.muted)),
                        ]),
                      ),
                      SizedBox(
                        width: 48,
                        child: Text('${asInt(r['last'])}',
                            textAlign: TextAlign.center, style: body(14, color: asStr(r['uid']) == me ? C.onInk : C.ink)),
                      ),
                      SizedBox(
                        width: 50,
                        child: Text('${asInt(r['total'])}',
                            textAlign: TextAlign.right, style: big(18, color: asStr(r['uid']) == me ? C.onInk : C.ink)),
                      ),
                    ]),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('Classement général de la saison, mis à jour après chaque match validé.', style: body(12, color: C.muted)),
          ),
        ]);
      },
    );
  }
}

/// Choisir ses 5 joueurs, son capitaine et le nom de son équipe.
class TeamBuilderScreen extends StatefulWidget {
  final UserProfile me;
  final SeasonStats season;
  final Map<String, dynamic>? team;
  final bool locked;
  const TeamBuilderScreen({super.key, required this.me, required this.season, required this.team, required this.locked});

  @override
  State<TeamBuilderScreen> createState() => _TeamBuilderScreenState();
}

class _TeamBuilderScreenState extends State<TeamBuilderScreen> {
  late final TextEditingController _name;
  late List<String> _picked;
  late String _captain;
  String _filter = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: asStr(widget.team?['teamName']));
    _picked = asList(widget.team?['players']).map((e) => '$e').where(widget.season.players.containsKey).toList();
    _captain = asStr(widget.team?['captain']);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  List<Player> get _team => _picked.map((id) => widget.season.players[id]).whereType<Player>().toList();
  double get _spent => _team.fold<double>(0, (a, p) => a + p.price);

  /// Pourquoi ce joueur ne peut pas être ajouté (null s'il peut l'être).
  String? _blocker(Player p) {
    final team = _team;
    if (team.length >= fantasyTeamSize) return 'Équipe complète';
    final gk = team.where((x) => x.pos == 'GB').length;
    if (p.pos == 'GB' && gk >= 1) return 'Déjà un gardien';
    if (p.pos != 'GB' && team.length - gk >= 4) return '4 joueurs de champ au plus';
    if (team.where((x) => x.promo == p.promo).length >= fantasyMaxPerPromo) return '2 joueurs de ${promoLabel(p.promo)} au plus';
    if (_spent + p.price > fantasyBudget + 0.001) return 'Budget dépassé';
    return null;
  }

  void _toggle(Player p) {
    setState(() {
      if (_picked.contains(p.id)) {
        _picked.remove(p.id);
        if (_captain == p.id) _captain = '';
      } else {
        final why = _blocker(p);
        if (why != null) {
          toast(context, why);
          return;
        }
        _picked.add(p.id);
      }
    });
  }

  Future<void> _save() async {
    final team = _team;
    if (_name.text.trim().isEmpty) return toast(context, 'Donne un nom à ton équipe.');
    if (team.length != fantasyTeamSize || team.where((p) => p.pos == 'GB').length != 1) {
      return toast(context, 'Il faut 1 gardien et 4 joueurs de champ.');
    }
    final captain = _picked.contains(_captain) ? _captain : _picked.first;
    setState(() => _saving = true);
    final ok = await run(
      context,
      () => Data.saveFantasy(teamName: _name.text, players: _picked, captain: captain, me: widget.me),
      done: 'Équipe enregistrée.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.season.players.values.where((p) => p.active && (_filter.isEmpty || p.pos == _filter)).toList()
      ..sort((a, b) {
        final c = b.price.compareTo(a.price);
        return c != 0 ? c : a.name.compareTo(b.name);
      });
    final team = _team;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenHeader(title: 'Mon équipe', subtitle: '1 gardien + 4 joueurs de champ', back: true),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
              TextField(
                controller: _name,
                maxLength: 30,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nom de ton équipe', counterText: ''),
              ),
              const SizedBox(height: 12),
              Panel(
                dark: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text('${team.length} / $fantasyTeamSize JOUEURS', style: big(18, color: C.onInk))),
                    Text('${fmtPrice(_spent)} / ${fantasyBudget.toInt()}', style: big(18, color: C.onInk)),
                  ]),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (_spent / fantasyBudget).clamp(0.0, 1.0).toDouble(),
                    minHeight: 6,
                    color: C.bg,
                    backgroundColor: C.inkBorder,
                  ),
                  if (team.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Touche un joueur pour le choisir comme capitaine (points x2) :', style: body(12, color: C.onInkMuted)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final p in team)
                        ChoiceChip(
                          label: Text('${shortName(p.name)}${p.id == _captain ? ' (C)' : ''}'),
                          selected: p.id == _captain,
                          onSelected: (_) => setState(() => _captain = p.id),
                          selectedColor: C.live,
                          labelStyle: body(12, color: p.id == _captain ? Colors.white : C.ink, weight: FontWeight.w700),
                          backgroundColor: C.bg,
                          showCheckmark: false,
                        ),
                    ]),
                  ],
                ]),
              ),
              const SizedBox(height: 12),
              PillTabs(
                labels: const ['Tous', 'GB', 'DEF', 'MIL', 'ATT'],
                index: ['', 'GB', 'DEF', 'MIL', 'ATT'].indexOf(_filter),
                onChanged: (i) => setState(() => _filter = ['', 'GB', 'DEF', 'MIL', 'ATT'][i]),
              ),
              const SizedBox(height: 10),
              if (all.isEmpty) const Empty('Aucun joueur dans les effectifs pour l\'instant.'),
              for (final p in all)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    radius: 14,
                    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                    outlined: _picked.contains(p.id),
                    onTap: () => _toggle(p),
                    child: Row(children: [
                      Jersey(promo: p.promo, size: 40),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Flexible(child: Text(p.name, style: body(14, weight: FontWeight.w700))),
                            if (p.status.isNotEmpty) ...[const SizedBox(width: 6), StatusSign(p.status, size: 16)],
                          ]),
                          Text(
                              '${promoLabel(p.promo)} · ${posLabel(p.pos)} · ${p.fpts} pts'
                              '${p.status.isNotEmpty ? ' · ${playerStatusLabels[p.status]}${p.statusNote.isNotEmpty ? ' (${p.statusNote})' : ''}' : ''}',
                              style: body(12, color: p.status == 'blesse' ? const Color(0xFFB3261E) : C.muted)),
                        ]),
                      ),
                      Text(fmtPrice(p.price), style: big(18)),
                      const SizedBox(width: 6),
                      Icon(_picked.contains(p.id) ? Icons.check_circle : Icons.add_circle_outline,
                          color: _picked.contains(p.id) ? C.ink : C.muted),
                    ]),
                  ),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: FilledButton(
              onPressed: _saving || widget.locked ? null : _save,
              child: Text(widget.locked ? 'ÉQUIPES VERROUILLÉES' : 'ENREGISTRER MON ÉQUIPE'),
            ),
          ),
        ]),
      ),
    );
  }
}
