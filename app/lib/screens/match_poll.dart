import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';

/// « Qui va l'emporter ? » : un pronostic par personne, jusqu'au coup d'envoi.
class MatchPoll extends StatelessWidget {
  const MatchPoll({super.key, required this.match});
  final Game match;

  @override
  Widget build(BuildContext context) {
    final m = match;
    final open = nowSn().isBefore(m.kickoff);
    return StreamBuilder<String?>(
      stream: Data.myPick(m.id),
      builder: (context, snap) {
        final mine = snap.data;
        final total = m.picks.values.fold<int>(0, (a, b) => a + b);
        final showResults = mine != null || !open;
        final options = [
          ('home', promoLabel(m.home)),
          ('draw', 'Nul'),
          ('away', promoLabel(m.away)),
        ];
        return Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('QUI VA L\'EMPORTER ?', style: big(20))),
              Text(open ? 'jusqu\'au coup d\'envoi' : 'pronostics clos', style: body(11, color: C.muted, weight: FontWeight.w700)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              for (final (key, label) in options) ...[
                if (key != 'home') const SizedBox(width: 8),
                Expanded(
                  child: _Choice(
                    label: label,
                    percent: total == 0 ? 0 : (m.picks[key] ?? 0) * 100 / total,
                    showResults: showResults,
                    selected: mine == key,
                    onTap: open && mine == null
                        ? () => run(context, () => Data.pickWinner(m.id, key), done: 'Pronostic enregistré')
                        : null,
                  ),
                ),
              ],
            ]),
            const SizedBox(height: 8),
            Text(
              mine == null
                  ? (open ? 'Touche ton choix. Un seul pronostic par personne, définitif.' : '$total pronostic${total > 1 ? 's' : ''}')
                  : 'Ton pronostic est enregistré · $total pronostic${total > 1 ? 's' : ''} au total',
              style: body(12, color: C.muted),
            ),
          ]),
        );
      },
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.percent, required this.showResults, required this.selected, this.onTap});
  final String label;
  final double percent;
  final bool showResults, selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fill = selected ? C.ink : C.line;
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: showResults ? '$label, ${percent.round()} %' : label,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: C.ink, width: selected ? 2.5 : 1.5),
            color: C.bg,
          ),
          child: Stack(children: [
            if (showResults)
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.bottomCenter,
                  heightFactor: (percent / 100).clamp(0.0, 1.0),
                  child: ColoredBox(color: fill),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(label, textAlign: TextAlign.center, style: big(17, color: selected && percent > 55 ? C.bg : C.ink)),
                  if (showResults)
                    Text('${percent.round()} %',
                        style: body(13, weight: FontWeight.w800, color: selected && percent > 35 ? C.bg : C.ink)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Les 3 derniers commentaires du match, et le bouton vers tous les commentaires.
class CommentsPreview extends StatelessWidget {
  const CommentsPreview({super.key, required this.match, required this.me});
  final Game match;
  final UserProfile me;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Comment>>(
      stream: Data.comments(match.id, limit: 3),
      builder: (context, snap) {
        final list = snap.data ?? const <Comment>[];
        return Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('COMMENTAIRES', style: big(20)),
            const SizedBox(height: 8),
            if (snap.hasData && list.isEmpty) Text('Sois le premier à commenter ce match.', style: body(13, color: C.muted)),
            for (final c in list) _CommentTile(c, me: me, matchId: match.id),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
              label: Text(list.isEmpty ? 'COMMENTER' : 'VOIR TOUT ET COMMENTER'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CommentsScreen(match: match, me: me))),
            ),
          ]),
        );
      },
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile(this.c, {required this.me, required this.matchId});
  final Comment c;
  final UserProfile me;
  final String matchId;

  @override
  Widget build(BuildContext context) {
    final canDelete = c.uid == Data.uid || me.isStaff;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Avatar(c.name, size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: c.name, style: body(13, weight: FontWeight.w800)),
              TextSpan(text: '  ${promoLabel(c.promo)}${c.at == null ? '' : ' · ${sameDay(c.at!, nowSn()) ? hhmm(c.at!) : dayLabel(c.at!)}'}', style: body(11, color: C.muted)),
            ])),
            const SizedBox(height: 2),
            Text(c.text, style: body(14)),
          ]),
        ),
        if (canDelete)
          IconButton(
            tooltip: 'Supprimer le commentaire',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (d) => AlertDialog(
                  title: const Text('Supprimer ce commentaire ?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
                    FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Supprimer')),
                  ],
                ),
              );
              if (ok == true && context.mounted) await run(context, () => Data.deleteComment(matchId, c.id), done: 'Commentaire supprimé');
            },
          ),
      ]),
    );
  }
}

/// Tous les commentaires d'un match, avec la zone pour écrire.
class CommentsScreen extends StatefulWidget {
  const CommentsScreen({super.key, required this.match, required this.me});
  final Game match;
  final UserProfile me;

  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    setState(() => _sending = true);
    final ok = await run(context, () => Data.addComment(widget.match.id, t, widget.me));
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.match;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          ScreenHeader(title: 'Commentaires', subtitle: '${m.title} · ${dateTimeLabel(m.kickoff)}', back: true),
          Expanded(
            child: StreamBuilder<List<Comment>>(
              stream: Data.comments(m.id, limit: 100),
              builder: (context, snap) {
                if (!snap.hasData) return const Loading();
                final list = snap.data!;
                if (list.isEmpty) return const Empty('Aucun commentaire pour l\'instant.');
                return ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [for (final c in list) _CommentTile(c, me: widget.me, matchId: m.id)],
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            decoration: const BoxDecoration(color: C.card, border: Border(top: BorderSide(color: C.line))),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  maxLength: 280,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Ton commentaire… reste respectueux', counterText: ''),
                ),
              ),
              IconButton(
                tooltip: 'Envoyer',
                onPressed: _sending ? null : _send,
                icon: const Icon(Icons.send_rounded),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Écran affiché à tous (sauf responsables) pendant une grosse mise à jour.
class MaintenanceScreen extends StatelessWidget {
  const MaintenanceScreen({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.ink,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.construction_rounded, size: 72, color: C.gold),
              const SizedBox(height: 18),
              Text('MISE À JOUR EN COURS', textAlign: TextAlign.center, style: big(32, color: C.bg)),
              const SizedBox(height: 12),
              Text(
                message.isEmpty ? 'Footy Polytech revient très vite avec des nouveautés. Merci de ta patience !' : message,
                textAlign: TextAlign.center,
                style: body(15, color: C.onInkMuted),
              ),
              const SizedBox(height: 18),
              Text('L\'app se rouvrira toute seule dès que c\'est fini.', textAlign: TextAlign.center, style: body(12, color: C.onInkMuted)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Passe en maintenance : l'app s'affiche normalement pour les responsables, avec un bandeau.
class MaintenanceGate extends StatelessWidget {
  const MaintenanceGate({super.key, required this.me, required this.child});
  final UserProfile me;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: appConfigRef.snapshots(),
      builder: (context, snap) {
        final data = snap.data?.data() ?? const <String, dynamic>{};
        final on = data['maintenance'] == true;
        if (!on) return child;
        if (!me.isStaff) return MaintenanceScreen(message: asStr(data['message']));
        return Column(children: [
          Material(
            color: C.live,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                child: Text('Mode maintenance actif : les utilisateurs ne voient pas l\'app',
                    textAlign: TextAlign.center, style: body(12, color: Colors.white, weight: FontWeight.w800)),
              ),
            ),
          ),
          Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
        ]);
      },
    );
  }
}

/// Réglage du mode maintenance (administrateur).
class MaintenanceSheet extends StatefulWidget {
  const MaintenanceSheet({super.key, required this.me});
  final UserProfile me;

  static Future<void> show(BuildContext context, UserProfile me) =>
      showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => MaintenanceSheet(me: me));

  @override
  State<MaintenanceSheet> createState() => _MaintenanceSheetState();
}

class _MaintenanceSheetState extends State<MaintenanceSheet> {
  final _msg = TextEditingController();
  final _url = TextEditingController();
  final _note = TextEditingController();
  int _latest = 0;
  bool? _on;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    appConfigRef.get().then((d) {
      if (!mounted) return;
      setState(() {
        _on = d.data()?['maintenance'] == true;
        _msg.text = asStr(d.data()?['message']);
        _url.text = asStr(d.data()?['apkUrl']);
        _note.text = asStr(d.data()?['updateNote']);
        _latest = asInt(d.data()?['latestBuild']);
      });
    });
  }

  @override
  void dispose() {
    _msg.dispose();
    _url.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final u = _url.text.trim();
    if (u.isNotEmpty && !u.startsWith('https://')) return toast(context, 'Le lien doit commencer par https://');
    final ok = await run(context, () => Data.setMaintenance(_on ?? false, _msg.text, widget.me.name, apkUrl: u, updateNote: _note.text),
        done: (_on ?? false) ? 'Maintenance activée' : 'L\'app est de nouveau ouverte');
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: _on == null
          ? const SizedBox(height: 160, child: Loading())
          : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('MAINTENANCE ET MISES À JOUR', style: big(24)),
              const SizedBox(height: 4),
              Text('Pendant une grosse mise à jour, les utilisateurs voient un écran « Mise à jour en cours ». '
                  'Toi et les responsables gardez l\'accès normal.', style: body(13, color: C.muted)),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Rendre l\'app indisponible', style: body(15, weight: FontWeight.w800)),
                value: _on!,
                onChanged: (v) => setState(() => _on = v),
              ),
              TextField(
                controller: _msg,
                maxLength: 200,
                maxLines: 3,
                minLines: 2,
                decoration: const InputDecoration(labelText: 'Message affiché (facultatif)', hintText: 'ex. De retour ce soir à 20h avec la fantasy !'),
              ),
              const SizedBox(height: 14),
              Text('NOUVELLE VERSION ANDROID', style: body(12, weight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Dernière version construite : ${_latest == 0 ? 'aucune' : _latest}. Quand une version plus récente que celle '
                  'd\'un téléphone existe, l\'app propose de la télécharger avec ce lien.', style: body(12, color: C.muted)),
              const SizedBox(height: 6),
              TextField(
                controller: _url,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'Lien de l\'APK (Google Drive)', hintText: 'https://drive.google.com/…'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _note,
                maxLength: 200,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Message de mise à jour (facultatif)', hintText: 'ex. Dernier téléchargement avant longtemps !'),
              ),
              const SizedBox(height: 10),
              FilledButton(onPressed: _saving ? null : _save, child: const Text('ENREGISTRER')),
            ]),
    );
  }
}
