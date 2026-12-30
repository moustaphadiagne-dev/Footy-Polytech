import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../theme.dart';
import '../widgets.dart';

class _Slide {
  final String big, tag, title, text;
  const _Slide(this.big, this.tag, this.title, this.text);
}

const _slides = [
  _Slide('FP', 'BIENVENUE', 'Les interclasses dans ta poche',
      'Footy Polytech suit tout le championnat des promos de l\'EPT : matchs, résultats, buteurs et classements.'),
  _Slide('1er', 'CLASSEMENTS', 'Qui domine le campus ?',
      'Le classement des promos, les meilleurs buteurs, la meilleure attaque et la meilleure défense, après chaque match.'),
  _Slide('★', 'VOTES', 'C\'est toi qui élis les héros',
      'Vote pour l\'homme du match le soir de chaque rencontre, de 20:00 à 23:55, et pour le joueur de la semaine jusqu\'au dimanche 23:59.'),
  _Slide('C', 'FANTASY', 'Compose ton équipe de rêve',
      'Choisis 5 joueurs du campus, nomme ton capitaine et gagne des points selon leurs vrais matchs.'),
];

/// Introduction en 4 pages, puis inscription ou connexion.
/// Avec [slidesOnly], seulement les pages (ouvertes depuis les réglages).
class IntroScreen extends StatefulWidget {
  final bool slidesOnly;
  const IntroScreen({super.key, this.slidesOnly = false});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  int _step = 0;

  void _next() {
    if (_step < _slides.length - 1) {
      setState(() => _step++);
    } else if (widget.slidesOnly) {
      Navigator.of(context).pop();
    } else {
      setState(() => _step = _slides.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_step >= _slides.length) {
      return _AuthForm(onBack: () => setState(() => _step = _slides.length - 1));
    }
    final s = _slides[_step];
    final last = _step == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('FOOTY POLYTECH', style: big(20))),
              TextButton(
                onPressed: widget.slidesOnly
                    ? () => Navigator.of(context).pop()
                    : () => setState(() => _step = _slides.length),
                child: Text(widget.slidesOnly ? 'Fermer' : 'Passer'),
              ),
            ]),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(28)),
                child: Stack(alignment: Alignment.center, children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: C.onInk.withValues(alpha: .25), width: 2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: C.onInk.withValues(alpha: .25), width: 2),
                    ),
                  ),
                  Text(s.big, style: big(110, color: C.onInk, height: 1)),
                  Positioned(
                    bottom: 26,
                    child: Text(s.tag, style: body(12, color: C.onInkMuted, weight: FontWeight.w800).copyWith(letterSpacing: 2)),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 20),
            Text(s.title.toUpperCase(), style: big(36)),
            const SizedBox(height: 10),
            Text(s.text, style: body(15, color: C.ink2).copyWith(height: 1.45)),
            const SizedBox(height: 20),
            Row(children: [
              for (var i = 0; i < _slides.length; i++)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  width: i == _step ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == _step ? C.ink : const Color(0xFFC9BBA0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              const Spacer(),
              SizedBox(
                width: 160,
                child: FilledButton(onPressed: _next, child: Text(last && !widget.slidesOnly ? 'C\'EST PARTI' : 'SUIVANT')),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Inscription (nom, e-mail, mot de passe, promo) ou connexion.
class _AuthForm extends StatefulWidget {
  final VoidCallback onBack;
  const _AuthForm({required this.onBack});

  @override
  State<_AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<_AuthForm> {
  bool _signup = true;
  bool _busy = false;
  String _promo = '';
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (_signup && _name.text.trim().length < 2) return toast(context, 'Écris ton prénom et ton nom.');
    if (!email.contains('@')) return toast(context, 'Adresse e-mail invalide.');
    if (password.length < 6) return toast(context, 'Le mot de passe doit faire au moins 6 caractères.');
    if (_signup && _promo.isEmpty) return toast(context, 'Choisis ta promo.');
    // Valeurs lues avant l'inscription : dès que le compte existe, cet écran est remplacé.
    final name = _name.text;
    final promo = _promo;
    setState(() => _busy = true);
    try {
      if (_signup) {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);
        await Data.createProfile(name: name, email: email, promo: promo);
        if (email.toLowerCase().endsWith('@ept.sn')) {
          await FirebaseAuth.instance.currentUser?.sendEmailVerification().catchError((_) {});
        }
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) toast(context, _authError(e));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains('@')) return toast(context, 'Écris d\'abord ton adresse e-mail ci-dessus.');
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) toast(context, 'E-mail envoyé : suis le lien pour choisir un nouveau mot de passe.');
    } on FirebaseAuthException catch (e) {
      if (mounted) toast(context, _authError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 12, 24, 24), children: [
          Align(
            alignment: Alignment.centerLeft,
            child: RoundIconButton(icon: Icons.chevron_left, label: 'Retour', onTap: widget.onBack),
          ),
          const SizedBox(height: 14),
          Text(_signup ? 'ENTRE SUR LE TERRAIN' : 'CONTENT DE TE REVOIR', style: big(36)),
          const SizedBox(height: 6),
          Text(
            _signup ? 'Crée ton compte pour voter et jouer à la Fantasy.' : 'Connecte-toi avec ton e-mail et ton mot de passe.',
            style: body(14, color: C.ink2),
          ),
          const SizedBox(height: 20),
          if (_signup) ...[
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Prénom et nom'),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Adresse e-mail',
              helperText: _signup ? 'Avec ton adresse @ept.sn, tu pourras voter pour le joueur de la semaine.' : null,
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Mot de passe (6 caractères au moins)'),
          ),
          if (_signup) ...[
            const SizedBox(height: 18),
            Text('Ta promo', style: body(13, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            PromoPicker(value: _promo, onChanged: (p) => setState(() => _promo = p)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: C.onInk, strokeWidth: 2.5))
                : Text(_signup ? 'CRÉER MON COMPTE' : 'SE CONNECTER'),
          ),
          const SizedBox(height: 8),
          if (!_signup) TextButton(onPressed: _forgot, child: const Text('Mot de passe oublié ?')),
          TextButton(
            onPressed: () => setState(() => _signup = !_signup),
            child: Text(_signup ? 'Déjà inscrit ? Se connecter' : 'Pas encore de compte ? S\'inscrire'),
          ),
        ]),
      ),
    );
  }
}

String _authError(FirebaseAuthException e) {
  switch (e.code) {
    case 'email-already-in-use':
      return 'Cette adresse a déjà un compte : connecte-toi.';
    case 'invalid-email':
      return 'Adresse e-mail invalide.';
    case 'weak-password':
      return 'Mot de passe trop faible : 6 caractères au moins.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'E-mail ou mot de passe incorrect.';
    case 'too-many-requests':
      return 'Trop d\'essais. Patiente quelques minutes.';
    case 'network-request-failed':
      return 'Pas de connexion internet.';
    case 'operation-not-allowed':
    case 'configuration-not-found':
      return 'La connexion par e-mail n\'est pas activée dans Firebase (voir le guide, étape 2).';
    default:
      return 'Connexion impossible (code : ${e.code}).';
  }
}

/// Six boutons : TC 1 à DIC 3, et Autre.
class PromoPicker extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final bool withOther;
  const PromoPicker({super.key, required this.value, required this.onChanged, this.withOther = true});

  @override
  Widget build(BuildContext context) {
    final list = withOther ? promoChoices : promoCodes;
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.4,
      children: [
        for (final p in list)
          Semantics(
            button: true,
            selected: p == value,
            child: GestureDetector(
              onTap: () => onChanged(p),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p == value ? C.ink : C.card,
                  border: Border.all(color: C.ink, width: 2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(promoLabel(p), style: big(17, color: p == value ? C.onInk : C.ink)),
              ),
            ),
          ),
      ],
    );
  }
}

/// Compte créé mais profil absent (inscription interrompue) : on complète nom et promo.
class CompleteProfileScreen extends StatefulWidget {
  final String email;
  const CompleteProfileScreen({super.key, required this.email});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _name = TextEditingController();
  String _promo = '';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          Text('DERNIÈRE ÉTAPE', style: big(36)),
          const SizedBox(height: 6),
          Text('Indique ton nom et ta promo pour finir ton inscription.', style: body(14, color: C.ink2)),
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Prénom et nom'),
          ),
          const SizedBox(height: 18),
          PromoPicker(value: _promo, onChanged: (p) => setState(() => _promo = p)),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () {
              if (_name.text.trim().length < 2) return toast(context, 'Écris ton prénom et ton nom.');
              if (_promo.isEmpty) return toast(context, 'Choisis ta promo.');
              run(context, () => Data.createProfile(name: _name.text, email: widget.email, promo: _promo));
            },
            child: const Text('TERMINER'),
          ),
          TextButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Se déconnecter')),
        ]),
      ),
    );
  }
}
