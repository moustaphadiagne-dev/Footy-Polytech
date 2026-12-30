// Annonce une nouvelle version de l'APK : l'app Android propose alors de la télécharger.
// Utilisé par le robot « Construire l'APK » : node annoncer-version.js <numéro>
const { db, FieldValue } = require("./_admin");

(async () => {
  const build = parseInt(process.argv[2], 10);
  if (!build) throw new Error("Numéro de version manquant.");
  await db.doc("config/app").set({ latestBuild: build, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
  console.log(`Version ${build} annoncée : les téléphones Android proposeront la mise à jour (si le lien Drive est réglé dans l'app).`);
})().catch((e) => { console.error(e.message); process.exit(1); });
