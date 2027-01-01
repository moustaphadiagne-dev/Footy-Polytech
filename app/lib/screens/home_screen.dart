import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'admin_screen.dart';
import 'compo_screen.dart';
import 'live_screen.dart';
import 'ma_promo_screen.dart';
import 'match_poll.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  final UserProfile me;
  const HomeScreen({super.key, required this.me});

  void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: seasonRef.snapshots(),
      builder: (context, seasonSnap) {
        final season = seasonSnap.hasData ? SeasonStats(seasonSnap.data!) : null;
        return StreamBuilder<List<Game>>(
          stream: Data.upcomingMatches(limit: 6),
          builder: (context, upSnap) => StreamBuilder<List<Game>>(
          stream: Data.pastMatches(limit: 10),
          builder: (context, pastSnap) {
            final past = pastSnap.data ?? const <Game>[];
            // Matchs en direct (commencés il y a peu ou pas encore validés).
            final liveIds = <String>{};
            final live = <Game>[
              for (final m in [...(upSnap.data ?? const <Game>[]), ...past])
                if (m.isLive && liveIds.add(m.id)) m,
            ];
            final upcoming = (upSnap.data ?? const <Game>[]).where((m) => !m.validated && !m.isLive).toList();
            final matches = [...past, ...upcoming];
            final results = past.where((m) => m.validated).take(3).toList();
            return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              ScreenHeader(
                title: 'Footy Polytech',
                subtitle: season == null || season.round == 0 ? 'Interclasses' : 'Interclasses · journée ${season.round}',
                actions: [
                  if (me.hasPromoTeam)
                    Semantics(
                      button: true,
                      label: 'Ma promo, ${promoLabel(me.promo)}',
                      child: GestureDetector(
                        onTap: () => _open(context, MaPromoScreen(promo: me.promo)),
                        child: PromoShield(promo: me.promo, width: 44),
                      ),
                    ),
                  const SizedBox(width: 8),
                  RoundIconButton(
                    icon: Icons.settings_outlined,
                    label: 'Réglages',
                    onTap: () => _open(context, SettingsScreen(me: me)),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (me.isStaff) ...[
                    _staffBanner(context, matches),
                    const SizedBox(height: 14),
                  ],
                  _playerOfWeek(season),
                  const SizedBox(height: 14),
                  _promoOfWeek(season),
                  if (me.hasPromoTeam) ...[
                    const SizedBox(height: 14),
                    _myPromo(context, season),
                  ],
                  for (final m in live) ...[
                    const SectionTitle('En direct'),
                    LiveCard(
                      match: m,
                      onTap: me.isStaff ? () => _open(context, LiveControlScreen(me: me, matchId: m.id)) : null,
                    ),
                    if (m.anyCompo)
                      TextButton.icon(
                        icon: const Icon(Icons.groups_outlined, size: 18),
                        label: const Text('Voir les compos'),
                        onPressed: () => _open(context, CompoViewScreen(matchId: m.id, firstTeam: me.promo)),
                      ),
                    const SizedBox(height: 10),
                    CommentsPreview(match: m, me: me),
                  ],
                  const SectionTitle('Prochain match'),
                  if (upcoming.isEmpty)
                    const Panel(child: Text('Aucun match programmé pour le moment.'))
                  else ...[
                    _nextMatch(upcoming.first),
                    if (upcoming.first.anyCompo) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.groups_outlined),
                        label: const Text('VOIR LES COMPOS'),
                        onPressed: () => _open(context, CompoViewScreen(matchId: upcoming.first.id, firstTeam: me.promo)),
                      ),
                    ],
                    // Responsables : les compos se publient dans les 48 h qui précèdent le match.
                    if (me.isStaff && nowSn().isAfter(upcoming.first.kickoff.subtract(const Duration(hours: 48)))) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.edit_note),
                        label: Text(upcoming.first.anyCompo ? 'CORRIGER LES COMPOS' : 'PUBLIER LES COMPOS'),
                        onPressed: () => _open(context, CompoEditScreen(me: me, matchId: upcoming.first.id)),
                      ),
                    ],
                    // Responsables : le direct se lance à partir d'une heure avant le coup d'envoi.
                    if (me.isStaff && nowSn().isAfter(upcoming.first.kickoff.subtract(const Duration(hours: 1)))) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('LANCER LE DIRECT'),
                        onPressed: () => _open(context, LiveControlScreen(me: me, matchId: upcoming.first.id)),
                      ),
                    ],
                    const SizedBox(height: 10),
                    MatchPoll(match: upcoming.first),
                    const SizedBox(height: 10),
                    CommentsPreview(match: upcoming.first, me: me),
                  ],
                  const SectionTitle('Derniers résultats'),
                  if (results.isEmpty) const Panel(child: Text('Pas encore de résultat cette saison.')),
                  for (final m in results) ...[
                    _result(m),
                    const SizedBox(height: 8),
                  ],
                ]),
              ),
            ]);
          },
        ),
        );
      },
    );
  }

  Widget _staffBanner(BuildContext context, List<Game> matches) {
    final now = nowSn();
    final toEnter = matches.where((m) => !m.validated && m.kickoff.isBefore(now)).length;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _open(context, AdminScreen(me: me)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          border: Border.all(color: C.ink, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(children: [
          const Icon(Icons.sports, color: C.ink),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Espace responsable', style: body(13, weight: FontWeight.w800)),
              Text(
                toEnter == 0 ? 'Programmer et saisir les matchs' : '$toEnter match${toEnter > 1 ? 's' : ''} à saisir',
                style: body(12, color: C.muted),
              ),
            ]),
          ),
          if (toEnter > 0) const Tag('À SAISIR', bg: C.live, fg: Colors.white),
          const Icon(Icons.chevron_right),
        ]),
      ),
    );
  }

  Widget _playerOfWeek(SeasonStats? season) {
    final w = asMap(season?.lastWeek['player']);
    if (w.isEmpty) {
      return Panel(
        dark: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Kicker('Découvre le joueur de la semaine', color: C.onInk),
          const SizedBox(height: 10),
          Text('Le premier joueur de la semaine sera élu dimanche soir.', style: body(14, color: C.onInkMuted)),
        ]),
      );
    }
    final name = asStr(w['name']);
    return Panel(
      dark: true,
      padding: const EdgeInsets.all(18),
      child: Stack(children: [
        Positioned(
          right: -6,
          top: -28,
          child: ExcludeSemantics(
            child: Text('${asInt(w['num'])}', style: big(150, color: C.onInk.withValues(alpha: .07), height: 1)),
          ),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Kicker('Découvre le joueur de la semaine', color: C.onInk)),
            Tag(asStr(season?.lastWeek['label']), bg: C.bg, fg: C.ink),
          ]),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Container(
              width: 96,
              height: 112,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFF2A2620), borderRadius: BorderRadius.circular(14)),
              child: Text(initials(name), style: big(40, color: C.onInk)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name.toUpperCase(), style: big(30, color: C.onInk)),
                const SizedBox(height: 6),
                Text('${promoLabel(asStr(w['promo']))} · ${posLabel(asStr(w['pos']))} · N°${asInt(w['num'])}',
                    style: body(13, color: C.onInkMuted)),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: StatCell('${asInt(w['b'])}', 'buts', dark: true)),
            const SizedBox(width: 8),
            Expanded(child: StatCell('${asInt(w['pd'])}', 'passes déc.', dark: true)),
            const SizedBox(width: 8),
            Expanded(child: StatCell(w['pct'] == null ? '—' : '${asInt(w['pct'])} %', 'des votes', dark: true)),
          ]),
        ]),
      ]),
    );
  }

  Widget _promoOfWeek(SeasonStats? season) {
    final p = asMap(season?.lastWeek['promo']);
    if (p.isEmpty) return const SizedBox.shrink();
    final code = asStr(p['code']);
    final w = asInt(p['w']);
    return Panel(
      outlined: true,
      child: Row(children: [
        PromoShield(promo: code, width: 72),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Kicker('Promo de la semaine'),
            const SizedBox(height: 4),
            Text(promoLabel(code).toUpperCase(), style: big(24)),
            const SizedBox(height: 4),
            Text('$w victoire${w > 1 ? 's' : ''} · ${asInt(p['bp'])} buts marqués · ${asInt(p['bc'])} encaissé${asInt(p['bc']) > 1 ? 's' : ''}',
                style: body(13, color: C.ink2)),
          ]),
        ),
      ]),
    );
  }

  Widget _myPromo(BuildContext context, SeasonStats? season) {
    final s = season?.standingOf(me.promo);
    final rank = season?.rankOf(me.promo) ?? 0;
    final line = s == null || s.j == 0
        ? '${promoLabel(me.promo).toUpperCase()} · PAS ENCORE JOUÉ'
        : '${promoLabel(me.promo).toUpperCase()} · ${rank}E · ${s.pts} PTS';
    return Panel(
      dark: true,
      onTap: () => _open(context, MaPromoScreen(promo: me.promo)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Kicker('Ma promo', color: C.onInkMuted),
            const SizedBox(height: 2),
            Text(line, style: big(20, color: C.onInk)),
          ]),
        ),
        Text('Effectif et stats', style: body(13, color: C.onInk, weight: FontWeight.w700)),
        const Icon(Icons.chevron_right, color: C.onInk),
      ]),
    );
  }

  Widget _nextMatch(Game m) {
    return Panel(
      child: Row(children: [
        Expanded(child: _team(m.home)),
        Column(children: [
          Text(dayLabel(m.kickoff).toUpperCase(), style: big(16)),
          Text(hhmm(m.kickoff), style: big(22)),
          if (m.field.isNotEmpty) Text(m.field, textAlign: TextAlign.center, style: body(11, color: C.muted)),
        ]),
        Expanded(child: _team(m.away)),
      ]),
    );
  }

  Widget _team(String promo) => Column(children: [
        Text(promoLabel(promo), style: big(26)),
        Text('Promo', style: body(11, color: C.muted)),
      ]);

  Widget _result(Game m) {
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      radius: 14,
      child: Row(children: [
        Expanded(child: Text(promoLabel(m.home), style: body(15, weight: FontWeight.w700))),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(8)),
          child: Text(m.score, style: big(20, color: C.onInk)),
        ),
        Expanded(child: Text(promoLabel(m.away), textAlign: TextAlign.right, style: body(15, weight: FontWeight.w700))),
      ]),
    );
  }
}
