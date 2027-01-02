import { createHash } from "crypto";

import { db, loadMatches, loadPlayers, Player, Timestamp } from "./common";
import { computeFantasy, fantasyLock } from "./fantasy";
import { closeManOfTheMatch, matchNotifications } from "./matches";
import { pollNotifications } from "./polls";
import { compoNotifications } from "./compos";
import { computeSeason } from "./stats";
import { finalizeWeeks, sundayReminder, updateCurrentWeek } from "./weeks";

/** Un passage du serveur (toutes les 30 minutes). Chaque étape est indépendante : une erreur n'arrête pas les autres. */
async function main(): Promise<void> {
  const now = new Date();
  const force = process.argv.includes("--tout");
  console.log(`Passage du ${now.toISOString()}${force ? " (recalcul complet demandé)" : ""}`);

  const matches = await loadMatches();
  const playerList = await loadPlayers();
  const players = new Map<string, Player>(playerList.map((p) => [p.id, p]));

  const step = async <T>(name: string, fn: () => Promise<T>, fallback: T): Promise<T> => {
    try {
      return await fn();
    } catch (e) {
      console.error(`✗ ${name} : ${(e as Error).stack ?? e}`);
      process.exitCode = 1;
      return fallback;
    }
  };

  await step("Notifications des matchs", () => matchNotifications(matches, now), undefined);
  await step("Nouveaux sondages", () => pollNotifications(now), undefined);
  await step("Compositions publiées", () => compoNotifications(matches, now), undefined);
  const hdmChanged = await step("Homme du match", () => closeManOfTheMatch(matches, now), false);
  await step("Semaine en cours", () => updateCurrentWeek(matches, players, now), undefined);
  await step("Rappel du dimanche", () => sundayReminder(now), undefined);
  const weekClosed = await step("Semaines terminées", () => finalizeWeeks(matches, players, now), false);
  const locked = await step("Verrouillage fantasy", () => fantasyLock(matches, players, now), false);

  // Recalcul des classements seulement si quelque chose a changé (pour rester dans le quota gratuit).
  const sig = createHash("sha1")
    .update(
      JSON.stringify([
        matches.map((m) => [m.id, m.status, m.updatedAt?.toMillis?.() ?? 0, m.hdm ?? "", !!m.hdmDone]).sort(),
        playerList.map((p) => [p.id, p.updatedAt?.toMillis?.() ?? 0]).sort(),
      ]),
    )
    .digest("hex");
  const jobsRef = db.collection("config").doc("jobs");
  const jobs = (await jobsRef.get()).data() ?? {};
  if (force || hdmChanged || weekClosed || locked || jobs.sig !== sig) {
    await step(
      "Classements et fantasy",
      async () => {
        const fpts = await computeFantasy(matches, players);
        await computeSeason(matches, players, fpts);
        await jobsRef.set({ sig, at: Timestamp.now() }, { merge: true });
      },
      undefined,
    );
  } else {
    console.log("  rien de nouveau : classements inchangés");
  }
  console.log("Passage terminé.");
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
