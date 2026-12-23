// Connexion au projet Firebase avec la clé de compte de service, fournie par le
// secret GitHub FIREBASE_SERVICE_ACCOUNT (jamais écrite dans le code).
const { initializeApp, cert } = require("firebase-admin/app");
const { getFirestore, FieldValue, Timestamp } = require("firebase-admin/firestore");
const { getAuth } = require("firebase-admin/auth");

if (!process.env.FIREBASE_SERVICE_ACCOUNT) throw new Error("Secret FIREBASE_SERVICE_ACCOUNT manquant.");
initializeApp({ credential: cert(JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT)) });

const PROMOS = { "TC1": "TC1", "TC 1": "TC1", "TC2": "TC2", "TC 2": "TC2", "DIC1": "DIC1", "DIC 1": "DIC1",
  "DIC2": "DIC2", "DIC 2": "DIC2", "DIC3": "DIC3", "DIC 3": "DIC3" };
const POSTES = { ATT: "ATT", ATTAQUANT: "ATT", MIL: "MIL", MILIEU: "MIL", DEF: "DEF", "DÉFENSEUR": "DEF", DEFENSEUR: "DEF",
  GB: "GB", GARDIEN: "GB" };

/** Lit un fichier CSV (séparateur ; ou ,), en sautant la ligne d'en-tête et les lignes vides. */
function readCsv(file) {
  const fs = require("fs");
  if (!fs.existsSync(file)) throw new Error(`Fichier ${file} introuvable dans le dossier scripts.`);
  const lines = fs.readFileSync(file, "utf8").replace(/^\uFEFF/, "").split(/\r?\n/).filter((l) => l.trim());
  const sep = lines[0].includes(";") ? ";" : ",";
  return lines.slice(1).map((l) => l.split(sep).map((c) => c.trim()));
}

module.exports = { db: getFirestore(), auth: getAuth(), FieldValue, Timestamp, PROMOS, POSTES, readCsv };
