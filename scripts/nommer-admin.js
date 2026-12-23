// Usage : node nommer-admin.js <e-mail>
// Donne le rôle d'administrateur au compte qui s'est inscrit avec cet e-mail.
// À faire une seule fois, pour toi : ensuite, tu nommes les responsables depuis l'app.
const { db } = require("./_admin");

(async () => {
  const email = (process.argv[2] || "").trim().toLowerCase();
  if (!email.includes("@")) return console.log("Indique ton e-mail dans « arguments », par exemple : moi@ept.sn");
  const q = await db.collection("users").where("email", "==", email).get();
  if (q.empty) return console.log(`Aucun compte avec ${email}. Inscris-toi d'abord dans l'app avec cette adresse.`);
  await q.docs[0].ref.update({ role: "admin" });
  console.log(`${q.docs[0].get("name")} (${email}) est maintenant administrateur. Relance l'app : l'espace responsable apparaît sur l'accueil.`);
})();
