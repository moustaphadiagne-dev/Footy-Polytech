import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'effectifs_screen.dart';
import 'live_screen.dart';
import 'feedback_screen.dart';
import 'match_poll.dart';
import 'programmer_screen.dart';
import 'responsables_screen.dart';
import 'saisie_screen.dart';

/// Espace responsable : matchs à saisir, programmation, effectifs, responsables, historique.
class AdminScreen extends StatelessWidget {
  final UserProfile me;
  const AdminScreen({super.key, required this.me});

  void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<Game>>(
          stream: Data.upcomingMatches(limit: 30),
          builder: (context, upSnap) => StreamBuilder<List<Game>>(
          stream: Data.pastMatches(limit: 30),
          builder: (context, snap) {
            final now = nowSn();
            final upcoming = (upSnap.data ?? const <Game>[]).where((m) => m.kickoff.isAfter(now)).toList().reversed;
            final all = [...upcoming, ...(snap.data ?? const <Game>[])];
            final toEnter = all.where((m) => !m.validated && m.kickoff.isBefore(now)).toList()
              ..sort((a, b) => a.kickoff.compareTo(b.kickoff));
            return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              ScreenHeader(
                title: 'Espace responsable',
                subtitle: me.isAdmin ? 'Connecté en tant qu\'administrateur' : 'Connecté en tant que responsable',
                back: true,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (toEnter.isNotEmpty)
                    Panel(
                      dark: true,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        const Kicker('À saisir maintenant', color: C.onInkMuted),
                        const SizedBox(height: 8),
                        for (final m in toEnter) ...[
                          Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(m.title.toUpperCase(), style: big(22, color: C.onInk)),
                                Text(
                                  '${dateTimeLabel(m.kickoff)}${m.refereeName.isEmpty ? '' : ' · responsable : ${m.refereeName}'}',
                                  style: body(12, color: C.onInkMuted),
                                ),
                              ]),
                            ),
                            m.isLive ? const LiveTag() : const Tag('À SAISIR', bg: C.live, fg: Colors.white),
                          ]),
                          const SizedBox(height: 10),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: C.bg, foregroundColor: C.ink),
                            onPressed: () => _open(context, SaisieScreen(me: me, matchId: m.id)),
                            child: const Text('SAISIR LE MATCH'),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(foregroundColor: C.onInk, side: const BorderSide(color: C.onInk, width: 2)),
                            icon: const Icon(Icons.play_arrow),
                            label: Text(m.isLive ? 'CONTINUER LE DIRECT' : 'SUIVRE EN DIRECT'),
                            onPressed: () => _open(context, LiveControlScreen(me: me, matchId: m.id)),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ]),
                    ),
                  const SectionTitle('Matchs'),
                  _Action(
                    icon: Icons.event_outlined,
                    title: 'Programmer un match',
                    text: 'Équipes, date, terrain · la notification part toute seule',
                    onTap: () => _open(context, ProgrammerScreen(me: me)),
                  ),
                  const SizedBox(height: 8),
                  if (!snap.hasData) const Loading(),
                  if (snap.hasData && all.isEmpty) const Empty('Aucun match pour l\'instant.'),
                  if (all.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        color: C.card,
                        child: Column(children: [
                          for (final m in all)
                            InkWell(
                              onTap: () => _open(
                                context,
                                m.validated || m.kickoff.isBefore(now)
                                    ? SaisieScreen(me: me, matchId: m.id)
                                    : ProgrammerScreen(me: me, match: m),
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
                                child: Row(children: [
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(m.title, style: body(14, weight: FontWeight.w700)),
                                      Text(
                                        m.validated
                                            ? '${dayLabel(m.kickoff)} · ${m.score}'
                                            : '${dateTimeLabel(m.kickoff)}${m.field.isEmpty ? '' : ' · ${m.field}'}',
                                        style: body(12, color: C.muted),
                                      ),
                                    ]),
                                  ),
                                  if (m.validated)
                                    const Tag('VALIDÉ')
                                  else if (m.kickoff.isBefore(now))
                                    const Tag('À SAISIR', bg: C.live, fg: Colors.white)
                                  else
                                    const Tag('PROGRAMMÉ', outlined: true),
                                ]),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  const SectionTitle('Administration'),
                  _Action(
                    icon: Icons.person_add_alt_1_outlined,
                    title: 'Effectifs des promos',
                    text: 'Ajouter ou modifier les joueurs de chaque promo',
                    onTap: () => _open(context, EffectifsScreen(me: me)),
                  ),
                  if (me.isAdmin) ...[
                    const SizedBox(height: 8),
                    _Action(
                      icon: Icons.verified_user_outlined,
                      title: 'Gérer les responsables',
                      text: 'Réservé à l\'administrateur',
                      onTap: () => _open(context, ResponsablesScreen(me: me)),
                    ),
                    const SizedBox(height: 8),
                    _Action(
                      icon: Icons.rate_review_outlined,
                      title: 'Avis et sondages',
                      text: 'Avis reçus, et sondages pour trancher entre responsables',
                      onTap: () => _open(context, FeedbackListScreen(me: me)),
                    ),
                    const SizedBox(height: 8),
                    _Action(
                      icon: Icons.construction_rounded,
                      title: 'Maintenance et mises à jour',
                      text: 'Mode maintenance, lien de la nouvelle version Android',
                      onTap: () => MaintenanceSheet.show(context, me),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Panel(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text('Historique des modifications', style: body(14, weight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      StreamBuilder<List<Map<String, dynamic>>>(
                        stream: Data.logs(),
                        builder: (context, l) {
                          final logs = l.data ?? const [];
                          if (logs.isEmpty) return Text('Rien pour l\'instant.', style: body(12, color: C.muted));
                          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            for (final e in logs)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 3),
                                child: Text(
                                  '${e['at'] is Timestamp ? dateTimeLabel((e['at'] as Timestamp).toDate().toUtc()) : ''} · ${asStr(e['byName'])} ${asStr(e['text'])}',
                                  style: body(12, color: C.ink2),
                                ),
                              ),
                          ]);
                        },
                      ),
                    ]),
                  ),
                ]),
              ),
            ]);
          },
        ),
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String title, text;
  final VoidCallback onTap;
  const _Action({required this.icon, required this.title, required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Panel(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: onTap,
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: C.onInk),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: body(15, weight: FontWeight.w800)),
            Text(text, style: body(12, color: C.muted)),
          ]),
        ),
        const Icon(Icons.chevron_right),
      ]),
    );
  }
}
