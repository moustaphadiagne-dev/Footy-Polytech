import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';

/// Ajouter, modifier ou retirer les joueurs de chaque promo.
class EffectifsScreen extends StatefulWidget {
  final UserProfile me;
  const EffectifsScreen({super.key, required this.me});

  @override
  State<EffectifsScreen> createState() => _EffectifsScreenState();
}

class _EffectifsScreenState extends State<EffectifsScreen> {
  late String _promo = widget.me.hasPromoTeam ? widget.me.promo : promoCodes.first;

  Future<void> _edit([Player? p]) async {
    final name = TextEditingController(text: p?.name ?? '');
    final numCtl = TextEditingController(text: p == null ? '' : '${p.num}');
    final price = TextEditingController(text: p == null ? '' : fmtPrice(p.price));
    var pos = p?.pos ?? 'ATT';
    var status = p?.status ?? '';
    final note = TextEditingController(text: p?.statusNote ?? '');
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(p == null ? 'NOUVEAU JOUEUR · ${promoLabel(_promo)}' : 'MODIFIER ${p.name.toUpperCase()}', style: big(22)),
            const SizedBox(height: 12),
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Prénom et nom'),
            ),
            const SizedBox(height: 10),
            PillTabs(
              labels: const ['Attaquant', 'Milieu', 'Défenseur', 'Gardien'],
              index: positions.indexOf(pos),
              onChanged: (i) => set(() => pos = positions[i]),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: numCtl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Numéro'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Prix fantasy (ex. 7,5)'),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Text('DISPONIBILITÉ', style: body(12, weight: FontWeight.w800)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final st in playerStatuses)
                ChoiceChip(
                  avatar: st.isEmpty ? null : StatusSign(st, size: 18),
                  label: Text(playerStatusLabels[st]!),
                  selected: status == st,
                  onSelected: (_) => set(() => status = st),
                  showCheckmark: false,
                ),
            ]),
            if (status.isNotEmpty) ...[
              const SizedBox(height: 8),
              TextField(
                controller: note,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Précision (facultatif)', hintText: 'ex. cheville, retour prévu J4', counterText: ''),
              ),
            ],
            const SizedBox(height: 8),
            Text('Prix conseillés : 4 à 10. Les meilleurs joueurs coûtent plus cher (budget d\'une équipe : 40).',
                style: body(12, color: C.muted)),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () async {
                final n = int.tryParse(numCtl.text.trim());
                final pr = asDouble(price.text.trim());
                if (name.text.trim().length < 2) return toast(c, 'Écris le nom du joueur.');
                if (n == null || n < 0 || n > 99) return toast(c, 'Numéro entre 0 et 99.');
                if (pr < 1 || pr > 20) return toast(c, 'Prix entre 1 et 20.');
                final ok = await run(
                  c,
                  () => Data.savePlayer(
                    id: p?.id,
                    name: name.text,
                    promo: _promo,
                    pos: pos,
                    num: n,
                    price: pr,
                    byName: widget.me.name,
                    status: status,
                    statusNote: note.text,
                  ),
                );
                if (ok && c.mounted) Navigator.pop(c, true);
              },
              child: const Text('ENREGISTRER'),
            ),
          ]),
        );
      }),
    );
    if (saved == true && mounted) toast(context, 'Joueur enregistré.');
  }

  Future<void> _remove(Player p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Retirer ${p.name} ?'),
        content: const Text('Il n\'apparaîtra plus dans l\'effectif ni dans la fantasy. Ses statistiques passées restent comptées.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Retirer')),
        ],
      ),
    );
    if (ok == true && mounted) await run(context, () => Data.removePlayer(p, widget.me.name), done: 'Joueur retiré.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          const ScreenHeader(title: 'Effectifs des promos', back: true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: StreamBuilder<List<Player>>(
              key: ValueKey(_promo),
              stream: Data.playersOf(_promo),
              builder: (context, snap) {
                final list = snap.data ?? const <Player>[];
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  PillTabs(
                    labels: [for (final p in promoCodes) promoLabel(p)],
                    index: promoCodes.indexOf(_promo),
                    anton: true,
                    onChanged: (i) => setState(() => _promo = promoCodes[i]),
                  ),
                  const SizedBox(height: 12),
                  Panel(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      PromoShield(promo: _promo, width: 56),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(promoLabel(_promo).toUpperCase(), style: big(20)),
                          Text('${list.length} joueur${list.length > 1 ? 's' : ''} · logo : fichier ${_promo.toLowerCase()}.png (voir le guide)',
                              style: body(12, color: C.muted)),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: () => _edit(), child: const Text('+ AJOUTER UN JOUEUR')),
                  const SizedBox(height: 12),
                  if (!snap.hasData) const Loading(),
                  if (snap.hasData && list.isEmpty) const Empty('Aucun joueur dans cette promo pour l\'instant.'),
                  if (list.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        color: C.card,
                        child: Column(children: [
                          for (final p in list)
                            Container(
                              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
                              child: Row(children: [
                                SizedBox(width: 32, child: Text('${p.num}', style: big(18))),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [
                                      Flexible(child: Text(p.name, style: body(14, weight: FontWeight.w700))),
                                      if (p.status.isNotEmpty) ...[const SizedBox(width: 6), StatusSign(p.status, size: 16)],
                                    ]),
                                    Text(
                                        '${posLabel(p.pos)} · prix fantasy ${fmtPrice(p.price)}'
                                        '${p.status.isNotEmpty ? ' · ${playerStatusLabels[p.status]}${p.statusNote.isNotEmpty ? ' (${p.statusNote})' : ''}' : ''}',
                                        style: body(12, color: C.muted)),
                                  ]),
                                ),
                                IconButton(tooltip: 'Modifier ${p.name}', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(p)),
                                IconButton(tooltip: 'Retirer ${p.name}', icon: const Icon(Icons.person_remove_outlined), onPressed: () => _remove(p)),
                              ]),
                            ),
                        ]),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text('Pour toute une promo d\'un coup, la commande d\'administration « importer-effectifs » lit un tableau (voir le guide).',
                      style: body(12, color: C.muted)),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}
