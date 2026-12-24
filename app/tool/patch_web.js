// Personnalise le dossier web/ créé par `flutter create` : nom de l'app, description, couleurs.
// Lancé automatiquement par le robot « Publier la version web ».
const fs = require("fs");

const html = "web/index.html";
const manifest = "web/manifest.json";
if (!fs.existsSync(html) || !fs.existsSync(manifest)) {
  console.error("Dossier web/ introuvable : lance d'abord flutter create --platforms web .");
  process.exit(1);
}

let s = fs.readFileSync(html, "utf8");
s = s.replace(/<title>[^<]*<\/title>/, "<title>Footy Polytech</title>");
s = s.replace(/(name="apple-mobile-web-app-title" content=")[^"]*"/, '$1Footy Polytech"');
s = s.replace(/(name="description" content=")[^"]*"/, '$1Les interclasses de l\'ÉPT dans ta poche."');
if (!s.includes('name="theme-color"')) s = s.replace("</head>", '  <meta name="theme-color" content="#121212">\n</head>');
fs.writeFileSync(html, s);

const m = JSON.parse(fs.readFileSync(manifest, "utf8"));
Object.assign(m, {
  name: "Footy Polytech",
  short_name: "Footy",
  description: "Les interclasses de l'ÉPT dans ta poche.",
  background_color: "#EDE3CF",
  theme_color: "#121212",
  display: "standalone",
  orientation: "portrait",
});
fs.writeFileSync(manifest, JSON.stringify(m, null, 2));
console.log("✓ web/index.html et web/manifest.json personnalisés");
