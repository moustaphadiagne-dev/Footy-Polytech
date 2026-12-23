import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';

/// Réservé à l'administrateur : nommer ou retirer des responsables.
class ResponsablesScreen extends StatefulWidget {
  final UserProfile me;
  const ResponsablesScreen({super.key, required this.me});

  @override
  State<ResponsablesScreen> createState() => _ResponsablesScreenState();
}

class _ResponsablesScreenState extends State<ResponsablesScreen> {
  final _search = TextEditingController();
  List<UserProfile>? _results;
  bool _searching = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final email = _search.text.trim();
    if (!email.contains('@')) return toast(context, 'Écris l\'adresse e-mail complète de l\'étudiant.');
    setState(() => _searching = true);
    try {
      final r = await Data.findUserByEmail(email);
      if (mounted) setState(() => _results = r);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _setRole(UserProfile u, String role) async {
    final ok = await run(context, () => Data.setRole(u, role, widget.me.name),
        done: role.isEmpty ? '${u.name} n\'est plus responsable.' : '${u.name} est maintenant responsable.');
    if (ok && mounted) await _find();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          const ScreenHeader(title: 'Les responsables', subtitle: 'Réservé à l\'administrateur', back: true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Nommer un nouveau responsable', style: body(13, weight: FontWeight.w700)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    onSubmitted: (_) => _find(),
                    decoration: const InputDecoration(labelText: 'E-mail de l\'étudiant', prefixIcon: Icon(Icons.search)),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 96,
                  child: FilledButton(onPressed: _searching ? null : _find, child: const Text('CHERCHER')),
                ),
              ]),
              const SizedBox(height: 10),
              if (_results != null && _results!.isEmpty)
                const Empty('Aucun compte avec cette adresse. L\'étudiant doit d\'abord s\'inscrire dans l\'app.'),
              for (final u in _results ?? const <UserProfile>[]) ...[
                Panel(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Avatar(u.name, size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(u.name, style: body(14, weight: FontWeight.w700)),
                        Text('${u.email} · ${promoLabel(u.promo)}', style: body(12, color: C.muted)),
                      ]),
                    ),
                    if (u.isAdmin)
                      const Tag('ADMIN')
                    else if (u.isStaff)
                      const Tag('RESPONSABLE', outlined: true)
                    else
                      SizedBox(
                        width: 100,
                        height: 40,
                        child: FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 40), textStyle: body(13, weight: FontWeight.w700)),
                          onPressed: () => _setRole(u, 'responsable'),
                          child: const Text('Nommer'),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 8),
              ],
              const SectionTitle('Responsables actuels'),
              StreamBuilder<List<UserProfile>>(
                stream: Data.staff(),
                builder: (context, snap) {
                  if (!snap.hasData) return const Loading();
                  final list = snap.data!..sort((a, b) => (a.isAdmin ? 0 : 1).compareTo(b.isAdmin ? 0 : 1));
                  return Column(children: [
                    for (final u in list) ...[
                      Panel(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          Avatar(u.name, size: 40),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(u.uid == widget.me.uid ? '${u.name} (toi)' : u.name, style: body(14, weight: FontWeight.w700)),
                              Text(u.isAdmin ? 'Administrateur · tous les droits' : '${promoLabel(u.promo)} · responsable',
                                  style: body(12, color: C.muted)),
                            ]),
                          ),
                          if (u.isAdmin)
                            const Tag('ADMIN')
                          else
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                              onPressed: () => _setRole(u, ''),
                              child: const Text('Retirer'),
                            ),
                        ]),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ]);
                },
              ),
              Panel(
                dark: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Kicker('Bon à savoir', color: C.onInkMuted),
                  const SizedBox(height: 6),
                  Text(
                    'Un responsable peut programmer et saisir des matchs, et gérer les effectifs. '
                    'En revanche, il ne peut pas nommer d\'autres responsables. Évite de lui confier un match de sa propre promo.',
                    style: body(13, color: C.onInk).copyWith(height: 1.45),
                  ),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
