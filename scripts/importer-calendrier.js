// Usage : node importer-calendrier.js
// Lit scripts/calendrier.csv (une ligne par match : date;heure;domicile;exterieur;terrain;journee),
// par exemple : 2027-01-09;17:00;TC 1;DIC 2;Terrain Abdoulaye Fadiga;1
// Les notifications partent ensuite toutes seules, match par match.
const { db, Timestamp, FieldValue, PROMOS, readCsv } = require("./_admin");

(async () => {
  const rows = readCsv("calendrier.csv");
  let added = 0, errors = 0;
  for (const [i, r] of rows.entries()) {
    const [date, heure, homeRaw, awayRaw, field, roundRaw] = r;
    const home = PROMOS[(homeRaw || "").toUpperCase()];
    const away = PROMOS[(awayRaw || "").toUpperCase()];
    const kickoff = new Date(`${date}T${(heure || "").padStart(5, "0")}:00Z`);
    const round = parseInt(roundRaw, 10);
    if (!home || !away || home === away || isNaN(kickoff.getTime()) || isNaN(round)) {
      console.log(`✗ ligne ${i + 2} ignorée : ${r.join(" ; ")}`);
      errors++;
      continue;
    }
    const day = (h, m) => Timestamp.fromDate(new Date(Date.UTC(kickoff.getUTCFullYear(), kickoff.getUTCMonth(), kickoff.getUTCDate(), h, m)));
    await db.collection("matches").add({
      home, away, kickoff: Timestamp.fromDate(kickoff), field: field || "", round,
      refereeUid: "", refereeName: "", status: "programme",
      goals: [], cards: [], lineup: [], names: {}, tally: {},
      voteOpen: day(20, 0), voteClose: day(23, 55),
      createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp(),
    });
    added++;
  }
  console.log(`\n${added} match(s) programmé(s), ${errors} ligne(s) ignorée(s).`);
})();
