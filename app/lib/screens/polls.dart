import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';

/// À l'ouverture de l'app : propose le sondage en cours (2 rappels au plus si « Plus tard »).
Future<void> maybeShowPoll(BuildContext context) async {
  try {
    final poll = await Data.pollToAnswer();
    if (poll == null || !context.mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final key = 'poll_later_${poll.id}';
    final later = prefs.getInt(key) ?? 0;
    if (later >= 2 || !context.mounted) return;
    final answered = await PollSheet.show(context, poll, prompt: true);
    if (!answered) await prefs.setInt(key, later + 1);
  } catch (_) {}
}

/// Depuis les Réglages : le sondage en cours, même après « Plus tard ».
Future<void> openCurrentPoll(BuildContext context) async {
  final poll = await Data.pollToAnswer();
  if (!context.mounted) return;
  if (poll == null) return toast(context, 'Aucun sondage en cours, ou tu as déjà répondu. Merci !');
  await PollSheet.show(context, poll);
}

class PollSheet extends StatefulWidget {
  const PollSheet({super.key, required this.poll, required this.prompt});
  final Poll poll;
  final bool prompt;

  /// Renvoie true si la personne a répondu.
  static Future<bool> show(BuildContext context, Poll poll, {bool prompt = false}) async {
    final r = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PollSheet(poll: poll, prompt: prompt),
    );
    return r == true;
  }

  @override
  State<PollSheet> createState() => _PollSheetState();
}

class _PollSheetState extends State<PollSheet> {
  int? _choice;
  bool _busy = false;

  Future<void> _send() async {
    if (_choice == null) return;
    setState(() => _busy = true);
    final ok = await run(context, () => Data.answerPoll(widget.poll.id, _choice!), done: 'Merci, ton avis est enregistré !');
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.poll;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: C.live, borderRadius: BorderRadius.circular(99)),
              child: Text('AJOUT DE FONCTIONNALITÉ', style: body(11, color: Colors.white, weight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 10),
          Text('DONNE TON AVIS EN PARTICIPANT AU SONDAGE', style: big(22)),
          const SizedBox(height: 4),
          Text('Les responsables hésitent : c\'est toi qui tranches. Un seul vote par personne.', style: body(13, color: C.muted)),
          const SizedBox(height: 14),
          Text(p.question, style: body(16, weight: FontWeight.w800)),
          const SizedBox(height: 10),
          for (var i = 0; i < p.options.length; i++) ...[
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _busy ? null : () => setState(() => _choice = i),
              child: Container(
                constraints: const BoxConstraints(minHeight: 52),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: _choice == i ? C.ink : C.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _choice == i ? C.ink : C.line, width: 1.5),
                ),
                child: Row(children: [
                  Icon(_choice == i ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      size: 20, color: _choice == i ? C.bg : C.muted),
                  const SizedBox(width: 10),
                  Expanded(child: Text(p.options[i], style: body(14, weight: FontWeight.w700, color: _choice == i ? C.bg : C.ink))),
                ]),
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 6),
          FilledButton(onPressed: _busy || _choice == null ? null : _send, child: const Text('ENVOYER MON VOTE')),
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Plus tard')),
        ]),
      ),
    );
  }
}

/// Pour les administrateurs : créer un sondage, voir les résultats, l'ouvrir ou le fermer.
class PollsAdminSection extends StatelessWidget {
  const PollsAdminSection({super.key, required this.me});
  final UserProfile me;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Poll>>(
      stream: Data.polls(),
      builder: (context, snap) {
        final list = snap.data ?? const <Poll>[];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('SONDAGES', style: big(22))),
            FilledButton.icon(
              // largeur fixe : le thème donne aux boutons toute la largeur, impossible dans une ligne
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 16)),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('NOUVEAU'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => _CreatePollSheet(me: me),
              ),
            ),
          ]),
          const SizedBox(height: 4),
          Text('Quand vous n\'êtes pas d\'accord entre responsables, posez la question aux utilisateurs. '
              'Le sondage s\'affiche à l\'ouverture de l\'app.', style: body(12, color: C.muted)),
          const SizedBox(height: 10),
          if (!snap.hasData) const Loading(),
          if (snap.hasData && list.isEmpty) const Empty('Aucun sondage pour l\'instant.'),
          for (final p in list) ...[_PollResult(p, me: me), const SizedBox(height: 8)],
        ]);
      },
    );
  }
}

class _PollResult extends StatelessWidget {
  const _PollResult(this.p, {required this.me});
  final Poll p;
  final UserProfile me;

  @override
  Widget build(BuildContext context) {
    final total = p.total;
    var best = -1, bestN = -1;
    for (var i = 0; i < p.options.length; i++) {
      if (p.countOf(i) > bestN) {
        best = i;
        bestN = p.countOf(i);
      }
    }
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(p.question, style: body(15, weight: FontWeight.w800))),
          Tag(p.active ? 'EN COURS' : 'FERMÉ'),
        ]),
        const SizedBox(height: 4),
        Text('$total vote${total > 1 ? 's' : ''}${p.createdAt == null ? '' : ' · lancé le ${dateTimeLabel(p.createdAt!)}'}',
            style: body(11, color: C.muted)),
        const SizedBox(height: 10),
        for (var i = 0; i < p.options.length; i++) ...[
          Row(children: [
            Expanded(
              child: Text(p.options[i],
                  style: body(13, weight: total > 0 && i == best ? FontWeight.w800 : FontWeight.w600)),
            ),
            Text('${total == 0 ? 0 : (p.countOf(i) * 100 / total).round()} %  (${p.countOf(i)})', style: body(12, weight: FontWeight.w700)),
          ]),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : p.countOf(i) / total,
              minHeight: 10,
              backgroundColor: C.line,
              color: total > 0 && i == best ? C.ink : C.muted,
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(children: [
          TextButton.icon(
            icon: Icon(p.active ? Icons.lock_outline : Icons.lock_open, size: 18),
            label: Text(p.active ? 'Fermer le sondage' : 'Rouvrir'),
            onPressed: () => run(context, () => Data.setPollActive(p.id, !p.active, me.name)),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Supprimer le sondage',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (d) => AlertDialog(
                  title: const Text('Supprimer ce sondage ?'),
                  content: const Text('Les résultats seront perdus.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
                    FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Supprimer')),
                  ],
                ),
              );
              if (ok == true && context.mounted) await run(context, () => Data.deletePoll(p.id, me.name), done: 'Sondage supprimé');
            },
          ),
        ]),
      ]),
    );
  }
}

class _CreatePollSheet extends StatefulWidget {
  const _CreatePollSheet({required this.me});
  final UserProfile me;

  @override
  State<_CreatePollSheet> createState() => _CreatePollSheetState();
}

class _CreatePollSheetState extends State<_CreatePollSheet> {
  final _q = TextEditingController();
  final _opts = [TextEditingController(), TextEditingController(), TextEditingController(), TextEditingController()];
  bool _busy = false;

  @override
  void dispose() {
    _q.dispose();
    for (final c in _opts) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    final q = _q.text.trim();
    final opts = _opts.map((c) => c.text.trim()).where((s) => s.isNotEmpty).toList();
    if (q.length < 3) return toast(context, 'Écris la question.');
    if (opts.length < 2) return toast(context, 'Il faut au moins 2 réponses.');
    setState(() => _busy = true);
    final ok = await run(context, () => Data.createPoll(q, opts, widget.me.name), done: 'Sondage lancé : il s\'affichera à l\'ouverture de l\'app');
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('NOUVEAU SONDAGE', style: big(24)),
          const SizedBox(height: 10),
          TextField(
            controller: _q,
            maxLength: 160,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Question', hintText: 'ex. Faut-il garder les prix dans la fantasy ?'),
          ),
          for (var i = 0; i < 4; i++) ...[
            TextField(
              controller: _opts[i],
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Réponse ${i + 1}${i >= 2 ? ' (facultatif)' : ''}',
                counterText: '',
                hintText: i == 0 ? 'ex. Oui, garder les prix' : (i == 1 ? 'ex. Non, choix libre des joueurs' : null),
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 6),
          FilledButton(onPressed: _busy ? null : _create, child: const Text('LANCER LE SONDAGE')),
        ]),
      ),
    );
  }
}
