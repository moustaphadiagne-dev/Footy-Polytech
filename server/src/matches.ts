import { db, FieldValue, Match, notify, promoLabel, quietHours, score, hhmm, dayLabel } from "./common";

/**
 * Notifications liées aux matchs. Chaque envoi est noté dans match.notified pour ne jamais partir deux fois.
 *  - nouveau match publié (à tous) ;
 *  - match reporté (à tous) ;
 *  - rappel la veille à 19:00 (sujet « rappels ») ;
 *  - 1 h avant le coup d'envoi (les deux promos) ;
 *  - score final ou corrigé (à tous) ;
 *  - ouverture des votes pour l'homme du match à 20:00 (à tous).
 */
export async function matchNotifications(matches: Match[], now: Date): Promise<void> {
  const quiet = quietHours(now);
  for (const m of matches) {
    const kickoff = m.kickoff.toDate();
    const n = (m.notified ?? {}) as Record<string, unknown>;
    const set: Record<string, unknown> = {};
    const title = `${promoLabel(m.home)} – ${promoLabel(m.away)}`;
    const when = `${dayLabel(kickoff)} à ${hhmm(kickoff)}`;
    const future = kickoff.getTime() > now.getTime();

    // Nouveau match ou report (hors heures calmes : sinon on attend 07:00).
    if (!n.created) {
      if (!future) {
        set["notified.created"] = true;
        set["notified.kickoffMs"] = kickoff.getTime();
      } else if (!quiet) {
        await notify({ topic: "all" }, "Nouveau match", `${title}, ${when}${m.field ? ` · ${m.field}` : ""}.`);
        set["notified.created"] = true;
        set["notified.kickoffMs"] = kickoff.getTime();
      }
    } else if (n.kickoffMs !== kickoff.getTime() && m.status !== "valide") {
      if (!future) {
        set["notified.kickoffMs"] = kickoff.getTime();
      } else if (!quiet) {
        await notify({ topic: "all" }, "Match reporté", `${title} : nouveau rendez-vous ${when}.`);
        set["notified.kickoffMs"] = kickoff.getTime();
        set["notified.eve"] = FieldValue.delete();
        set["notified.h1"] = FieldValue.delete();
      }
    }

    // Rappel la veille à 19:00 (seulement s'il reste du temps, et pas si le match vient d'être annoncé ce soir).
    const eve = new Date(Date.UTC(kickoff.getUTCFullYear(), kickoff.getUTCMonth(), kickoff.getUTCDate() - 1, 19, 0));
    if (!n.eve && m.status !== "valide" && now >= eve && future && n.created && n.kickoffMs === kickoff.getTime()) {
      if (now.getTime() - eve.getTime() < 3 * 3600000) {
        await notify({ topic: "rappels" }, "Demain : " + title, `Coup d'envoi à ${hhmm(kickoff)}. Pense à ton équipe fantasy !`, "fantasy");
      }
      set["notified.eve"] = true;
    }

    // 1 heure avant : les étudiants des deux promos.
    if (!n.h1 && m.status !== "valide" && now.getTime() >= kickoff.getTime() - 3600000 && n.created) {
      if (future) {
        await notify(
          { condition: `'promo_${m.home}' in topics || 'promo_${m.away}' in topics` },
          `Dans moins d'une heure : ${title}`,
          `Coup d'envoi à ${hhmm(kickoff)}${m.field ? ` · ${m.field}` : ""}. Viens soutenir ta promo !`,
        );
      }
      set["notified.h1"] = true;
    }

    // Score final, ou score corrigé.
    if (m.status === "valide") {
      const [h, a] = score(m);
      const sig = `${h}-${a}`;
      if (n.score !== sig) {
        const first = n.score === undefined;
        await notify(
          { topic: "all" },
          first ? "Score final" : "Score corrigé",
          `${promoLabel(m.home)} ${h} – ${a} ${promoLabel(m.away)}`,
          "classements",
        );
        set["notified.score"] = sig;
      }
      // Ouverture des votes pour l'homme du match.
      const open = m.voteOpen?.toDate();
      const close = m.voteClose?.toDate();
      if (!n.votes && open && close && now >= open && now < close) {
        await notify({ topic: "all" }, "Vote ouvert : homme du match", `${title} : élis le meilleur joueur jusqu'à 23:55.`, "votes");
        set["notified.votes"] = true;
      }
    }

    if (Object.keys(set).length > 0) await db.collection("matches").doc(m.id).update(set);
  }
}

/** Après 23:55, l'homme du match est celui qui a le plus de voix (à égalité : le plus de buts et passes). */
export async function closeManOfTheMatch(matches: Match[], now: Date): Promise<boolean> {
  let changed = false;
  for (const m of matches) {
    if (m.status !== "valide" || m.hdmDone) continue;
    const close = m.voteClose?.toDate();
    if (!close || now < close) continue;
    const tally = m.tally ?? {};
    const involvement = (pid: string) =>
      (m.goals ?? []).filter((g) => g.scorer === pid).length + (m.goals ?? []).filter((g) => g.assist === pid).length * 0.5;
    const ranked = Object.entries(tally)
      .filter(([, v]) => v > 0)
      .sort((a, b) => b[1] - a[1] || involvement(b[0]) - involvement(a[0]) || a[0].localeCompare(b[0]));
    const hdm = ranked.length > 0 ? ranked[0][0] : "";
    await db.collection("matches").doc(m.id).update({ hdm, hdmDone: true });
    m.hdm = hdm;
    m.hdmDone = true;
    changed = true;
    console.log(`  homme du match ${m.home}-${m.away} : ${hdm ? (m.names ?? {})[hdm] ?? hdm : "pas de vote"}`);
  }
  return changed;
}
