import { db, notify, quietHours } from "./common";

/**
 * Nouveau sondage lancé par un responsable → une notification à tout le monde.
 * Chaque sondage n'est annoncé qu'une fois (champ « notified »).
 * Pas d'envoi entre minuit et 7 h : il part au premier passage du matin.
 * Un sondage lancé il y a plus de 3 jours n'est plus annoncé (marqué seulement).
 */
export async function pollNotifications(now: Date): Promise<void> {
  const q = await db.collection("polls").where("active", "==", true).get();
  for (const d of q.docs) {
    const p = d.data();
    if (p.notified === true) continue;
    const created = p.createdAt?.toDate?.() as Date | undefined;
    if (!created) continue; // date pas encore écrite : prochain passage
    const old = now.getTime() - created.getTime() > 3 * 24 * 3600 * 1000;
    if (!old) {
      if (quietHours(now)) continue;
      const question = String(p.question ?? "").trim();
      await notify({ topic: "all" }, "Nouveau sondage : donne ton avis", question || "Ouvre l'app pour voter.");
    }
    await d.ref.update({ notified: true });
  }
}
