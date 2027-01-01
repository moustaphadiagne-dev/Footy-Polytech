import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// L'effectif d'une promo et les statistiques de chaque joueur.
class MaPromoScreen extends StatefulWidget {
  final String promo;
  const MaPromoScreen({super.key, required this.promo});

  @override
  State<MaPromoScreen> createState() => _MaPromoScreenState();
}

class _MaPromoScreenState extends State<MaPromoScreen> {
  int _sort = 0; // 0 buts, 1 passes, 2 numéro
  late String _promo = widget.promo; // promo affichée : la sienne au départ, les autres en un geste

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder(
          stream: seasonRef.snapshots(),
          builder: (context, snap) {
            final season = snap.hasData ? SeasonStats(snap.data!) : null;
            final s = season?.standingOf(_promo);
            final rank = season?.rankOf(_promo) ?? 0;
            final squad = (season?.players.values ?? const <Player>[])
                .where((p) => p.promo == _promo && p.active)
                .toList()
              ..sort((a, b) {
                if (_sort == 2) return a.num.compareTo(b.num);
                final c = _sort == 0 ? b.b.compareTo(a.b) : b.pd.compareTo(a.pd);
                return c != 0 ? c : a.num.compareTo(b.num);
              });
            TextStyle h = body(11, color: C.onInk, weight: FontWeight.w700);
            Widget col(String t, double w, {TextStyle? style}) =>
                SizedBox(width: w, child: Text(t, textAlign: TextAlign.center, style: style ?? body(14)));
            return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              ScreenHeader(
                title: _promo == widget.promo ? 'Ma promo' : promoLabel(_promo),
                subtitle: 'Effectif et statistiques',
                back: true,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // Voir l'effectif des autres promos sans changer la sienne.
                  PillTabs(
                    labels: [for (final p in promoCodes) promoLabel(p)],
                    index: promoCodes.indexOf(_promo).clamp(0, promoCodes.length - 1),
                    onChanged: (i) => setState(() => _promo = promoCodes[i]),
                  ),
                  const SizedBox(height: 12),
                  Panel(
                    dark: true,
                    child: Column(children: [
                      Row(children: [
                        PromoShield(promo: _promo, width: 72, light: true),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(promoLabel(_promo).toUpperCase(), style: big(28, color: C.onInk)),
                            const SizedBox(height: 4),
                            Text(
                              s == null || s.j == 0
                                  ? 'Pas encore de match joué'
                                  : '${rank}e du classement · ${s.pts} pts${s.p == 0 ? ' · invaincue' : ''}',
                              style: body(13, color: C.onInkMuted),
                            ),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: 14),
                      Row(children: [
                        Expanded(child: StatCell('${s?.j ?? 0}', 'matchs', dark: true)),
                        const SizedBox(width: 8),
                        Expanded(child: StatCell('${s?.g ?? 0}-${s?.n ?? 0}-${s?.p ?? 0}', 'G-N-P', dark: true)),
                        const SizedBox(width: 8),
                        Expanded(child: StatCell('${s?.bp ?? 0}', 'marqués', dark: true)),
                        const SizedBox(width: 8),
                        Expanded(child: StatCell('${s?.bc ?? 0}', 'encaissés', dark: true)),
                      ]),
                    ]),
                  ),
                  Row(children: [
                    const Expanded(child: SectionTitle('L\'effectif')),
                    SizedBox(
                      width: 200,
                      child: PillTabs(labels: const ['Buts', 'Passes', 'N°'], index: _sort, onChanged: (i) => setState(() => _sort = i)),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  if (season == null)
                    const Loading()
                  else if (season.round < squadsAfterRound)
                    const Empty('Effectif disponible après la J1.')
                  else if (squad.isEmpty)
                    const Empty('L\'effectif de cette promo n\'a pas encore été ajouté.')
                  else
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        color: C.card,
                        child: Column(children: [
                          Container(
                            color: C.ink,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Row(children: [
                              SizedBox(width: 34, child: Text('N°', style: h)),
                              Expanded(child: Text('Joueur', style: h)),
                              col('MJ', 30, style: h),
                              col('B', 30, style: h),
                              col('PD', 30, style: h),
                              col('HdM', 36, style: h),
                            ]),
                          ),
                          for (final p in squad)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
                              child: Row(children: [
                                SizedBox(width: 34, child: Text('${p.num}', style: big(18))),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [
                                      Flexible(
                                          child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: body(14, weight: FontWeight.w700))),
                                      if (p.status.isNotEmpty) ...[const SizedBox(width: 5), StatusSign(p.status, size: 15)],
                                    ]),
                                    Text(posLabel(p.pos), style: body(11, color: C.muted)),
                                  ]),
                                ),
                                col('${p.mj}', 30),
                                col('${p.b}', 30, style: big(17)),
                                col('${p.pd}', 30),
                                col('${p.hdm}', 36),
                              ]),
                            ),
                        ]),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text('MJ matchs joués · B buts · PD passes décisives · HdM fois homme du match', style: body(12, color: C.muted)),
                ]),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
