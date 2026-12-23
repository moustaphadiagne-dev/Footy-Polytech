// Crée lib/firebase_options.dart à partir du fichier google-services.json de Firebase,
// fourni par le secret GitHub GOOGLE_SERVICES_JSON. Remplace la commande « flutterfire configure ».
// Usage (dossier app) : node tool/gen_firebase_options.js
const fs = require("fs");

// Le contenu vient du secret GOOGLE_SERVICES_JSON ; à défaut, du fichier app/google-services.json du dépôt.
let raw = (process.env.GOOGLE_SERVICES_JSON || "").trim();
if (!raw && fs.existsSync("google-services.json")) {
  raw = fs.readFileSync("google-services.json", "utf8").replace(/^\uFEFF/, "").trim();
  console.log("Secret absent : utilisation du fichier app/google-services.json du dépôt.");
}
if (!raw) {
  console.error("google-services.json introuvable : dépose-le dans le dossier app du dépôt (ou crée le secret GOOGLE_SERVICES_JSON).");
  process.exit(1);
}
let json;
try {
  json = JSON.parse(raw);
} catch {
  console.error("Le secret GOOGLE_SERVICES_JSON n'est pas un JSON valide : recopie tout le fichier google-services.json.");
  process.exit(1);
}
const pkg = process.argv[2] || "sn.ept.footy";
const client = (json.client || []).find((c) => c.client_info?.android_client_info?.package_name === pkg);
if (!client) {
  console.error(`Aucune app Android « ${pkg} » dans google-services.json. Vérifie le nom du package dans Firebase.`);
  process.exit(1);
}
const esc = (s) => String(s).replace(/\\/g, "\\\\").replace(/'/g, "\\'");
const out = `// Fichier généré automatiquement par tool/gen_firebase_options.js. Ne pas modifier.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError('Seule la version Android est configurée pour l\\'instant.');
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: '${esc(client.api_key[0].current_key)}',
    appId: '${esc(client.client_info.mobilesdk_app_id)}',
    messagingSenderId: '${esc(json.project_info.project_number)}',
    projectId: '${esc(json.project_info.project_id)}',
    storageBucket: '${esc(json.project_info.storage_bucket || "")}',
  );
}
`;
fs.writeFileSync("lib/firebase_options.dart", out);
fs.mkdirSync("android/app", { recursive: true });
fs.writeFileSync("android/app/google-services.json", raw);
console.log(`✓ lib/firebase_options.dart créé pour le projet ${json.project_info.project_id}`);
