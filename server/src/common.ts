import { initializeApp, getApps, cert } from "firebase-admin/app";
import { getFirestore, FieldValue, Timestamp } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";

// La clé du compte de service arrive par la variable d'environnement FIREBASE_SERVICE_ACCOUNT
// (un « secret » GitHub). Elle n'est jamais écrite dans le code.
if (getApps().length === 0) {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (!raw) throw new Error("Secret FIREBASE_SERVICE_ACCOUNT manquant.");
  initializeApp({ credential: cert(JSON.parse(raw)) });
}

export const db = getFirestore();
export const messaging = getMessaging();
export { FieldValue, Timestamp };

// ---- Règles du jeu ----
export const PROMOS = ["TC1", "TC2", "DIC1", "DIC2", "DIC3"];
export const FANTASY_BUDGET = 40;
export const FANTASY_MAX_PER_PROMO = 2;
/** Verrouillage des équipes fantasy : samedi 16:00, ou plus tôt si un match de la semaine commence avant. */
export const LOCK_WEEKDAY = 6; // 1 = lundi … 6 = samedi, 7 = dimanche
export const LOCK_HOUR = 16;

export function promoLabel(code: string): string {
  return code.replace(/^(TC|DIC)(\d)$/, "$1 $2");
}

// ---- Dates : heure du Sénégal = UTC ----

/** Lundi 00:00 de la semaine de d. */
export function mondayOf(d: Date): Date {
  const day = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
  const dow = day.getUTCDay() || 7;
  return new Date(day.getTime() - (dow - 1) * 86400000);
}

/** Semaine ISO, par exemple 2026-W52 (la même que dans l'app). */
export function weekId(d: Date): string {
  const t = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
  const dayNum = t.getUTCDay() || 7;
  t.setUTCDate(t.getUTCDate() + 4 - dayNum);
  const yearStart = Date.UTC(t.getUTCFullYear(), 0, 1);
  const week = Math.ceil(((t.getTime() - yearStart) / 86400000 + 1) / 7);
  return `${t.getUTCFullYear()}-W${String(week).padStart(2, "0")}`;
}

export function weekLabel(wid: string): string {
  return `SEM. ${Number(wid.split("-W")[1])}`;
}

/** Dimanche 23:59:59 de la semaine de d. */
export function sundayEnd(d: Date): Date {
  return new Date(mondayOf(d).getTime() + 7 * 86400000 - 1000);
}

/** Verrouillage fantasy par défaut de la semaine : samedi 16:00. */
export function defaultLock(d: Date): Date {
  return new Date(mondayOf(d).getTime() + (LOCK_WEEKDAY - 1) * 86400000 + LOCK_HOUR * 3600000);
}

export function hhmm(d: Date): string {
  return `${String(d.getUTCHours()).padStart(2, "0")}:${String(d.getUTCMinutes()).padStart(2, "0")}`;
}

const DAYS = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"];
const MONTHS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"];
export function dayLabel(d: Date): string {
  return `${DAYS[d.getUTCDay()]} ${d.getUTCDate()} ${MONTHS[d.getUTCMonth()]}`;
}

/** Heures calmes : pas de notification « non urgente » entre 00:00 et 07:00. */
export function quietHours(now: Date): boolean {
  return now.getUTCHours() < 7;
}

// ---- Données ----

export interface Goal { team: string; scorer: string; assist: string; min: number }
export interface Card { pid: string; team: string; color: string; min: number }

export interface MatchDoc {
  home: string;
  away: string;
  kickoff: Timestamp;
  field?: string;
  round?: number;
  status: "programme" | "valide";
  goals?: Goal[];
  cards?: Card[];
  lineup?: string[];
  starters?: string[]; // titulaires (absent sur les matchs saisis avant les compos : tous titulaires)
  compo?: Record<string, unknown>;
  names?: Record<string, string>;
  voteOpen?: Timestamp;
  voteClose?: Timestamp;
  tally?: Record<string, number>;
  hdm?: string;
  hdmDone?: boolean;
  notified?: Record<string, unknown>;
  updatedAt?: Timestamp;
}

export interface PlayerDoc {
  name: string;
  promo: string;
  pos: "ATT" | "MIL" | "DEF" | "GB";
  num: number;
  price: number;
  active?: boolean;
  status?: string;
  statusNote?: string;
  updatedAt?: Timestamp;
}

export interface Match extends MatchDoc { id: string }
export interface Player extends PlayerDoc { id: string }

export function score(m: MatchDoc): [number, number] {
  const goals = m.goals ?? [];
  return [goals.filter((g) => g.team === m.home).length, goals.filter((g) => g.team === m.away).length];
}

export async function loadMatches(): Promise<Match[]> {
  const q = await db.collection("matches").get();
  return q.docs.map((d) => ({ id: d.id, ...(d.data() as MatchDoc) }));
}

export async function loadPlayers(): Promise<Player[]> {
  const q = await db.collection("players").get();
  return q.docs.map((d) => ({ id: d.id, ...(d.data() as PlayerDoc) }));
}

/** Envoie une notification à un sujet (« all », « rappels », « promo_TC1 »…) ou à une condition sur plusieurs sujets. */
export async function notify(
  target: { topic: string } | { condition: string },
  title: string,
  body: string,
  route = "home",
): Promise<void> {
  try {
    await messaging.send({
      ...target,
      notification: { title, body },
      data: { route },
      android: { priority: "high" },
    });
    console.log(`  notification → ${"topic" in target ? target.topic : target.condition} : ${title}`);
  } catch (e) {
    console.log(`  notification impossible (${title}) : ${(e as Error).message}`);
  }
}
