// Usage : node importer-effectifs.js
// Lit scripts/effectifs.csv (une ligne par joueur : nom;promo;poste;numero;prix) et ajoute les joueurs.
// Un joueur déjà présent (même nom, même promo) est mis à jour au lieu d'être ajouté deux fois.
const { db, FieldValue, readCsv, promoOf, posteOf } = require("./_admin");

(async () => {
  const rows = readCsv("effectifs.csv");
  const existing = await db.collection("players").get();
  const key = (name, promo) => `${name.toLowerCase()}|${promo}`;
  const byKey = new Map(existing.docs.map((d) => [key(d.get("name"), d.get("promo")), d.ref]));
  let added = 0, updated = 0, errors = 0;
  for (const [i, r] of rows.entries()) {
    const [name, promoRaw, posteRaw, numRaw, priceRaw] = r;
    const promo = promoOf(promoRaw);
    const pos = posteOf(posteRaw);
    const num = parseInt(String(numRaw ?? "").replace(/\D/g, ""), 10);
    const price = parseFloat(String(priceRaw || "").replace(",", ".").replace(/[^0-9.]/g, ""));
    if (!name || !promo || !pos || isNaN(num) || isNaN(price) || price < 1 || price > 20) {
      const why = [!name && "nom vide", !promo && `promo « ${promoRaw ?? ""} » inconnue`, !pos && `poste « ${posteRaw ?? ""} » inconnu`,
        isNaN(num) && `numéro « ${numRaw ?? ""} » invalide`, (isNaN(price) || price < 1 || price > 20) && `prix « ${priceRaw ?? ""} » (entre 1 et 20)`]
        .filter(Boolean).join(", ");
      console.log(`✗ ligne ${i + 2} ignorée : ${r.join(" | ")} → ${why}`);
      errors++;
      continue;
    }
    const data = { name, promo, pos, num, price, active: true, updatedAt: FieldValue.serverTimestamp() };
    const ref = byKey.get(key(name, promo));
    if (ref) {
      await ref.set(data, { merge: true });
      updated++;
    } else {
      await db.collection("players").add(data);
      added++;
    }
  }
  console.log(`\n${added} joueur(s) ajouté(s), ${updated} mis à jour, ${errors} ligne(s) ignorée(s).`);
})();
