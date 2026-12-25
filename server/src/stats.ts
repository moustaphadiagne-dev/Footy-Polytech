import { db, Match, Player, PROMOS, score, Timestamp } from "./common";

/** Un seul document lu par l'app : classement, statistiques de chaque joueur, joueur et promo de la semaine. */
export async function computeSeason(matches: Match[], players: Map<string, Player>, fpts: Map<string, number>): Promise<void> {
  const validated = matches.filter((m) => m.status === "valide");

  // Classement des promos.
  const rows = new Map(PROMOS.map((p) => [p, { promo: p, j: 0, g: 0, n: 0, p: 0, bp: 0, bc: 0, pts: 0 }]));
  for (const m of validated) {
    const [h, a] = score(m);
    for (const [code, mine, theirs] of [[m.home, h, a], [m.away, a, h]] as [string, number, number][]) {
      const r = rows.get(code);
      if (!r) continue;
      r.j++;
      r.bp += mine;
      r.bc += theirs;
      if (mine > theirs) {
        r.g++;
        r.pts += 3;
      } else if (mine === theirs) {
        r.n++;
        r.pts += 1;
      } else r.p++;
    }
  }
  const standings = [...rows.values()].sort(
    (a, b) => b.pts - a.pts || b.bp - b.bc - (a.bp - a.bc) || b.bp - a.bp || a.promo.localeCompare(b.promo),
  );

  // Statistiques des joueurs.
  const stats = new Map<string, { mj: number; b: number; pd: number; hdm: number; cj: number; cr: number }>();
  const st = (pid: string) => {
    let s = stats.get(pid);
    if (!s) {
      s = { mj: 0, b: 0, pd: 0, hdm: 0, cj: 0, cr: 0 };
      stats.set(pid, s);
    }
    return s;
  };
  for (const m of validated) {
    for (const pid of new Set(m.lineup ?? [])) st(pid).mj++;
    for (const g of m.goals ?? []) {
      if (g.scorer) st(g.scorer).b++;
      if (g.assist) st(g.assist).pd++;
    }
    for (const c of m.cards ?? []) {
      if (c.color === "rouge") st(c.pid).cr++;
      else st(c.pid).cj++;
    }
    if (m.hdm) st(m.hdm).hdm++;
  }
  const out: Record<string, unknown> = {};
  for (const p of players.values()) {
    const s = stats.get(p.id) ?? { mj: 0, b: 0, pd: 0, hdm: 0, cj: 0, cr: 0 };
    // Les joueurs retirés restent pour les statistiques, marqués inactifs.
    out[p.id] = {
      name: p.name,
      promo: p.promo,
      pos: p.pos,
      num: p.num ?? 0,
      price: p.price ?? 0,
      active: p.active !== false,
      status: p.status ?? "",
      statusNote: p.statusNote ?? "",
      ...s,
      fpts: fpts.get(p.id) ?? 0,
    };
  }

  // Dernière semaine close : joueur et promo de la semaine.
  const weeks = await db.collection("weeks").where("final", "==", true).get();
  const last = weeks.docs.map((d) => ({ id: d.id, ...d.data() })).sort((a, b) => (a.id < b.id ? 1 : -1))[0] as
    | { id: string; winner?: unknown; promoWeek?: unknown; label?: string }
    | undefined;
  const lastWeek = last ? { wid: last.id, label: last.label ?? "", player: last.winner ?? null, promo: last.promoWeek ?? null } : {};

  const round = validated.reduce((a, m) => Math.max(a, m.round ?? 0), 0);
  await db.collection("stats").doc("season").set({ standings, players: out, round, lastWeek, updatedAt: Timestamp.now() });
  console.log(`  statistiques : ${validated.length} match(s) validé(s), ${players.size} joueur(s)`);
}
