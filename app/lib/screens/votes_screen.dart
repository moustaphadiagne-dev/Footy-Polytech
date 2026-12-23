import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';

/// Vote de l'homme du match (20:00 – 23:55 le jour du match) et du joueur de la semaine (jusqu'au dimanche 23:59).
class VotesScreen extends StatelessWidget {
  final UserProfile me;
  const VotesScreen({super.key, required this.me});

  @override
  Widget build(BuildContext context) {
    final wid = weekId(nowSn());
    return StreamBuilder<List<Game>>(
      stream: Data.matchesOn(nowSn()),
      builder: (context, snap) => StreamBuilder<List<Game>>(
      stream: Data.pastMatches(limit: 6),
      builder: (context, pastSnap) {
        final now = nowSn();
        final today = snap.data ?? const <Game>[];
        final lastClosed = (pastSnap.data ?? const <Game>[])
            .where((m) => m.validated && m.votesClosed && !sameDay(m.kickoff, now))
            .toList();
        return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          const ScreenHeader(title: 'Votes', subtitle: 'Résultats provisoires en direct'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!snap.hasData) const Loading(),
              if (snap.hasData && today.isEmpty) ...[
                Panel(
                  dark: true,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Kicker('Homme du match', color: C.onInk),
                    const SizedBox(height: 8),
                    Text('Pas de match aujourd\'hui. Le vote s\'ouvre à 20:00 le soir de chaque rencontre.',
                        style: body(14, color: C.onInkMuted)),
                  ]),
                ),
                if (lastClosed.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _LastWinner(m: lastClosed.first),
                ],
              ],
              for (final m in today) ...[
                _MotmCard(key: ValueKey(m.id), m: m),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 4),
              StreamBuilder(
                stream: Data.week(wid).snapshots(),
                builder: (context, w) => _WeekCard(wid: wid, doc: w.data),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  'Une seule rencontre dans la semaine ? Pas de vote du joueur de la semaine : l\'homme du match est aussi le joueur de la semaine.',
                  style: body(12, color: C.muted),
                ),
              ),
            ]),
          ),
        ]);
      },
    ),
    );
  }
}

class _Candidate {
  final String pid, name, detail;
  final int votes;
  _Candidate(this.pid, this.name, this.detail, this.votes);
}

/// Liste de candidats avec barres de pourcentage, choix et validation.
class _Ballot extends StatefulWidget {
  final List<_Candidate> candidates;
  final bool dark;
  final bool open;
  final Future<bool> Function() hasVoted;
  final Future<void> Function(String pid) vote;
  const _Ballot({required this.candidates, required this.dark, required this.open, required this.hasVoted, required this.vote});

  @override
  State<_Ballot> createState() => _BallotState();
}

class _BallotState extends State<_Ballot> {
  String? _picked;
  bool _voted = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.hasVoted().then((v) {
      if (mounted && v) setState(() => _voted = true);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.candidates.fold<int>(0, (a, c) => a + c.votes);
    final sorted = [...widget.candidates]..sort((a, b) => b.votes.compareTo(a.votes));
    final fg = widget.dark ? C.onInk : C.ink;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final c in sorted) ...[
        _row(c, total, fg),
        const SizedBox(height: 8),
      ],
      if (widget.open)
        SizedBox(
          height: 48,
          child: FilledButton(
            style: widget.dark
                ? FilledButton.styleFrom(backgroundColor: C.bg, foregroundColor: C.ink, disabledBackgroundColor: C.onInkMuted)
                : null,
            onPressed: _voted || _picked == null || _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    final ok = await run(context, () => widget.vote(_picked!), done: 'Vote enregistré.');
                    if (mounted) {
                      setState(() {
                        _busy = false;
                        if (ok) _voted = true;
                      });
                    }
                  },
            child: Text(_voted ? 'VOTE ENREGISTRÉ ✓' : (_picked == null ? 'CHOISIS UN JOUEUR' : 'VALIDER MON VOTE')),
          ),
        ),
    ]);
  }

  Widget _row(_Candidate c, int total, Color fg) {
    final pct = total == 0 ? 0 : (c.votes * 100 / total).round();
    final on = _picked == c.pid;
    final dark = widget.dark;
    final bg = dark ? (on ? C.bg : const Color(0xFF1E1B17)) : (on ? C.ink : C.bg);
    final text = dark ? (on ? C.ink : C.onInk) : (on ? C.onInk : C.ink);
    final bar = dark ? (on ? C.ink : C.onInk) : (on ? C.onInk : C.ink);
    final border = dark ? (on ? C.bg : C.inkBorder) : (on ? C.ink : C.line);
    return Semantics(
      button: widget.open && !_voted,
      selected: on,
      label: '${c.name}, $pct pour cent',
      child: GestureDetector(
        onTap: widget.open && !_voted ? () => setState(() => _picked = c.pid) : null,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: bg, border: Border.all(color: border, width: 2), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: c.name, style: body(14, color: text, weight: FontWeight.w700)),
                  if (c.detail.isNotEmpty) TextSpan(text: ' · ${c.detail}', style: body(14, color: text.withValues(alpha: .75))),
                ])),
              ),
              Text('$pct %', style: big(18, color: text)),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: pct / 100,
                minHeight: 6,
                color: bar,
                backgroundColor: const Color(0x597F735F),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _MotmCard extends StatelessWidget {
  final Game m;
  const _MotmCard({super.key, required this.m});

  @override
  Widget build(BuildContext context) {
    String state;
    Color tagBg = C.bg;
    if (!m.validated) {
      state = 'APRÈS LE MATCH';
    } else if (m.votesOpen) {
      state = 'OUVERT · FIN À 23:55';
      tagBg = C.bg;
    } else if (m.votesClosed) {
      state = 'VOTE TERMINÉ';
    } else {
      state = 'OUVRE À 20:00';
    }
    final ids = m.lineup.isNotEmpty ? m.lineup : m.goals.map((g) => g.scorer).where((s) => s.isNotEmpty).toSet().toList();
    final goalsBy = <String, int>{};
    for (final g in m.goals) {
      if (g.scorer.isNotEmpty) goalsBy[g.scorer] = (goalsBy[g.scorer] ?? 0) + 1;
    }
    final candidates = ids.map((pid) {
      final b = goalsBy[pid] ?? 0;
      return _Candidate(pid, m.nameOf(pid), b == 0 ? '' : '$b but${b > 1 ? 's' : ''}', m.tally[pid] ?? 0);
    }).toList();

    return Panel(
      dark: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Kicker('Homme du match', color: C.onInk)),
          Tag(state, bg: tagBg, fg: C.ink),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(promoLabel(m.home).toUpperCase(), style: big(24, color: C.onInk))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(8)),
            child: Text(m.validated ? m.score : hhmm(m.kickoff), style: big(24)),
          ),
          Expanded(child: Text(promoLabel(m.away).toUpperCase(), textAlign: TextAlign.right, style: big(24, color: C.onInk))),
        ]),
        const SizedBox(height: 8),
        Text('Votes ouverts de 20:00 à 23:55 le jour du match · un vote par personne', style: body(12, color: C.onInkMuted)),
        const SizedBox(height: 12),
        if (m.votesClosed && m.hdm.isNotEmpty)
          Text('Homme du match : ${m.nameOf(m.hdm)}', style: big(20, color: C.onInk))
        else if (!m.validated)
          Text('Le vote s\'ouvrira une fois le score saisi par le responsable.', style: body(13, color: C.onInkMuted))
        else if (candidates.isEmpty)
          Text('La feuille de match n\'est pas encore remplie.', style: body(13, color: C.onInkMuted))
        else
          _Ballot(
            candidates: candidates,
            dark: true,
            open: m.votesOpen,
            hasVoted: () => Data.hasVotedMatch(m.id),
            vote: (pid) => Data.voteMatch(m.id, pid),
          ),
      ]),
    );
  }
}

class _LastWinner extends StatelessWidget {
  final Game m;
  const _LastWinner({required this.m});
  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Kicker('Dernier homme du match · ${m.title}'),
            const SizedBox(height: 4),
            Text(m.hdm.isEmpty ? 'Pas de vote' : m.nameOf(m.hdm), style: big(22)),
          ]),
        ),
        if (m.hdm.isNotEmpty && m.totalVotes > 0)
          Text('${((m.tally[m.hdm] ?? 0) * 100 / m.totalVotes).round()} %', style: big(22)),
      ]),
    );
  }
}

class _WeekCard extends StatelessWidget {
  final String wid;
  final DocumentSnapshot<Map<String, dynamic>>? doc;
  const _WeekCard({required this.wid, required this.doc});

  @override
  Widget build(BuildContext context) {
    final d = doc?.data() ?? <String, dynamic>{};
    final candidates = asList(d['candidates']).map((e) => asMap(e)).toList();
    final tally = asMap(d['tally']);
    final closeAt = asDate(d['closeAt']);
    final open = closeAt != null && nowSn().isBefore(closeAt) && candidates.length >= 2;
    Widget content;
    if (d['single'] == true && candidates.isNotEmpty) {
      content = Text('Un seul match cette semaine : ${asStr(candidates.first['name'])}, homme du match, est aussi le joueur de la semaine.',
          style: body(14, color: C.ink2));
    } else if (candidates.length < 2) {
      content = Text('Le vote s\'ouvrira dès qu\'il y aura au moins deux hommes du match cette semaine.',
          style: body(14, color: C.ink2));
    } else {
      content = _Ballot(
        candidates: [
          for (final c in candidates)
            _Candidate(asStr(c['pid']), asStr(c['name']), promoLabel(asStr(c['promo'])), asInt(tally[asStr(c['pid'])])),
        ],
        dark: false,
        open: open,
        hasVoted: () => Data.hasVotedWeek(wid),
        vote: (pid) => Data.voteWeek(wid, pid),
      );
    }
    return Panel(
      outlined: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Kicker('Joueur de la semaine', color: C.ink)),
          Tag(open || closeAt == null ? 'FIN DIM. 23:59' : 'VOTE TERMINÉ'),
        ]),
        const SizedBox(height: 8),
        if (candidates.length >= 2) ...[
          Text('Les candidats sont les hommes du match de la semaine.', style: body(12, color: C.ink2)),
          const SizedBox(height: 10),
        ],
        content,
      ]),
    );
  }
}
