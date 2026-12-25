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

/** Enlève les accents et les caractères abîmés par un mauvais encodage (ex. « DÃ©fenseur »). */
const plain = (v) => String(v ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[^A-Za-z0-9]/g, "").toUpperCase();

/** « TC 1 », « tc1 », « TC-1 », « 54 »… → TC1. */
function promoOf(raw) {
  const k = plain(raw);
  const byNumber = { 54: "TC1", 53: "TC2", 52: "DIC1", 51: "DIC2", 50: "DIC3" };
  return ["TC1", "TC2", "DIC1", "DIC2", "DIC3"].includes(k) ? k : byNumber[k] ?? null;
}

/** « Attaquant », « ATT », « Défenseur », « DEF », « Gardien », « GB »… → ATT / MIL / DEF / GB. */
function posteOf(raw) {
  const k = plain(raw);
  if (k.startsWith("ATT")) return "ATT";
  if (k.startsWith("MIL")) return "MIL";
  if (k.startsWith("DEF") || k.startsWith("DFE") || k.startsWith("DEFE")) return "DEF";
  if (k.startsWith("GAR") || k === "GB" || k === "GK" || k.startsWith("GOAL")) return "GB";
  return null;
}

/** Lit un fichier CSV fait avec Excel, Google Sheets ou à la main :
 *  séparateur ; , ou tabulation, guillemets, encodage UTF-8 ou Windows. Saute l'en-tête et les lignes vides. */
function readCsv(file) {
  const fs = require("fs");
  if (!fs.existsSync(file)) throw new Error(`Fichier ${file} introuvable dans le dossier scripts.`);
  const buf = fs.readFileSync(file);
  let text = buf.toString("utf8");
  if (text.includes("\uFFFD")) text = buf.toString("latin1"); // fichier enregistré en « CSV Windows »
  const lines = text.replace(/^\uFEFF/, "").split(/\r?\n|\r/).filter((l) => l.replace(/[;,\t"\s]/g, ""));
  if (!lines.length) return [];
  const head = lines[0];
  const count = (c) => head.split(c).length - 1;
  const sep = [";", "\t", ","].sort((x, y) => count(y) - count(x))[0];
  const unquote = (c) => c.trim().replace(/^"(.*)"$/s, "$1").replace(/""/g, '"').trim();
  return lines.slice(1).map((l) => {
    let line = l.trim();
    // Ligne entière entre guillemets (Excel qui n'a pas séparé les colonnes) : on enlève les guillemets.
    if (/^".*"$/.test(line) && line.slice(1, -1).includes(sep) && !line.slice(1, -1).includes(`"${sep}"`)) line = line.slice(1, -1);
    // Découpe en respectant les guillemets ("5,5" reste une seule case).
    const cells = [];
    let cur = "", quoted = false;
    for (let k = 0; k < line.length; k++) {
      const ch = line[k];
      if (ch === '"') {
        if (quoted && line[k + 1] === '"') { cur += '"'; k++; } else quoted = !quoted;
      } else if (ch === sep && !quoted) { cells.push(cur); cur = ""; } else cur += ch;
    }
    cells.push(cur);
    return cells.map(unquote);
  });
}

module.exports = { db: getFirestore(), auth: getAuth(), FieldValue, Timestamp, PROMOS, POSTES, readCsv, promoOf, posteOf };
