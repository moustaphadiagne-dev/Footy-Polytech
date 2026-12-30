import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../services/push.dart';
import '../theme.dart';
import '../widgets.dart';
import 'feedback_screen.dart';
import 'polls.dart';
import 'intro_screen.dart';

class SettingsScreen extends StatefulWidget {
  final UserProfile me;
  const SettingsScreen({super.key, required this.me});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _rappels = widget.me.notifRappels;
  late bool _promoNotif = widget.me.notifPromo;
  late String _promo = widget.me.promo;

  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Supprimer mon compte ?'),
        content: const Text('Ton profil et ton équipe fantasy seront effacés. Tes votes déjà comptés restent anonymes.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final user = FirebaseAuth.instance.currentUser;
      await Push.unsubscribeAll();
      await Data.fantasy(Data.uid).delete();
      await fs.collection('feedback').doc(Data.uid).delete();
      await userRef(Data.uid).delete();
      await user?.delete();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      toast(context,
          e.code == 'requires-recent-login' ? 'Par sécurité, déconnecte-toi, reconnecte-toi, puis recommence.' : 'Suppression impossible.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          const ScreenHeader(title: 'Réglages', back: true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Panel(
                child: Row(children: [
                  Avatar(widget.me.name),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(widget.me.name, style: body(15, weight: FontWeight.w700)),
                      Text(widget.me.email, style: body(12, color: C.muted)),
                    ]),
                  ),
                  if (widget.me.isStaff) Tag(widget.me.isAdmin ? 'ADMIN' : 'RESPONSABLE'),
                ]),
              ),
              if (!kIsWeb) ...[
              const SectionTitle('Notifications'),
              Panel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  SwitchListTile(
                    title: Text('Rappels', style: body(14, weight: FontWeight.w700)),
                    subtitle: Text('La veille des matchs et le dimanche pour le vote', style: body(12, color: C.muted)),
                    value: _rappels,
                    onChanged: (v) {
                      setState(() => _rappels = v);
                      run(context, () => Data.updateProfile({'notifRappels': v}));
                    },
                  ),
                  SwitchListTile(
                    title: Text('Matchs de ma promo', style: body(14, weight: FontWeight.w700)),
                    subtitle: Text('1 heure avant chaque match de ta promo', style: body(12, color: C.muted)),
                    value: _promoNotif,
                    onChanged: (v) {
                      setState(() => _promoNotif = v);
                      run(context, () => Data.updateProfile({'notifPromo': v}));
                    },
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                child: Text('Les scores, les nouveaux matchs et l\'ouverture des votes arrivent toujours.', style: body(12, color: C.muted)),
              ),
              ],
              const SectionTitle('Ma promo'),
              PromoPicker(
                value: _promo,
                onChanged: (p) {
                  setState(() => _promo = p);
                  run(context, () => Data.updateProfile({'promo': p}), done: 'Promo mise à jour.');
                },
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => FeedbackSheet.show(context, widget.me),
                child: const Text('DONNER MON AVIS'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => openCurrentPoll(context),
                child: const Text('PARTICIPER AU SONDAGE EN COURS'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const IntroScreen(slidesOnly: true))),
                child: const Text('Découvrir Footy Polytech'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () async {
                  await Push.unsubscribeAll();
                  await FirebaseAuth.instance.signOut();
                  if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                },
                child: const Text('Se déconnecter'),
              ),
              const SizedBox(height: 10),
              TextButton(onPressed: _deleteAccount, child: const Text('Supprimer mon compte')),
            ]),
          ),
        ]),
      ),
    );
  }
}
