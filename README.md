# Footy Polytech

Les interclasses de l'ÉPT dans ta poche : classements, buteurs, votes de l'homme du match et du joueur de la semaine, fantasy.

Tout se fait **depuis le navigateur**, sans rien installer, et **gratuitement** :
- **Firebase** (offre gratuite Spark) garde les comptes, les données et envoie les notifications ;
- **GitHub Actions** fabrique l'application Android et fait tourner le serveur toutes les 30 minutes.

C'est la même méthode que pour Waaxu, mais avec **un nouveau dépôt** et **un nouveau projet Firebase** : les deux apps restent complètement séparées.

---

## Ce que contient le dossier

| Dossier ou fichier | Rôle |
| --- | --- |
| `app/` | L'application Flutter (Android) |
| `server/` | Le serveur, lancé toutes les 30 minutes par GitHub |
| `scripts/` | Les commandes d'administration et les tableaux d'import |
| `.github/workflows/` | Les 3 robots : « Construire l'APK », « Serveur », « Administration » |
| `firestore.rules` | Les règles de sécurité de la base |

---

## Étape 1 — Le dépôt GitHub

1. Sur GitHub : **New repository**, nom `footy-polytech`, **Private**, puis **Create repository**.
2. Sur la page du dépôt, clique sur **uploading an existing file**.
3. Depuis le dossier décompressé, fais glisser **les dossiers** `app`, `server`, `scripts` et les fichiers `README.md`, `firestore.rules`. Puis **Commit changes**.
4. GitHub n'accepte pas l'envoi du dossier `.github`. Crée donc les 3 robots à la main, un par un :
   - **Add file** > **Create new file** ;
   - dans le nom, écris exactement `.github/workflows/build-apk.yml` (les `/` créent les dossiers) ;
   - colle le contenu du fichier `build-apk.yml` du dossier décompressé, puis **Commit changes** ;
   - recommence avec `server.yml` et `admin.yml`.

Vérifie avec la touche **T** que `app/lib/main.dart` et `.github/workflows/build-apk.yml` existent bien.

---

## Étape 2 — Le projet Firebase

1. [console.firebase.google.com](https://console.firebase.google.com) > **Créer un projet**, nom `footy-polytech`. **Désactive Google Analytics**.
2. **Authentication** > **Commencer** > **Adresse e-mail/Mot de passe** > **Activer** > **Enregistrer**.
3. **Firestore Database** > **Créer une base de données** > mode **production** > emplacement au choix (par exemple `europe-west1`).
4. Toujours dans Firestore, onglet **Règles** : efface tout, colle le contenu de `firestore.rules`, puis **Publier**.
5. Reste sur l'offre **Spark** (gratuite). Ne passe jamais à Blaze.

---

## Étape 3 — Relier l'app à Firebase (secret `GOOGLE_SERVICES_JSON`)

1. Dans Firebase : ⚙️ **Paramètres du projet** > **Vos applications** > icône **Android**.
2. Nom du package : **`sn.ept.footy`** (exactement). Surnom : Footy Polytech. **Enregistrer l'application**.
3. Télécharge **google-services.json** et ouvre-le avec le Bloc-notes. Sélectionne tout et copie.
4. Sur GitHub : **Settings** > **Secrets and variables** > **Actions** > **New repository secret**.
   - Nom : `GOOGLE_SERVICES_JSON`
   - Valeur : colle tout le fichier, puis **Add secret**.

---

## Étape 4 — La clé du serveur (secret `FIREBASE_SERVICE_ACCOUNT`)

1. Dans Firebase : ⚙️ **Paramètres du projet** > **Comptes de service** > **Générer une nouvelle clé privée**.
2. Ouvre le fichier téléchargé avec le Bloc-notes, copie tout.
3. Sur GitHub, nouveau secret : nom `FIREBASE_SERVICE_ACCOUNT`, valeur : tout le fichier.
4. **Supprime ensuite le fichier de ton ordinateur.**

> ⚠️ Cette clé donne un accès total à la base. Ne la partage jamais, ne la mets jamais dans le dépôt.

---

## Étape 5 — Construire et installer l'app

1. Onglet **Actions** : si GitHub le demande, clique sur **I understand my workflows, go ahead and enable them**.
2. **Serveur** > **Run workflow** : un premier passage prépare la base (environ 1 minute).
3. **Construire l'APK** > **Run workflow** (environ 10 minutes).
   - Si ça échoue, ouvre l'étape **Vérifier que tous les fichiers sont là** ou **Vérifier le code** : toutes les erreurs y sont listées d'un coup.
4. Onglet **Releases** (à droite de la page d'accueil du dépôt) : télécharge `footy-polytech.apk` sur ton téléphone et installe-le.

---

## Étape 6 — Devenir administrateur

1. Dans l'app, **inscris-toi** avec ton e-mail.
2. Sur GitHub : **Actions** > **Administration** > **Run workflow**.
   - Commande : `nommer-admin`
   - Arguments : ton e-mail
3. Relance l'app : la carte **Espace responsable** apparaît sur l'accueil.

Ensuite, tu nommes toi-même les responsables dans l'app : **Espace responsable** > **Gérer les responsables**.

---

## Étape 7 — Effectifs et calendrier

**Dans l'app** (le plus simple) :
- **Espace responsable** > **Effectifs des promos** > **Ajouter un joueur** ;
- **Espace responsable** > **Programmer un match**.

**D'un coup, depuis un tableau** :
1. Ouvre `scripts/effectifs.csv` sur GitHub (crayon), remplace les lignes d'exemple, une ligne par joueur :
   `nom;promo;poste;numero;prix` → par exemple `Ousmane Diallo;DIC 1;Attaquant;10;9,5`
   - promo : TC 1, TC 2, DIC 1, DIC 2 ou DIC 3
   - poste : Attaquant, Milieu, Défenseur ou Gardien
   - prix fantasy : entre 1 et 20 (conseillé : 4 à 10 ; budget d'une équipe : 40)
2. **Commit changes**, puis **Administration** > `importer-effectifs`.
3. Même principe pour `scripts/calendrier.csv` et `importer-calendrier` :
   `date;heure;domicile;exterieur;terrain;journee` → par exemple `2027-01-09;17:00;TC 1;DIC 2;Terrain Abdoulaye Fadiga;1`

Tu peux préparer ces tableaux dans Excel et les enregistrer au format **CSV (séparateur : point-virgule)**.

---

## Étape 8 — Les logos des promos

1. Prépare des images carrées (512 x 512 pixels, fond transparent si possible), nommées `tc1.png`, `tc2.png`, `dic1.png`, `dic2.png`, `dic3.png`.
2. Sur GitHub, ouvre le dossier `app/assets/logos` > **Add file** > **Upload files** et dépose-les.
3. Relance **Construire l'APK**.

Un logo absent est remplacé par le nom de la promo dans un blason noir.

---

## Comment ça tourne

| Quand | Ce qui se passe |
| --- | --- |
| Un responsable publie un match | Notification « Nouveau match » à tous (au plus 30 min après, jamais entre 22:00 et 07:00) |
| La veille à 19:00 | Rappel du match (pour ceux qui gardent les rappels) |
| 1 h avant | Notification aux étudiants des deux promos |
| Samedi 16:00, ou plus tôt si un match commence avant | Les équipes fantasy sont verrouillées pour la semaine |
| Le responsable valide le score | Notification du score ; classements, statistiques et points fantasy recalculés (30 min au plus) |
| 20:00 le jour du match | Ouverture du vote de l'homme du match (jusqu'à 23:55) |
| Après 23:55 | L'homme du match est désigné (le plus de voix ; à égalité, le plus de buts et passes) |
| Dimanche 18:00 | Rappel du vote du joueur de la semaine (jusqu'à 23:59) |
| Lundi matin | Joueur et promo de la semaine annoncés ; équipes fantasy de nouveau modifiables |

**Une seule rencontre dans la semaine ?** Pas de vote du joueur de la semaine : l'homme du match l'est automatiquement.

**Barème fantasy** : match joué +1 · but +4 (attaquant), +5 (milieu), +6 (défenseur ou gardien) · passe décisive +3 · aucun but encaissé (défenseur, gardien) +4 · homme du match +3 · carton jaune −1, rouge −3 · capitaine x2.

Les robots de GitHub peuvent prendre un peu de retard (parfois 10 à 30 minutes aux heures chargées) : les notifications arrivent donc « environ » à l'heure dite.

---

## Les commandes d'administration

Onglet **Actions** > **Administration** > **Run workflow** :

| Commande | Arguments | Effet |
| --- | --- | --- |
| `nommer-admin` | ton e-mail | Donne le rôle d'administrateur (une seule fois) |
| `importer-effectifs` | rien | Lit `scripts/effectifs.csv` et ajoute ou met à jour les joueurs |
| `importer-calendrier` | rien | Lit `scripts/calendrier.csv` et programme les matchs |
| `tout-recalculer` | rien | Recalcule tout de suite classements, statistiques et fantasy |

---

## Limites de l'offre gratuite

L'app lit surtout **un seul document** pour les classements et les statistiques : elle tient largement plusieurs centaines d'étudiants dans le quota gratuit de Firebase.

Pas de photos de joueurs : l'hébergement de fichiers de Firebase est devenu payant. Les logos sont donc intégrés à l'app (étape 8).

---

## En cas de problème

| Problème | Solution |
| --- | --- |
| « La connexion par e-mail n'est pas activée » | Étape 2, point 2 |
| « Action refusée » partout | Les règles de l'étape 2, point 4, ne sont pas publiées |
| La construction échoue | Ouvre l'étape **Vérifier le code** et envoie une capture des lignes `error` |
| Pas d'espace responsable | Lance `nommer-admin` avec l'e-mail exact de ton compte, puis relance l'app |
| Les classements ne bougent pas | Attends le prochain passage du serveur (30 min), ou lance `tout-recalculer` |
| Pas de notification | Autorise les notifications de l'app dans les réglages du téléphone ; vérifie que le robot « Serveur » tourne |
