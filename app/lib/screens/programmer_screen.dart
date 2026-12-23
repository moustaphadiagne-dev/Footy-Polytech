import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';

/// Programmer un nouveau match, ou modifier un match pas encore joué (report).
class ProgrammerScreen extends StatefulWidget {
  final UserProfile me;
  final Game? match;
  const ProgrammerScreen({super.key, required this.me, this.match});

  @override
  State<ProgrammerScreen> createState() => _ProgrammerScreenState();
}

class _ProgrammerScreenState extends State<ProgrammerScreen> {
  late String _home = widget.match?.home ?? '';
  late String _away = widget.match?.away ?? '';
  late DateTime _date = widget.match?.kickoff ?? _nextSaturday();
  late TimeOfDay _time = TimeOfDay(hour: widget.match?.kickoff.hour ?? 17, minute: widget.match?.kickoff.minute ?? 0);
  late final _field = TextEditingController(text: widget.match?.field ?? 'Terrain Abdoulaye Fadiga');
  late final _round = TextEditingController(text: widget.match == null ? '' : '${widget.match!.round}');
  late String _refUid = widget.match?.refereeUid ?? '';
  late String _refName = widget.match?.refereeName ?? '';
  bool _saving = false;
  bool _done = false;

  static DateTime _nextSaturday() {
    final now = nowSn();
    final d = DateTime.utc(now.year, now.month, now.day);
    return d.add(Duration(days: (DateTime.saturday - d.weekday + 7) % 7));
  }

  @override
  void dispose() {
    _field.dispose();
    _round.dispose();
    super.dispose();
  }

  DateTime get _kickoff => DateTime.utc(_date.year, _date.month, _date.day, _time.hour, _time.minute);

  Future<void> _save() async {
    if (_home.isEmpty || _away.isEmpty) return toast(context, 'Choisis les deux équipes.');
    if (_home == _away) return toast(context, 'Une promo ne peut pas jouer contre elle-même.');
    final round = int.tryParse(_round.text.trim()) ?? 0;
    if (round < 1) return toast(context, 'Indique le numéro de la journée (1, 2, 3…).');
    setState(() => _saving = true);
    final ok = await run(
      context,
      () => Data.saveMatch(
        id: widget.match?.id,
        home: _home,
        away: _away,
        kickoff: _kickoff,
        field: _field.text,
        round: round,
        refereeUid: _refUid,
        refereeName: _refName,
        byName: widget.me.name,
      ),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _done = ok;
    });
  }

  Future<void> _delete() async {
    final m = widget.match;
    if (m == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Supprimer ${m.title} ?'),
        content: const Text('Le match disparaît du calendrier. À utiliser seulement pour une erreur de saisie.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final deleted = await run(context, () => Data.deleteMatch(m, widget.me.name), done: 'Match supprimé.');
    if (deleted && mounted) Navigator.of(context).pop();
  }

  Widget _teamPicker(String label, String value, String other, ValueChanged<String> onPick) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: body(13, weight: FontWeight.w700)),
      const SizedBox(height: 8),
      Row(children: [
        for (final p in promoCodes)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Semantics(
                button: true,
                selected: p == value,
                child: GestureDetector(
                  onTap: p == other ? null : () => onPick(p),
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p == value ? C.ink : (p == other ? Colors.transparent : C.card),
                      border: Border.all(color: p == other ? const Color(0xFFC9BBA0) : C.ink, width: 2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(promoLabel(p),
                        style: big(14, color: p == value ? C.onInk : (p == other ? const Color(0xFF8A7F6C) : C.ink))),
                  ),
                ),
              ),
            ),
          ),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.match != null;
    if (_done) {
      return Scaffold(
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            ScreenHeader(title: editing ? 'Match modifié' : 'Match publié', back: true),
            Panel(
              dark: true,
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                const Icon(Icons.check_circle_outline, size: 48, color: C.onInk),
                const SizedBox(height: 10),
                Text('${promoLabel(_home)} – ${promoLabel(_away)}', style: big(26, color: C.onInk)),
                const SizedBox(height: 6),
                Text('${dateTimeLabel(_kickoff)}${_field.text.trim().isEmpty ? '' : ' · ${_field.text.trim()}'}',
                    textAlign: TextAlign.center, style: body(13, color: C.onInkMuted)),
                const SizedBox(height: 6),
                Text(
                  editing
                      ? 'Si la date a changé, tout le monde sera prévenu au prochain passage du robot (30 min au plus).'
                      : 'Tout le monde sera prévenu au prochain passage du robot (30 min au plus).',
                  textAlign: TextAlign.center,
                  style: body(13, color: C.onInkMuted),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Retour à l\'espace responsable')),
          ]),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          ScreenHeader(title: editing ? 'Modifier le match' : 'Programmer un match', back: true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _teamPicker('Équipe à domicile', _home, _away, (p) => setState(() => _home = p)),
              const SizedBox(height: 14),
              _teamPicker('Équipe à l\'extérieur', _away, _home, (p) => setState(() => _away = p)),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(dayLabel(_date)),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime.utc(2025),
                        lastDate: DateTime.utc(2030),
                      );
                      if (d != null) setState(() => _date = DateTime.utc(d.year, d.month, d.day));
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text('${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}'),
                    onPressed: () async {
                      final t = await showTimePicker(context: context, initialTime: _time);
                      if (t != null) setState(() => _time = t);
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(controller: _field, decoration: const InputDecoration(labelText: 'Terrain')),
              const SizedBox(height: 12),
              TextField(
                controller: _round,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Journée (1, 2, 3…)'),
              ),
              const SizedBox(height: 12),
              StreamBuilder<List<UserProfile>>(
                stream: Data.staff(),
                builder: (context, snap) {
                  final staff = snap.data ?? const <UserProfile>[];
                  final items = <DropdownMenuItem<String>>[
                    const DropdownMenuItem(value: '', child: Text('Pas encore choisi')),
                    for (final u in staff)
                      DropdownMenuItem(value: u.uid, child: Text('${u.name}${u.hasPromoTeam ? ' · ${promoLabel(u.promo)}' : ''}')),
                  ];
                  final value = items.any((i) => i.value == _refUid) ? _refUid : '';
                  return DropdownButtonFormField<String>(
                    initialValue: value,
                    decoration: const InputDecoration(labelText: 'Responsable du match'),
                    items: items,
                    onChanged: (v) {
                      final u = staff.where((s) => s.uid == v).toList();
                      setState(() {
                        _refUid = v ?? '';
                        _refName = u.isEmpty ? '' : u.first.name;
                      });
                    },
                  );
                },
              ),
              const SizedBox(height: 14),
              Panel(
                dark: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Kicker(editing ? 'Si la date change' : 'Notification envoyée à tous', color: C.onInkMuted),
                  const SizedBox(height: 6),
                  Text(
                    _home.isEmpty || _away.isEmpty
                        ? 'Choisis les deux équipes.'
                        : '${editing ? 'Match reporté' : 'Nouveau match'} : ${promoLabel(_home)} – ${promoLabel(_away)}, ${dateTimeLabel(_kickoff)}.',
                    style: body(15, color: C.onInk, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text('Puis rappel la veille à 19:00, et 1 h avant pour les deux promos.', style: body(12, color: C.onInkMuted)),
                ]),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(editing ? 'ENREGISTRER LES CHANGEMENTS' : 'PUBLIER LE MATCH'),
              ),
              if (editing && widget.me.isAdmin) ...[
                const SizedBox(height: 8),
                TextButton(onPressed: _delete, child: const Text('Supprimer ce match')),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}
