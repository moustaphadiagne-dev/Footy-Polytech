import { db, Match, notify, promoLabel, quietHours } from "./common";

/**
 * Compositions publiées → notification aux deux promos du match, une seule fois.
 * On attend que les deux compos soient publiées ; si une seule l'est, on envoie quand même
 * 20 minutes avant le coup d'envoi. Rien après le coup d'envoi, ni entre minuit et 7 h.
 */
export async function compoNotifications(matches: Match[], now: Date): Promise<void> {
  for (const m of matches) {
    if (m.status === "valide") continue;
    const n = (m.notified ?? {}) as Record<string, unknown>;
    if (n.compo) continue;
    const c = (m.compo ?? {}) as Record<string, { xi?: string[] }>;
    const homeOk = (c[m.home]?.xi ?? []).length > 0;
    const awayOk = (c[m.away]?.xi ?? []).length > 0;
    if (!homeOk && !awayOk) continue;
    const kickoff = m.kickoff.toDate().getTime();
    if (now.getTime() >= kickoff) {
      await db.collection("matches").doc(m.id).update({ "notified.compo": true });
      continue;
    }
    const both = homeOk && awayOk;
    if (!both && now.getTime() < kickoff - 20 * 60000) continue;
    if (quietHours(now)) continue;
    const title = `${promoLabel(m.home)} – ${promoLabel(m.away)}`;
    await notify(
      { condition: `'promo_${m.home}' in topics || 'promo_${m.away}' in topics` },
      both ? `Les compos sont tombées : ${title}` : `Compo publiée : ${title}`,
      "Découvre les onze de départ dans l'app.",
    );
    await db.collection("matches").doc(m.id).update({ "notified.compo": true });
  }
}
