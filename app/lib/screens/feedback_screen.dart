import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';
import 'polls.dart';

/// Compte le temps passé dans l'app (au premier plan) et propose de donner son avis
/// après 30 minutes d'utilisation. « Plus tard » repousse d'une heure, 3 demandes au plus.
class UsageTracker with WidgetsBindingObserver {
  UsageTracker(this.context, this.me);
  final BuildContext context;
  final UserProfile Function() me;

  static const firstAskMinutes = 30;
  static const laterMinutes = 60;
  static const maxAsks = 3;

  Timer? _timer;
  bool _active = true;
  bool _showing = false;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
  }

  void stop() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _active = state == AppLifecycleState.resumed;

  static Future<int> minutesUsed() async => (await SharedPreferences.getInstance()).getInt('usage_min') ?? 0;

  Future<void> _tick() async {
    if (!_active || _showing) return;
    final prefs = await SharedPreferences.getInstance();
    final used = (prefs.getInt('usage_min') ?? 0) + 1;
    await prefs.setInt('usage_min', used);
    if (prefs.getBool('fb_done') ?? false) return;
    final asks = prefs.getInt('fb_asks') ?? 0;
    final next = prefs.getInt('fb_next') ?? firstAskMinutes;
    if (asks >= maxAsks || used < next || !context.mounted) return;
    _showing = true;
    await prefs.setInt('fb_asks', asks + 1);
    final sent = await FeedbackSheet.show(context, me(), auto: true);
    if (!sent) await prefs.setInt('fb_next', used + laterMinutes);
    _showing = false;
  }
}

/// Fenêtre « Ton avis compte » : une note et deux questions.
class FeedbackSheet extends StatefulWidget {
  const FeedbackSheet({super.key, required this.me, required this.auto});
  final UserProfile me;
  final bool auto;

  /// Renvoie true si l'avis a été envoyé.
  static Future<bool> show(BuildContext context, UserProfile me, {bool auto = false}) async {
    final r = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FeedbackSheet(me: me, auto: auto),
    );
    return r == true;
  }

  @override
  State<FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<FeedbackSheet> {
  int _rating = 0;
  final _likes = TextEditingController();
  final _wants = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _likes.dispose();
    _wants.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_rating == 0) return toast(context, 'Choisis une note de 1 à 5.');
    setState(() => _saving = true);
    final ok = await run(context, () async {
      await Data.sendFeedback(
        rating: _rating,
        likes: _likes.text,
        wants: _wants.text,
        me: widget.me,
        minutes: await UsageTracker.minutesUsed(),
        platform: kIsWeb ? 'web' : 'android',
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('fb_done', true);
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Navigator.pop(context, true);
      toast(context, 'Merci pour ton avis !');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('TON AVIS COMPTE', style: big(24)),
          const SizedBox(height: 4),
          Text(
              widget.auto
                  ? 'Tu utilises Footy Polytech depuis un moment. Aide-nous à l\'améliorer, ça prend 30 secondes.'
                  : 'Dis-nous ce que tu penses de l\'app. Tu peux modifier ton avis quand tu veux.',
              style: body(13, color: C.muted)),
          const SizedBox(height: 14),
          Text('Ta note', style: body(13, weight: FontWeight.w800)),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                tooltip: '$i sur 5',
                iconSize: 38,
                onPressed: () => setState(() => _rating = i),
                icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded, color: i <= _rating ? C.gold : C.muted),
              ),
          ]),
          const SizedBox(height: 8),
          TextField(
            controller: _likes,
            maxLength: 500,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Qu\'est-ce que tu aimes ?', counterText: ''),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _wants,
            maxLength: 500,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Qu\'est-ce qu\'il faudrait ajouter ou changer ?', counterText: ''),
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: _saving ? null : _send, child: const Text('ENVOYER')),
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Plus tard')),
        ]),
      ),
    );
  }
}

/// Espace administrateur : tous les avis reçus.
class FeedbackListScreen extends StatelessWidget {
  const FeedbackListScreen({super.key, required this.me});
  final UserProfile me;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: Data.feedbacks(),
          builder: (context, snap) {
            final list = snap.data ?? const <Map<String, dynamic>>[];
            final avg = list.isEmpty ? 0.0 : list.fold<int>(0, (a, f) => a + asInt(f['rating'])) / list.length;
            return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              const ScreenHeader(title: 'Avis des utilisateurs', back: true),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  PollsAdminSection(me: me),
                  const SizedBox(height: 18),
                  Text('AVIS', style: big(22)),
                  const SizedBox(height: 8),
                  if (!snap.hasData) const Loading(),
                  if (snap.hasData && list.isEmpty) const Empty('Aucun avis pour l\'instant. La demande s\'affiche après 30 minutes d\'utilisation.'),
                  if (list.isNotEmpty) ...[
                    Panel(
                      dark: true,
                      child: Row(children: [
                        Expanded(child: StatCell(avg.toStringAsFixed(1).replaceAll('.', ','), 'note moyenne / 5', dark: true)),
                        const SizedBox(width: 8),
                        Expanded(child: StatCell('${list.length}', 'avis reçus', dark: true)),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    for (final f in list) ...[
                      Panel(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(
                              child: Text('${asStr(f['name'])} · ${promoLabel(asStr(f['promo']))}',
                                  style: body(14, weight: FontWeight.w800)),
                            ),
                            for (var i = 1; i <= 5; i++)
                              Icon(i <= asInt(f['rating']) ? Icons.star_rounded : Icons.star_outline_rounded, size: 18, color: C.gold),
                          ]),
                          Text(
                              '${asDate(f['updatedAt']) == null ? '' : '${dateTimeLabel(asDate(f['updatedAt'])!)} · '}'
                              '${asInt(f['minutes'])} min d\'utilisation · ${asStr(f['platform'])}',
                              style: body(11, color: C.muted)),
                          if (asStr(f['likes']).isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text('Aime', style: body(11, color: C.muted, weight: FontWeight.w800)),
                            Text(asStr(f['likes']), style: body(13)),
                          ],
                          if (asStr(f['wants']).isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text('À ajouter ou changer', style: body(11, color: C.muted, weight: FontWeight.w800)),
                            Text(asStr(f['wants']), style: body(13)),
                          ],
                        ]),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ]),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
