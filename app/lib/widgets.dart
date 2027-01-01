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
/// Panneau d'alerte façon Fantasy PL : jaune = incertain ou indisponible, rouge = blessé.
class StatusSign extends StatelessWidget {
  final String status;
  final double size;
  const StatusSign(this.status, {super.key, this.size = 18});

  static Color colorOf(String status) => status == 'blesse' ? const Color(0xFFD7261E) : const Color(0xFFF5C518);

  @override
  Widget build(BuildContext context) {
    if (status != 'indispo' && status != 'blesse') return const SizedBox.shrink();
    return Semantics(
      label: status == 'blesse' ? 'Blessé' : 'Incertain ou indisponible',
      child: SizedBox(width: size, height: size, child: CustomPaint(painter: _SignPainter(colorOf(status), status == 'blesse'))),
    );
  }
}

class _SignPainter extends CustomPainter {
  final Color color;
  final bool red;
  _SignPainter(this.color, this.red);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final r = w * .12;
    final tri = Path()
      ..moveTo(w / 2, h * .1)
      ..lineTo(w * .93, h * .88)
      ..lineTo(w * .07, h * .88)
      ..close();
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = r;
    canvas.drawPath(tri, stroke..color = const Color(0xFF121212));
    canvas.drawPath(tri, Paint()..color = color);
    canvas.drawPath(tri, Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = r * .55
      ..color = color);
    final ink = red ? Colors.white : const Color(0xFF121212);
    final bar = Paint()
      ..color = ink
      ..strokeWidth = w * .13
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w / 2, h * .38), Offset(w / 2, h * .6), bar);
    canvas.drawCircle(Offset(w / 2, h * .75), w * .072, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(covariant _SignPainter old) => old.color != color;
}

/// Couleurs et motifs du maillot de chaque promo (d'après les vrais maillots).
class JerseyStyle {
  final Color body, sleeve, collar, text, outline;
  final Color? yoke, lower, cuff, sleeveStripe, piping, shoulder3, side, collarTrim;
  final bool vNeck;
  const JerseyStyle({
    required this.body,
    required this.sleeve,
    required this.collar,
    required this.text,
    required this.outline,
    this.yoke,
    this.lower,
    this.cuff,
    this.sleeveStripe,
    this.piping,
    this.shoulder3,
    this.side,
    this.collarTrim,
    this.vNeck = false,
  });
}

const _blanc = Color(0xFFF4F4F0);
const jerseyStyles = <String, JerseyStyle>{
  // 54e : maillot vert, épaules blanches (en attendant un maillot de promo).
  'TC1': JerseyStyle(
      body: Color(0xFF5BCB3A), sleeve: Color(0xFF5BCB3A), yoke: _blanc,
      collar: Color(0xFF3E9A28), text: Color(0xFF14401A), outline: Color(0xFF14401A)),
  // 53e Domingo : corps noir, haut et manches blancs, bandes noires, liseré doré, col V.
  'TC2': JerseyStyle(
      body: Color(0xFF121212), sleeve: _blanc, yoke: _blanc, cuff: Color(0xFF121212),
      sleeveStripe: Color(0xFF121212), piping: Color(0xFFC9A54A), collar: Color(0xFF121212),
      vNeck: true, text: Color(0xFFD4AF37), outline: Color(0xFF121212)),
  // 52e : gris avec le bas en diagonale noire, trois bandes jaunes sur les épaules.
  'DIC1': JerseyStyle(
      body: Color(0xFFA3A3A0), sleeve: Color(0xFFA3A3A0), lower: Color(0xFF161616),
      shoulder3: Color(0xFFF2C51F), cuff: Color(0xFF161616), collar: Color(0xFF161616),
      text: Color(0xFFF2C51F), outline: Color(0xFF161616)),
  // 51e : corps sable, haut et manches blancs, col V.
  'DIC2': JerseyStyle(
      body: Color(0xFFCDB080), sleeve: Color(0xFFF4F1EA), yoke: Color(0xFFF4F1EA),
      collar: Color(0xFFB89A68), vNeck: true, text: Color(0xFF4A3518), outline: Color(0xFF6B5530)),
  // 50e : noir, manches gris foncé, touches roses.
  'DIC3': JerseyStyle(
      body: Color(0xFF141414), sleeve: Color(0xFF2A2A2A), collar: Color(0xFF141414),
      collarTrim: Color(0xFFFF4FA3), side: Color(0xFFFF4FA3), cuff: Color(0xFFFF4FA3),
      text: Color(0xFFFF4FA3), outline: Color(0xFF0A0A0A)),
};

/// Maillot noir et or par défaut (promo inconnue).
const _defaultJersey = JerseyStyle(
    body: Color(0xFF111111), sleeve: Color(0xFFE9C53A), cuff: Color(0xFF111111),
    collar: Color(0xFFE9C53A), vNeck: true, text: Color(0xFFE9C53A), outline: Color(0xFFE9C53A));

class Jersey extends StatelessWidget {
  final String promo;
  final double size;
  final String? label; // texte sur la poitrine (par défaut la promo, ou le numéro dans les compos)
  const Jersey({super.key, required this.promo, this.size = 58, this.label});

  @override
  Widget build(BuildContext context) {
    final style = jerseyStyles[promo] ?? _defaultJersey;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _JerseyPainter(style))),
        Positioned(
          left: 0,
          right: 0,
          top: size * .42,
          child: Text(label ?? promoLabel(promo),
              textAlign: TextAlign.center, style: big(label != null ? size * .3 : size * .22, color: style.text, height: 1)),
        ),
      ]),
    );
  }
}

class _JerseyPainter extends CustomPainter {
  final JerseyStyle s;
  _JerseyPainter(this.s);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 58;
    canvas.save();
    canvas.scale(k, k);

    Path poly(List<List<double>> pts) {
      final path = Path()..moveTo(pts[0][0], pts[0][1]);
      for (final q in pts.skip(1)) {
        path.lineTo(q[0], q[1]);
      }
      return path;
    }

    final body = poly([[19, 3], [8, 8], [1, 20], [10, 26], [13, 22], [13, 56], [45, 56], [45, 22], [48, 26], [57, 20], [50, 8], [39, 3]])
      ..quadraticBezierTo(29, 12, 19, 3)
      ..close();
    final left = poly([[19, 3], [8, 8], [1, 20], [10, 26], [13, 22], [14, 15]])
      ..quadraticBezierTo(16, 9, 21, 7)
      ..close();
    final right = poly([[39, 3], [50, 8], [57, 20], [48, 26], [45, 22], [44, 15]])
      ..quadraticBezierTo(42, 9, 37, 7)
      ..close();
    Paint fill(Color c) => Paint()..color = c;
    Paint line(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(body, fill(s.body));
    canvas.save();
    canvas.clipPath(body);
    if (s.lower != null) {
      canvas.drawPath(poly([[13, 33], [45, 50], [45, 57], [13, 57]])..close(), fill(s.lower!));
    }
    if (s.side != null) {
      canvas.drawRect(const Rect.fromLTWH(13, 26, 1.4, 31), fill(s.side!));
      canvas.drawRect(const Rect.fromLTWH(43.6, 26, 1.4, 31), fill(s.side!));
    }
    canvas.drawPath(left, fill(s.sleeve));
    canvas.drawPath(right, fill(s.sleeve));
    if (s.yoke != null) canvas.drawRect(const Rect.fromLTWH(0, 0, 58, 13), fill(s.yoke!));
    if (s.sleeveStripe != null) {
      canvas.drawLine(const Offset(13.5, 6), const Offset(15.5, 14), line(s.sleeveStripe!, 2.4));
      canvas.drawLine(const Offset(44.5, 6), const Offset(42.5, 14), line(s.sleeveStripe!, 2.4));
    }
    if (s.piping != null) canvas.drawLine(const Offset(13, 13.5), const Offset(45, 13.5), line(s.piping!, .9));
    if (s.shoulder3 != null) {
      for (final d in [0.0, 1.6, 3.2]) {
        canvas.drawLine(Offset(20 - d * .4, 4 + d), Offset(6 - d * .3, 13 + d * .9), line(s.shoulder3!, .8));
        canvas.drawLine(Offset(38 + d * .4, 4 + d), Offset(52 + d * .3, 13 + d * .9), line(s.shoulder3!, .8));
      }
    }
    if (s.cuff != null) {
      canvas.drawLine(const Offset(3, 18), const Offset(11, 23), line(s.cuff!, 2.4));
      canvas.drawLine(const Offset(55, 18), const Offset(47, 23), line(s.cuff!, 2.4));
    }
    canvas.restore();
    canvas.drawPath(body, line(s.outline, 1.5));

    if (s.vNeck) {
      canvas.drawPath(poly([[21, 4], [29, 15], [37, 4]]), line(s.collar, 3));
    } else {
      canvas.drawPath(Path()..moveTo(20.5, 4)..cubicTo(23, 10, 35, 10, 37.5, 4), line(s.collar, 3));
      if (s.collarTrim != null) {
        canvas.drawPath(Path()..moveTo(21, 6)..cubicTo(23.5, 11.3, 34.5, 11.3, 37, 6), line(s.collarTrim!, .8));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _JerseyPainter old) => old.s != s;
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
