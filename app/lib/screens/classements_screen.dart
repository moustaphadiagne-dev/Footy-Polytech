import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Classement des promos, meilleurs buteurs, meilleure attaque et meilleure défense.
class ClassementsScreen extends StatefulWidget {
  const ClassementsScreen({super.key});

  @override
  State<ClassementsScreen> createState() => _ClassementsScreenState();
}

class _ClassementsScreenState extends State<ClassementsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: seasonRef.snapshots(),
      builder: (context, snap) {
        final season = snap.hasData ? SeasonStats(snap.data!) : null;
        return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          ScreenHeader(
            title: 'Classements',
            subtitle: season == null || season.round == 0 ? 'Saison en cours' : 'Après ${season.round} journée${season.round > 1 ? 's' : ''}',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PillTabs(
                labels: const ['Interclasses', 'Buteurs', 'Attaque · Déf.'],
                index: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 12),
              if (season == null)
                const Loading()
              else if (_tab == 0)
                ..._table(season)
              else if (_tab == 1)
                ..._scorers(season)
              else
                ..._attackDefense(season),
            ]),
          ),
        ]);
      },
    );
  }

  List<Widget> _table(SeasonStats s) {
    if (s.standings.isEmpty) return const [Empty('Le classement apparaîtra après le premier match validé.')];
    TextStyle h = body(11, color: C.onInk, weight: FontWeight.w700);
    Widget cell(String t, {double w = 28, TextStyle? style, TextAlign align = TextAlign.center}) =>
        SizedBox(width: w, child: Text(t, textAlign: align, style: style ?? body(14)));
    return [
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Container(
          color: C.card,
          child: Column(children: [
            Container(
              color: C.ink,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                cell('#', style: h, align: TextAlign.left),
                Expanded(child: Text('Promo', style: h)),
                cell('J', style: h),
                cell('G', style: h),
                cell('N', style: h),
                cell('P', style: h),
                cell('Diff', w: 40, style: h),
                cell('Pts', w: 34, style: h, align: TextAlign.right),
              ]),
            ),
            for (var i = 0; i < s.standings.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
                child: Row(children: [
                  cell('${i + 1}', style: big(18), align: TextAlign.left),
                  Expanded(child: Text(promoLabel(s.standings[i].promo), style: body(14, weight: FontWeight.w700))),
                  cell('${s.standings[i].j}'),
                  cell('${s.standings[i].g}'),
                  cell('${s.standings[i].n}'),
                  cell('${s.standings[i].p}'),
                  cell(s.standings[i].diffLabel, w: 40, style: body(14, color: C.ink2)),
                  cell('${s.standings[i].pts}', w: 34, style: big(18), align: TextAlign.right),
                ]),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text('Victoire 3 pts · nul 1 pt · défaite 0. À égalité : différence de buts, puis buts marqués.',
            style: body(12, color: C.muted)),
      ),
    ];
  }

  List<Widget> _scorers(SeasonStats s) {
    final list = s.players.values.where((p) => p.b > 0).toList()
      ..sort((a, b) {
        final c = b.b.compareTo(a.b);
        return c != 0 ? c : a.mj.compareTo(b.mj);
      });
    if (list.isEmpty) return const [Empty('Aucun but marqué pour l\'instant.')];
    return [
      for (var i = 0; i < list.length && i < 20; i++) ...[
        Panel(
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            SizedBox(width: 28, child: Text('${i + 1}', style: big(22))),
            Avatar(list[i].name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(list[i].name, style: body(15, weight: FontWeight.w700)),
                Text('${promoLabel(list[i].promo)} · ${list[i].mj} match${list[i].mj > 1 ? 's' : ''}', style: body(12, color: C.muted)),
              ]),
            ),
            Column(children: [
              Text('${list[i].b}', style: big(26, height: 1)),
              Text('but${list[i].b > 1 ? 's' : ''}', style: body(11, color: C.muted)),
            ]),
          ]),
        ),
        const SizedBox(height: 8),
      ],
    ];
  }

  List<Widget> _attackDefense(SeasonStats s) {
    final played = s.standings.where((x) => x.j > 0).toList();
    if (played.isEmpty) return const [Empty('Les statistiques apparaîtront après le premier match validé.')];
    final attack = [...played]..sort((a, b) => b.bp.compareTo(a.bp));
    final defense = [...played]..sort((a, b) => a.bc.compareTo(b.bc));
    TextStyle h = body(11, color: C.onInk, weight: FontWeight.w700);
    return [
      Panel(
        dark: true,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Kicker('Meilleure attaque', color: C.onInk),
              Text(promoLabel(attack.first.promo).toUpperCase(), style: big(30, color: C.onInk)),
            ]),
          ),
          Column(children: [
            Text('${attack.first.bp}', style: big(40, color: C.onInk, height: 1)),
            Text('buts marqués', style: body(11, color: C.onInkMuted)),
          ]),
        ]),
      ),
      const SizedBox(height: 10),
      Panel(
        outlined: true,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Kicker('Meilleure défense'),
              Text(promoLabel(defense.first.promo).toUpperCase(), style: big(30)),
            ]),
          ),
          Column(children: [
            Text('${defense.first.bc}', style: big(40, height: 1)),
            Text(defense.first.bc > 1 ? 'buts encaissés' : 'but encaissé', style: body(11, color: C.muted)),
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(children: [
                Expanded(child: Text('Promo', style: h)),
                SizedBox(width: 76, child: Text('Marqués', textAlign: TextAlign.center, style: h)),
                SizedBox(width: 76, child: Text('Encaissés', textAlign: TextAlign.center, style: h)),
              ]),
            ),
            for (final r in s.standings)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
                child: Row(children: [
                  Expanded(child: Text(promoLabel(r.promo), style: body(14, weight: FontWeight.w700))),
                  SizedBox(width: 76, child: Text('${r.bp}', textAlign: TextAlign.center, style: big(18))),
                  SizedBox(width: 76, child: Text('${r.bc}', textAlign: TextAlign.center, style: big(18))),
                ]),
              ),
          ]),
        ),
      ),
    ];
  }
}
