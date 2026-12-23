import { db, Match, Player, notify, promoLabel, quietHours, score, sundayEnd, weekId, weekLabel } from "./common";

interface Candidate { pid: string; name: string; promo: string; mid: string }

function promoOfPlayer(m: Match, pid: string, players: Map<string, Player>): string {
  return players.get(pid)?.promo ?? ((m.goals ?? []).find((g) => g.scorer === pid)?.team ?? "");
}

/** Candidats de la semaine : les hommes du match des rencontres validées. */
function candidatesOf(matches: Match[], players: Map<string, Player>): Candidate[] {
  const out: Candidate[] = [];
  for (const m of [...matches].sort((a, b) => a.kickoff.toMillis() - b.kickoff.toMillis())) {
    if (m.status !== "valide" || !m.hdm) continue;
    if (out.some((c) => c.pid === m.hdm)) continue;
    out.push({
      pid: m.hdm,
      name: players.get(m.hdm)?.name ?? (m.names ?? {})[m.hdm] ?? "Joueur",
      promo: promoOfPlayer(m, m.hdm, players),
      mid: m.id,
    });
  }
  return out;
}

/** Semaine en cours : liste des candidats au titre de joueur de la semaine (vote jusqu'au dimanche 23:59). */
export async function updateCurrentWeek(matches: Match[], players: Map<string, Player>, now: Date): Promise<void> {
  const wid = weekId(now);
  const inWeek = matches.filter((m) => weekId(m.kickoff.toDate()) === wid);
  if (inWeek.length === 0) return;
  const candidates = candidatesOf(inWeek, players);
  const ref = db.collection("weeks").doc(wid);
  const snap = await ref.get();
  const data = snap.data() ?? {};
  const single = inWeek.length === 1;
  const ids = candidates.map((c) => c.pid);
  const sameIds = JSON.stringify(data.candidateIds ?? []) === JSON.stringify(ids);
  if (snap.exists && sameIds && data.single === single) return;
  await ref.set(
    {
      candidates,
      candidateIds: ids,
      single,
      closeAt: sundayEnd(now),
      ...(snap.exists ? {} : { tally: {} }),
    },
    { merge: true },
  );
  console.log(`  semaine ${wid} : ${ids.length} candidat(s)${single ? " (un seul match)" : ""}`);
}

/** Rappel le dimanche vers 18:00 s'il y a un vote du joueur de la semaine. */
export async function sundayReminder(now: Date): Promise<void> {
  const wid = weekId(now);
  const sunday18 = new Date(sundayEnd(now).getTime() + 1000 - 6 * 3600000);
  if (now < sunday18) return;
  const ref = db.collection("weeks").doc(wid);
  const snap = await ref.get();
  const d = snap.data();
  if (!d || d.reminded || d.single || (d.candidateIds ?? []).length < 2) return;
  await notify({ topic: "rappels" }, "Joueur de la semaine", "Dernières heures pour voter : fin ce soir à 23:59.", "votes");
  await ref.set({ reminded: true }, { merge: true });
}

/**
 * Semaines terminées : joueur de la semaine et promo de la semaine.
 * Renvoie true si une semaine vient d'être close (les statistiques doivent alors être recalculées).
 */
export async function finalizeWeeks(matches: Match[], players: Map<string, Player>, now: Date): Promise<boolean> {
  const current = weekId(now);
  const byWeek = new Map<string, Match[]>();
  for (const m of matches) {
    if (m.status !== "valide") continue;
    const wid = weekId(m.kickoff.toDate());
    if (wid >= current) continue;
    byWeek.set(wid, [...(byWeek.get(wid) ?? []), m]);
  }
  let changed = false;
  for (const [wid, list] of [...byWeek.entries()].sort()) {
    const ref = db.collection("weeks").doc(wid);
    const snap = await ref.get();
    const d = snap.data() ?? {};
    if (d.final) continue;
    // On attend la fin des votes d'homme du match de la semaine (dimanche soir).
    if (list.some((m) => !m.hdmDone)) continue;

    // Joueur de la semaine.
    const candidates = candidatesOf(list, players);
    const tally: Record<string, number> = d.tally ?? {};
    const goalsInWeek = (pid: string) => list.flatMap((m) => m.goals ?? []).filter((g) => g.scorer === pid).length;
    const assistsInWeek = (pid: string) => list.flatMap((m) => m.goals ?? []).filter((g) => g.assist === pid).length;
    let winnerPid = "";
    let pct: number | null = null;
    if (candidates.length === 1) {
      winnerPid = candidates[0].pid;
      const m = list.find((x) => x.id === candidates[0].mid);
      const t = m?.tally ?? {};
      const total = Object.values(t).reduce((a, b) => a + b, 0);
      pct = total > 0 ? Math.round(((t[winnerPid] ?? 0) * 100) / total) : null;
    } else if (candidates.length > 1) {
      const ranked = [...candidates].sort(
        (a, b) => (tally[b.pid] ?? 0) - (tally[a.pid] ?? 0) || goalsInWeek(b.pid) - goalsInWeek(a.pid) || a.pid.localeCompare(b.pid),
      );
      winnerPid = ranked[0].pid;
      const total = candidates.reduce((a, c) => a + (tally[c.pid] ?? 0), 0);
      pct = total > 0 ? Math.round(((tally[winnerPid] ?? 0) * 100) / total) : null;
    }
    const p = players.get(winnerPid);
    const player = winnerPid
      ? {
          pid: winnerPid,
          name: p?.name ?? candidates.find((c) => c.pid === winnerPid)?.name ?? "Joueur",
          promo: p?.promo ?? candidates.find((c) => c.pid === winnerPid)?.promo ?? "",
          pos: p?.pos ?? "",
          num: p?.num ?? 0,
          b: goalsInWeek(winnerPid),
          pd: assistsInWeek(winnerPid),
          pct,
        }
      : null;

    // Promo de la semaine : la plus de points cette semaine, puis la meilleure différence de buts, puis le plus de buts.
    const table = new Map<string, { code: string; pts: number; w: number; bp: number; bc: number }>();
    for (const m of list) {
      const [h, a] = score(m);
      for (const [code, mine, theirs] of [[m.home, h, a], [m.away, a, h]] as [string, number, number][]) {
        const row = table.get(code) ?? { code, pts: 0, w: 0, bp: 0, bc: 0 };
        row.bp += mine;
        row.bc += theirs;
        if (mine > theirs) {
          row.pts += 3;
          row.w += 1;
        } else if (mine === theirs) row.pts += 1;
        table.set(code, row);
      }
    }
    const promo =
      [...table.values()].sort((a, b) => b.pts - a.pts || b.bp - b.bc - (a.bp - a.bc) || b.bp - a.bp)[0] ?? null;

    // Annonce le lundi, pas la nuit : on attend 07:00 pour clore la semaine.
    if (quietHours(now)) continue;
    await ref.set({ final: true, winner: player, promoWeek: promo, label: weekLabel(wid) }, { merge: true });
    changed = true;
    console.log(`  semaine ${wid} close : ${player?.name ?? "pas de joueur"} · promo ${promo?.code ?? "-"}`);
    if (player && wid === weekId(new Date(now.getTime() - 7 * 86400000))) {
      await notify(
        { topic: "all" },
        "Joueur de la semaine",
        `${player.name} (${promoLabel(player.promo)}) est élu joueur de la semaine !${promo ? ` Promo de la semaine : ${promoLabel(promo.code)}.` : ""}`,
      );
    }
  }
  return changed;
}
