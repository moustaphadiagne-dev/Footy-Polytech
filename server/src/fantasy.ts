import {
  db, defaultLock, FANTASY_BUDGET, FANTASY_MAX_PER_PROMO, Match, Player, Timestamp, weekId, weekLabel,
} from "./common";

/** Points d'un joueur sur un match (barème affiché dans l'app). */
export function matchPoints(m: Match, players: Map<string, Player>): Map<string, number> {
  const pts = new Map<string, number>();
  const add = (pid: string, n: number) => {
    if (pid) pts.set(pid, (pts.get(pid) ?? 0) + n);
  };
  const goals = m.goals ?? [];
  const conceded = (team: string) => goals.filter((g) => g.team !== team).length;
  const starters = m.starters ? new Set(m.starters) : null;
  for (const pid of new Set(m.lineup ?? [])) {
    add(pid, !starters || starters.has(pid) ? 2 : 1); // titulaire +2, remplaçant entré en jeu +1
    const p = players.get(pid);
    if (p && (p.pos === "DEF" || p.pos === "GB") && conceded(p.promo) === 0) add(pid, 4);
  }
  for (const g of goals) {
    const pos = players.get(g.scorer)?.pos;
    add(g.scorer, pos === "ATT" ? 4 : pos === "MIL" ? 5 : 6);
    add(g.assist, 3);
  }
  for (const c of m.cards ?? []) add(c.pid, c.color === "rouge" ? -3 : -1);
  if (m.hdm) add(m.hdm, 3);
  return pts;
}

interface TeamDoc { teamName?: string; players?: string[]; captain?: string; ownerName?: string; promo?: string }

/** Une équipe valable : 5 joueurs, 1 gardien, 2 par promo au plus, budget respecté. */
function validTeam(t: TeamDoc, players: Map<string, Player>): boolean {
  const ids = t.players ?? [];
  if (ids.length !== 5 || new Set(ids).size !== 5) return false;
  const list = ids.map((id) => players.get(id));
  if (list.some((p) => !p)) return false;
  const ps = list as Player[];
  if (ps.filter((p) => p.pos === "GB").length !== 1) return false;
  const byPromo = new Map<string, number>();
  for (const p of ps) byPromo.set(p.promo, (byPromo.get(p.promo) ?? 0) + 1);
  if ([...byPromo.values()].some((n) => n > FANTASY_MAX_PER_PROMO)) return false;
  return ps.reduce((a, p) => a + (p.price ?? 0), 0) <= FANTASY_BUDGET + 0.001;
}

/**
 * Verrouillage : au plus tôt entre samedi 16:00 et le premier match de la semaine.
 * À ce moment, les équipes sont photographiées : ce sont elles qui marquent les points de la semaine.
 * Le lundi, les équipes redeviennent modifiables.
 */
export async function fantasyLock(matches: Match[], players: Map<string, Player>, now: Date): Promise<boolean> {
  const wid = weekId(now);
  const cfgRef = db.collection("config").doc("fantasy");
  const cfg = (await cfgRef.get()).data() ?? {};
  const inWeek = matches.filter((m) => weekId(m.kickoff.toDate()) === wid);
  const first = inWeek.map((m) => m.kickoff.toMillis()).sort((a, b) => a - b)[0];
  const lockAt = new Date(Math.min(defaultLock(now).getTime(), first ?? Infinity));

  if (cfg.lockedWeek === wid) {
    if (cfg.locked !== true) await cfgRef.set({ locked: true }, { merge: true });
    return false;
  }
  if (inWeek.length > 0 && now >= lockAt) {
    const teams: Record<string, { p: string[]; c: string; v: boolean }> = {};
    const q = await db.collection("fantasy").get();
    for (const d of q.docs) {
      const t = d.data() as TeamDoc;
      const ids = t.players ?? [];
      teams[d.id] = { p: ids, c: ids.includes(t.captain ?? "") ? (t.captain as string) : ids[0] ?? "", v: validTeam(t, players) };
    }
    await db.collection("fantasyWeeks").doc(wid).set({ teams, at: Timestamp.now() });
    await cfgRef.set({ locked: true, lockedWeek: wid, nextLock: null }, { merge: true });
    console.log(`  fantasy : ${Object.keys(teams).length} équipes verrouillées pour ${wid}`);
    return true;
  }
  const nextLock = inWeek.length > 0 ? Timestamp.fromDate(lockAt) : null;
  const sameNext = (cfg.nextLock as Timestamp | null | undefined)?.toMillis?.() === nextLock?.toMillis();
  if (cfg.locked !== false || !sameNext) await cfgRef.set({ locked: false, nextLock }, { merge: true });
  return false;
}

/** Recalcule les points de toutes les équipes et le classement fantasy. */
export async function computeFantasy(matches: Match[], players: Map<string, Player>): Promise<Map<string, number>> {
  const validated = matches.filter((m) => m.status === "valide");
  // Points par joueur, par semaine et sur la saison.
  const weekPts = new Map<string, Map<string, number>>();
  const season = new Map<string, number>();
  for (const m of validated) {
    const wid = weekId(m.kickoff.toDate());
    const wk = weekPts.get(wid) ?? new Map<string, number>();
    for (const [pid, n] of matchPoints(m, players)) {
      wk.set(pid, (wk.get(pid) ?? 0) + n);
      season.set(pid, (season.get(pid) ?? 0) + n);
    }
    weekPts.set(wid, wk);
  }

  const snaps = await db.collection("fantasyWeeks").get();
  const totals = new Map<string, number>();
  const lastPts = new Map<string, number>();
  const lastWid = snaps.docs.map((d) => d.id).sort().pop() ?? "";
  for (const s of snaps.docs) {
    const teams = (s.data().teams ?? {}) as Record<string, { p: string[]; c: string; v: boolean }>;
    const wk = weekPts.get(s.id) ?? new Map<string, number>();
    for (const [uid, t] of Object.entries(teams)) {
      const pts = t.v ? t.p.reduce((a, pid) => a + (wk.get(pid) ?? 0) * (pid === t.c ? 2 : 1), 0) : 0;
      totals.set(uid, (totals.get(uid) ?? 0) + pts);
      if (s.id === lastWid) lastPts.set(uid, pts);
    }
  }

  const teamsQ = await db.collection("fantasy").get();
  const rows = teamsQ.docs
    .map((d) => {
      const t = d.data() as TeamDoc;
      return {
        uid: d.id,
        team: t.teamName ?? "Équipe",
        owner: t.ownerName ?? "",
        promo: t.promo ?? "",
        total: totals.get(d.id) ?? 0,
        last: lastPts.get(d.id) ?? 0,
        rank: 0,
        stored: d.data(),
      };
    })
    .sort((a, b) => b.total - a.total || b.last - a.last || a.team.localeCompare(b.team));
  rows.forEach((r, i) => {
    r.rank = i > 0 && rows[i - 1].total === r.total ? rows[i - 1].rank : i + 1;
  });

  const batch = db.batch();
  let writes = 0;
  for (const r of rows) {
    if (r.stored.total !== r.total || r.stored.last !== r.last || r.stored.rank !== r.rank) {
      batch.set(db.collection("fantasy").doc(r.uid), { total: r.total, last: r.last, rank: r.rank }, { merge: true });
      writes++;
    }
    if (writes >= 450) break; // limite d'un lot : le reste suivra au passage suivant
  }
  const best = [...rows].sort((a, b) => b.last - a.last)[0];
  batch.set(db.collection("stats").doc("fantasy"), {
    rows: rows.slice(0, 100).map(({ stored: _stored, ...r }) => r),
    best: best && best.last > 0 ? { team: best.team, owner: best.owner, promo: best.promo, last: best.last } : null,
    lastLabel: lastWid ? weekLabel(lastWid) : "",
    updatedAt: Timestamp.now(),
  });
  await batch.commit();
  console.log(`  fantasy : ${rows.length} équipes classées`);
  return season;
}
