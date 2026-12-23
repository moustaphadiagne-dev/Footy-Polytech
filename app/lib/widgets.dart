import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

/// Carte claire (beige) ou noire, coins arrondis.
class Panel extends StatelessWidget {
  final Widget child;
  final bool dark;
  final bool outlined;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  const Panel({
    super.key,
    required this.child,
    this.dark = false,
    this.outlined = false,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? C.ink : C.card,
        borderRadius: BorderRadius.circular(radius),
        border: outlined ? Border.all(color: C.ink, width: 2) : null,
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(borderRadius: BorderRadius.circular(radius), onTap: onTap, child: box),
    );
  }
}

/// Petit libellé en capitales espacées (« JOUEUR DE LA SEMAINE »).
class Kicker extends StatelessWidget {
  final String text;
  final Color color;
  const Kicker(this.text, {super.key, this.color = C.muted});
  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: body(11, color: color, weight: FontWeight.w800).copyWith(letterSpacing: 1.4));
}

/// Titre de section en Anton.
class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
        child: Text(text.toUpperCase(), style: big(20)),
      );
}

/// En-tête d'écran : grand titre, sous-titre, bouton retour facultatif et actions à droite.
class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool back;
  final List<Widget> actions;
  const ScreenHeader({super.key, required this.title, this.subtitle, this.back = false, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
      child: Row(children: [
        if (back) ...[
          RoundIconButton(icon: Icons.chevron_left, label: 'Retour', onTap: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title.toUpperCase(), style: big(28)),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!.toUpperCase(), style: body(12, color: C.muted, weight: FontWeight.w600).copyWith(letterSpacing: .5)),
            ],
          ]),
        ),
        ...actions,
      ]),
    );
  }
}

/// Bouton rond cerclé de noir (retour, cloche).
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const RoundIconButton({super.key, required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.ink, width: 2)),
          child: Icon(icon, size: 22, color: C.ink),
        ),
      ),
    );
  }
}

/// Onglets noirs : l'onglet choisi est beige.
class PillTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final bool anton;
  const PillTabs({super.key, required this.labels, required this.index, required this.onChanged, this.anton = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              selected: i == index,
              button: true,
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index ? C.bg : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: anton
                        ? big(14, color: i == index ? C.ink : C.onInk)
                        : body(13, color: i == index ? C.ink : C.onInk, weight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Blason d'une promo : son logo s'il existe dans assets/logos, sinon son nom.
class PromoShield extends StatelessWidget {
  final String promo;
  final double width;
  final bool light; // blason beige sur fond noir
  const PromoShield({super.key, required this.promo, this.width = 72, this.light = false});

  @override
  Widget build(BuildContext context) {
    final h = width * 1.14;
    final fallback = ClipPath(
      clipper: _ShieldClipper(),
      child: Container(
        width: width,
        height: h,
        color: light ? C.bg : C.ink,
        alignment: Alignment.center,
        padding: EdgeInsets.only(bottom: h * .14),
        child: FittedBox(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(promoLabel(promo), style: big(width * .34, color: light ? C.ink : C.onInk)),
          ),
        ),
      ),
    );
    if (!promoCodes.contains(promo)) return fallback;
    return SizedBox(
      width: width,
      height: h,
      child: Image.asset(
        'assets/logos/${promo.toLowerCase()}.png',
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

class _ShieldClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height * .7)
    ..lineTo(s.width / 2, s.height)
    ..lineTo(0, s.height * .7)
    ..close();
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Miniature de maillot : corps noir, épaules et col jaunes, nom de la promo sur la poitrine.
class Jersey extends StatelessWidget {
  final String promo;
  final double size;
  const Jersey({super.key, required this.promo, this.size = 58});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _JerseyPainter())),
        Positioned(
          left: 0,
          right: 0,
          top: size * .42,
          child: Text(promoLabel(promo), textAlign: TextAlign.center, style: big(size * .22, color: C.gold, height: 1)),
        ),
      ]),
    );
  }
}

class _JerseyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 58;
    Offset p(double x, double y) => Offset(x * k, y * k);
    final body = Path()
      ..moveTo(p(19, 3).dx, p(19, 3).dy)
      ..lineTo(p(8, 8).dx, p(8, 8).dy)
      ..lineTo(p(1, 20).dx, p(1, 20).dy)
      ..lineTo(p(10, 26).dx, p(10, 26).dy)
      ..lineTo(p(13, 22).dx, p(13, 22).dy)
      ..lineTo(p(13, 56).dx, p(13, 56).dy)
      ..lineTo(p(45, 56).dx, p(45, 56).dy)
      ..lineTo(p(45, 22).dx, p(45, 22).dy)
      ..lineTo(p(48, 26).dx, p(48, 26).dy)
      ..lineTo(p(57, 20).dx, p(57, 20).dy)
      ..lineTo(p(50, 8).dx, p(50, 8).dy)
      ..lineTo(p(39, 3).dx, p(39, 3).dy)
      ..quadraticBezierTo(p(29, 12).dx, p(29, 12).dy, p(19, 3).dx, p(19, 3).dy)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFF111111));
    canvas.drawPath(
        body,
        Paint()
          ..color = C.gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 * k
          ..strokeJoin = StrokeJoin.round);
    final gold = Paint()..color = C.gold;
    final left = Path()
      ..moveTo(p(19, 3).dx, p(19, 3).dy)
      ..lineTo(p(8, 8).dx, p(8, 8).dy)
      ..lineTo(p(1, 20).dx, p(1, 20).dy)
      ..lineTo(p(10, 26).dx, p(10, 26).dy)
      ..lineTo(p(13, 22).dx, p(13, 22).dy)
      ..lineTo(p(14, 15).dx, p(14, 15).dy)
      ..quadraticBezierTo(p(16, 9).dx, p(16, 9).dy, p(21, 7).dx, p(21, 7).dy)
      ..close();
    final right = Path()
      ..moveTo(p(39, 3).dx, p(39, 3).dy)
      ..lineTo(p(50, 8).dx, p(50, 8).dy)
      ..lineTo(p(57, 20).dx, p(57, 20).dy)
      ..lineTo(p(48, 26).dx, p(48, 26).dy)
      ..lineTo(p(45, 22).dx, p(45, 22).dy)
      ..lineTo(p(44, 15).dx, p(44, 15).dy)
      ..quadraticBezierTo(p(42, 9).dx, p(42, 9).dy, p(37, 7).dx, p(37, 7).dy)
      ..close();
    canvas.drawPath(left, gold);
    canvas.drawPath(right, gold);
    final band = Paint()
      ..color = const Color(0xFF111111)
      ..strokeWidth = 2.4 * k
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p(3, 18), p(11, 23), band);
    canvas.drawLine(p(55, 18), p(47, 23), band);
    final collar = Path()
      ..moveTo(p(21, 4).dx, p(21, 4).dy)
      ..lineTo(p(29, 15).dx, p(29, 15).dy)
      ..lineTo(p(37, 4).dx, p(37, 4).dy);
    canvas.drawPath(
        collar,
        Paint()
          ..color = C.gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * k
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Case de statistique : grand chiffre et libellé.
class StatCell extends StatelessWidget {
  final String value;
  final String label;
  final bool dark;
  const StatCell(this.value, this.label, {super.key, this.dark = false});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: dark ? Colors.transparent : C.card,
        border: dark ? Border.all(color: C.inkBorder) : null,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(children: [
        FittedBox(child: Text(value, style: big(22, color: dark ? C.onInk : C.ink))),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: body(11, color: dark ? C.onInkMuted : C.muted)),
      ]),
    );
  }
}

/// Étiquette (« OUVERT », « À SAISIR », « VALIDÉ »).
class Tag extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  final bool outlined;
  const Tag(this.text, {super.key, this.bg = C.ink, this.fg = C.onInk, this.outlined = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: outlined ? Colors.transparent : bg,
          border: outlined ? Border.all(color: C.ink, width: 1.5) : null,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(text, style: body(11, color: outlined ? C.ink : fg, weight: FontWeight.w800)),
      );
}

/// Pastille ronde avec les initiales.
class Avatar extends StatelessWidget {
  final String name;
  final double size;
  const Avatar(this.name, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: C.ink, shape: BoxShape.circle),
        child: Text(initials(name), style: body(size * .32, color: C.onInk, weight: FontWeight.w800)),
      );
}

/// Message quand une liste est vide.
class Empty extends StatelessWidget {
  final String text;
  const Empty(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Text(text, textAlign: TextAlign.center, style: body(14, color: C.muted)),
      );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator(color: C.ink)),
      );
}

void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Lance une action et affiche un message clair si elle échoue.
Future<bool> run(BuildContext context, Future<void> Function() action, {String? done}) async {
  try {
    await action();
    if (context.mounted && done != null) toast(context, done);
    return true;
  } catch (e) {
    if (context.mounted) toast(context, friendlyError(e));
    return false;
  }
}

String friendlyError(Object e) {
  final s = '$e';
  if (s.contains('permission-denied')) return 'Action refusée : tu n\'as pas les droits, ou le délai est passé.';
  if (s.contains('unavailable') || s.contains('network')) return 'Pas de connexion internet. Réessaie dans un instant.';
  if (e is StateError) return e.message;
  return 'Une erreur est survenue. Réessaie.';
}
