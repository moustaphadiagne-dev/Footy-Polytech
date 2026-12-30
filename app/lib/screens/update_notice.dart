import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../build_info.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

bool _shownThisSession = false;

/// Android : si une version plus récente de l'APK est annoncée, propose de la télécharger (lien Drive).
Future<void> maybeShowUpdate(BuildContext context) async {
  if (kIsWeb || _shownThisSession || appBuild == 0) return;
  try {
    final d = (await appConfigRef.get()).data() ?? const <String, dynamic>{};
    final latest = asInt(d['latestBuild']);
    final url = asStr(d['apkUrl']);
    if (latest <= appBuild || !url.startsWith('https://') || !context.mounted) return;
    _shownThisSession = true;
    final note = asStr(d['updateNote']);
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('NOUVELLE VERSION DISPONIBLE', style: big(22)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (note.isNotEmpty) ...[Text(note, style: body(14, weight: FontWeight.w700)), const SizedBox(height: 10)],
          Text('Télécharge la version $latest et installe-la par-dessus l\'ancienne. '
              'Ton compte, tes votes et ton équipe sont conservés.', style: body(14)),
          const SizedBox(height: 8),
          Text('Version installée : $appBuild', style: body(12, color: C.muted)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Plus tard')),
          FilledButton(
            onPressed: () async {
              Navigator.pop(c);
              final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
              if (!ok && context.mounted) toast(context, 'Impossible d\'ouvrir le lien. Demande-le à un responsable.');
            },
            child: const Text('TÉLÉCHARGER'),
          ),
        ],
      ),
    );
  } catch (_) {}
}
