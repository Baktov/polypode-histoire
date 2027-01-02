# Polypode Histoire

*English version: [README.en.md](README.en.md)*

**Journal chronologique commun** de tous vos personnages pour
[Polypode](https://github.com/Baktov/polypode), sous forme d'addon séparé : connexions,
déconnexions, groupes d'équipe, gouffres, donjons, clés mythiques+, boss de raid, hauts faits,
niveaux et niveau d'objet, rangés par année, mois et jour.

Nécessite **Polypode**.

> **Langues** : français, anglais, allemand, espagnol, italien et portugais du Brésil, selon la
> langue choisie dans Polypode (option « Langue / Language »). Les traductions ont été faites avec
> l'aide de Claude, l'IA d'Anthropic : les retours de joueurs dont c'est la langue maternelle sont
> les bienvenus ([issue GitHub](https://github.com/Baktov/polypode-histoire/issues)).

---

## Installation

1. Installer d'abord **Polypode** (dépendance obligatoire).
2. Télécharger **`Polypode_Histoire-<version>.zip`** de la
   [dernière version](https://github.com/Baktov/polypode-histoire/releases/latest) (pas « Source
   code ») et le décompresser dans `World of Warcraft/_retail_/Interface/AddOns/` (et dans
   `_forever_/Interface/AddOns/` pour WoW Forever) : il contient directement les deux dossiers,
   `Polypode_Histoire` et `Polypode_Histoire_Archive`, à garder tels quels.
3. Depuis les sources (dépôt git) : placer **aussi** le sous-dossier `Polypode_Histoire_Archive`
   directement dans `Interface/AddOns/` (WoW ne lit pas un addon rangé dans un autre ; une
   jonction `mklink /J` convient).
4. Cocher « Polypode Histoire » et « Polypode Histoire Archive » dans la liste des AddOns, **sur
   chaque personnage** : chacun note ses propres événements et les partage avec les autres.

---

## Utilisation

Le bouton **Histoire** (barre de titre de Polypode) ou `/poly histoire` ouvre la fenêtre du
journal (**double-clic** sur sa barre de titre : retour à la taille par défaut), du plus récent au
plus ancien, présenté comme une chronique (même allure que le site Histoire v2) :

- **Années** et **mois** : titres dorés soulignés, avec leur nombre d'événements.
- **Jours** : grand **numéro doré** posé sur un **fil vertical** qui relie les jours du mois, puis
  la date, le nombre d'événements et le **temps joué** ce jour-là (« 9 événements · 5 h 21 de jeu »).
- **Événements** : l'heure, l'**icône** du type (haut fait, gouffre, boss, monture...) et le texte,
  noms à la couleur de la classe ; connexions et déconnexions plus discrètes (un point sur le fil).
- **Clic** sur une année, un mois ou un jour : le replier ou le déplier (par défaut, seuls l'année,
  le mois et le jour en cours sont dépliés ; vos choix sont gardés). **Tout replier** / **Tout
  déplier** agit sur tout l'arbre. Depuis la frise, un clic sur une icône amène son jour en haut de
  la liste.

Les jours de **sortie d'un patch** (date des serveurs européens) sont signalés **en vert** à droite
de la date, avec le nom du patch (« Mercredi 14 octobre  Patch 12.1.5 « La Promesse de demain » »),
même sans événement ce jour-là, dans les mois affichés ; un patch annoncé à venir est toujours
affiché, marqué « (à venir) ». Chaque jeu a ses dates : patchs et extensions pour Retail, sortie du
jeu (5 novembre 2026) pour WoW Forever. Pastille **Ext** en bas à droite de la fenêtre :
afficher ou non ces jours de patchs et d'extensions (dorée par défaut).

**Filtres** (pastilles en bas à gauche de la fenêtre, icône et nom de la catégorie, description au
survol) : **Connexions**, **Hauts faits**, **Gouffres**, **Donjons** (avec les clés M+), **Raids**
(entrées comprises), **Collections** (jouets, montures, mascottes), **Métiers** (nouvelles recettes
apprises, regroupées par métier : « Zarine apprend 12 recettes (Couture) : « … », « … »… »), **Renom et réputation** et
**Social** (amis, guildes, communautés). Un clic coche ou décoche (pastille dorée ; les autres
s'estompent). Aucune cochée (par défaut) : tout le journal ; sinon, seuls les événements des
catégories cochées, les jours sans événement retenu étant masqués. **Connexions** fonctionne à
l'inverse, comme sur le site Histoire : c'est un filtre d'exclusion, actif par défaut (pastille
rouge avec une croix) qui masque les connexions et déconnexions ; un clic les remontre. Le choix
est gardé. Fenêtre étroite : icônes seules, le nom des pastilles actives restant affiché. Avec le
thème Polypode (Polypode 2.26 et suivants), les pastilles actives prennent la couleur d'accent du style.

Avec Polypode 2.28 et suivants, la fenêtre suit l'option **Placement des fenêtres** de Polypode : en
**tiroir** (défaut), elle s'ouvre accolée à la fenêtre Polypode et la suit ; **aimantée**, elle s'y
accroche quand on la glisse contre un bord ; en **fenêtre unique** (Polypode 2.29), elle s'ouvre à la
place du module affiché, avec la colonne des modules sur le côté.
### Frise

Boutons **Liste** / **Frise** en haut à gauche de la fenêtre (choix gardé). La **frise** montre le
journal sur un axe horizontal :

- **Échelles** (boutons en haut à droite) : **Jour** (cadré sur la plage jouée), **Semaine** (du
  lundi au dimanche), **Mois**, **Tous** (tout le journal en cours) ; **<** et **>** : période
  précédente ou suivante.
- **Piste des événements** : une icône du jeu par événement, avec un texte court (« Niv. 84 »,
  « +12 … », « Gouffre 11 ») quand la place le permet ; les événements trop proches sont regroupés
  en une icône avec un compteur. **Survol** : le détail (heure de chaque personnage, texte complet) ;
  **clic** : ce jour dans la liste.
- **Clic ailleurs sur la frise** (zone éclairée au survol, barres de session comprises) : en
  **Mois**, la semaine cliquée s'affiche ; en **Semaine**, le jour cliqué.
- **Présence** : une ligne **Tous** (dorée, tous les personnages) puis une piste par personnage, à la
  couleur de sa classe, avec le temps joué sur la période à côté du nom. **Jour** et **Semaine** : les
  sessions à leur heure (survol : « de 21:06 à 00:20 », durée) ; en Semaine, fond plus foncé les jours
  les plus joués et total du jour sous les barres quand la piste est assez haute. **Mois** et **Tous** :
  une case par jour (Mois) ou par semaine (Tous), plus foncée quand on a plus joué (survol : temps joué ;
  clic : cette semaine). Week-ends légèrement teintés.
- **Sorties de patchs** (case **Ext** ; WoW Forever : sortie du jeu) : trait vert et icône bordée de vert.
- **Importance** (bouton **?**) : plus la période est longue, moins on montre de détails. Poids :
  3 boss de raid, clé M+, niveau, monture ; 2 haut fait, donjon, renom, guilde ; 1 gouffre, jouet,
  mascotte, réputation, niveau d'objet, amis, communautés, équipe ; 0 entrée d'instance. Seuil :
  Jour 0, Semaine 1, Mois 2, Tous 3. **Une catégorie cochée en bas de la fenêtre prend la main** :
  tous ses événements sont montrés, quelle que soit l'échelle.
- La frise suit la **largeur de la fenêtre** (poignée en bas à droite) : le regroupement se refait.

Même vue que la frise du site Histoire ; ici, les journées s'arrêtent à minuit (comme la liste).

Dans un jour, les événements sont dans l'ordre de l'heure :

| Événement | Exemple |
|---|---|
| Connexion / déconnexion (avec le temps joué depuis la connexion) | 21:05 Mordsith se connecte · 23:10 Mordsith se déconnecte (2 h 05) |
| Équipe groupée au complet (noté par son leader) | 21:07 L'équipe « Midnight » se groupe (5 personnages) |
| Entrée dans un gouffre, un donjon ou un raid | 21:15 Mordsith, Darà entrent dans le gouffre « Le Puits » |
| Gouffre terminé (avec la section pour un gouffre en plusieurs parties) | 21:40 Mordsith, Darà terminent le gouffre « Le Puits » : « … » (palier 8, 25 min) |
| Donjon terminé (WoW Forever : boss final tué — Mutanus, VanCleef… —, ou tous les boss obligatoires dans n'importe quel ordre pour les donjons sans fin imposée, Gouffre de Ragefeu et Prison de Hurlevent ; Retail : dernier boss du Journal des donjons ou tous ses boss) | 22:10 … terminent le donjon « … » (Héroïque, 32 min) |
| Donjon fait en partie : au moins un boss tué, sorti sans revenir dans les 15 minutes (ou déconnexion sans retour dans le donjon dans les 15 minutes, entrée dans une autre instance, donjon réinitialisé) ; noté à l'heure de la sortie | 21:40 … fait une partie du donjon « … » (2 boss sur 4, 45 min) |
| Clé mythique+ terminée (durée : temps du chrono) | 22:45 … terminent la clé « … » +10 (dans les temps, 28 min) |
| Boss de raid vaincu | 23:20 … vainquent « … » (raid, difficulté, 12 min) |
| Haut fait (**clic** : ouvrir la fenêtre des hauts faits du jeu sur lui) | Mordsith obtient le haut fait « … » |
| Niveau | Darà atteint le niveau 90 |
| Niveau d'objet (sans décimales, seulement quand il dépasse le plus haut connu) | Corwin passe au niveau d'objet 245 (+3) |
| Jouet, monture, mascotte obtenus | Mordsith obtient la monture « … » |
| Palier de renom | Mordsith atteint le renom 12 auprès de « … » |
| Ami ajouté ou retiré (du personnage, ou Battle.net : sans nom de personnage, le compte étant commun) | Mordsith ajoute « Bob-Elune » à ses amis · Ami Battle.net ajouté : « Zed » |
| Guilde ou communauté rejointe ou quittée | Mordsith rejoint la guilde « … » · Mordsith quitte la communauté « … » |
| Rang de réputation atteint (amitié comprise ; seulement en montant, la première lecture d'une faction sert de référence) | Mordsith devient « Révéré » auprès de « … » |

La **durée** entre parenthèses part de l'entrée dans l'instance, ou de la fin précédente dans la même
instance (section de gouffre, boss de raid précédent) ; revenir dans l'instance moins de 15 minutes
après l'avoir quittée (mort, sortie) ne compte pas comme une nouvelle entrée. Dans un jour, les
événements vont du **plus récent au plus ancien**, comme les jours.

Le même événement vécu par plusieurs personnages à moins de 5 minutes d'écart tient sur **une
ligne** ; **au survol**, l'heure exacte de chacun.

**Clic droit** sur une ligne : la **supprimer** du journal, après confirmation (tous les
personnages de la ligne), ici et sur les clients connectés.

**Journal commun** : chaque personnage envoie ses événements aux autres clients connectés, et
renvoie ceux de sa session à chaque client qui se connecte ; tous les clients tiennent donc le
même journal. Une déconnexion est notée dès qu'on la demande (menu, `/logout`, `/quit`) et
retirée si elle est annulée ; `/reload` n'en est pas une. Une **déco-reco de moins de 3 minutes**
n'est pas notée (le personnage reste connecté dans le journal), ni une **session de moins de
3 minutes** (connexion puis déconnexion).

### Stats

Bouton **Stats** (à droite de Liste / Frise) : les **statistiques de tous vos personnages**,
celles de l'onglet Statistiques du panneau du personnage sur WoW Forever, de l'onglet
Statistiques des hauts faits sur Retail, rangées par catégorie (titres repliables d'un clic). Une colonne par personnage, à la
couleur de sa classe (fenêtre étroite : une seule colonne « Tous », la somme), puis **7 j** :
la progression des 7 derniers jours, tous personnages. Seules les statistiques non nulles pour au
moins un personnage sont listées ; champ **Rechercher** en haut à gauche (Échap le vide).

**Survol d'une ligne** : infobulle avec le **graphique de son évolution**, une courbe en escalier
par personnage (couleur de sa classe), du premier relevé à aujourd'hui, l'échelle des valeurs à
gauche et les dates dessous ; sous le graphique, pour chaque personnage, la valeur actuelle et la
progression sur 7 et 30 jours.

Sur Retail, les montants (or ramassé, gagné en quêtes…) s'affichent en pièces d'or, le détail
(or, argent, cuivre) dans l'infobulle ; les rares statistiques qui sont un texte (un nom) sont
affichées telles quelles, sans courbe. Le relevé n'a pas lieu en combat : il attend la fin du
combat.

Le jeu ne garde **aucun historique** des statistiques : Polypode Histoire les relève lui-même, à la
connexion, toutes les 30 secondes au plus quand elles bougent, et à la déconnexion (un point par
jour et par statistique, seulement quand la valeur change). Les courbes commencent donc le jour où
cette version est installée (« Suivi depuis le... ») et se remplissent au fil des jours. Les
relevés de chaque personnage sont gardés dans son propre fichier (`PolypodeHistoireChar.stats`) et
recopiés dans le fichier commun (`PolypodeHistoireData.stats`) pour que tous les personnages les
voient ; ils sont échangés entre les clients connectés comme le journal. Le fichier commun garde aussi le
catalogue des statistiques (catégories et noms, dans la langue du jeu, `statCatalog`), qui permet au site
Polypode Histoire de les afficher dans son onglet **Stats**.

### Donjons : vérifier avant de commencer

Quelques secondes après l'entrée dans un donjon, un message vert dans la fenêtre de discussion dit si
l'addon le connaît, combien de boss il compte et sur quel boss il notera la fin (« Flèche de
Coursevent reconnu (4 boss) : fin notée à la mort de Le cœur fébrile »). On peut le redemander à tout
moment par `/poly donjon`.

**Donjon inconnu** (message orange, aussi au centre de l'écran) : la fin ne sera pas notée. Avant de
lancer le premier combat :

1. taper `/poly donjon` dans le donjon : en plus du message, il affiche les numéros de l'instance, du
   journal et de chaque boss ;
2. donner ces lignes (capture d'écran) pour faire compléter l'addon (`Donjons.lua` sur WoW Forever,
   lecture du Journal des donjons sur Retail) ;
3. une fois l'addon mis à jour, `/reload` puis `/poly donjon` : le message doit être vert.

Les boss tués pendant la visite restent comptés, même si l'addon est mis à jour après le premier boss
(après un `/reload` dans le donjon).

### Graphiques

Bouton **Graphiques** (à droite de Stats) : vos personnages au fil du temps, comme l'onglet Graphiques du
site Histoire, sur Retail et WoW Forever :

- **Niveau** et **niveau d'objet** : une courbe par personnage, à la couleur de sa classe, jusqu'à six ;
  au-delà, la moyenne. Survol : valeurs du jour ;
- **temps joué par semaine** (26 dernières au plus ; survol : détail par personnage) et par personnage ;
- répartition des niveaux, des classes et des races.

**Choisir...**, en haut à droite : tous les personnages, une équipe de Polypode ou un seul personnage. Les
graphiques lisent le journal : après un export, les jours partis dans l'archive n'y sont plus (le site,
lui, garde tout). La race est connue après une connexion du personnage avec la version 1.36.0 ou plus.

### Guilde

Bouton **Guilde** (à droite de Graphiques) : votre guilde dans le jeu, comme sur le site Histoire, sur Retail
et WoW Forever. Quatre pages :

- **Chronique** : message du jour, sorties à venir du calendrier, puis jour par jour les arrivées, départs,
  promotions, nouvelles de guilde, sorties en donjon et raid, niveaux et métiers des membres. Heure
  précédée de « ~ » : approchée ; sans heure : seul le jour est connu.
- **Membres** : nom, niveau, race, grade, métiers (WoW Forever : aussi crochetage et Héritage, connus
  seulement pour vos personnages). Clic sur un titre : trier ; survol d'un membre : détail.
- **Frise** : les mêmes événements par jour, semaine, mois ou en entier, **une piste par type** (membres,
  niveaux, grades, hauts faits, sorties, métiers, objets, calendrier ; seules celles qui ont des événements
  sont montrées), à toutes les échelles. **Membres** : arrivées en haut (icône à liseré vert), départs
  en bas (liseré rouge) ; **grades** : de même pour les promotions et les rétrogradations ; **niveaux** :
  une courbe par personnage, à la couleur de sa classe, avec son nom et son niveau quand il y a la place.
  **Clic sur une ligne** : elle s'agrandit à toute la hauteur (niveaux : tous les noms à droite,
  graduations, niveau de chaque point) ; un autre clic les remet toutes. Ailleurs, une icône par jour (Semaine, Mois), par semaine ou par mois (Tous) ;
  dessous, qui et quoi, ou le nombre et les noms (détail au survol). Les invitations ne sont que dans la
  chronique. Jour actuel et week-ends teintés ; en Jour, un trait doré à
  l'heure actuelle. Clic sur une icône : ce jour dans la chronique ; clic sur une date, sous les lignes :
  agrandir ce jour, cette semaine ou ce mois. **Pastilles de grades** au-dessus des lignes, toutes cochées
  au départ : seuls les événements des membres des grades cochés sont montrés (grade d'aujourd'hui ;
  « Anciens membres » : ceux qui ont quitté la guilde), aussi sur une ligne agrandie ; les événements de
  la guilde entière et le calendrier restent toujours.
- **Graphiques** : niveau moyen (doré, échelle à gauche) et nombre de membres (bleu, à droite) au fil des
  jours, **niveau moyen par grade** (une courbe par grade ; au survol, niveau et nombre de membres de
  chacun ce jour-là), répartition des niveaux, des classes et des races ; mêmes pastilles de grades que
  la frise, pour choisir qui compte.

La guilde montrée est celle du personnage connecté. Si vos personnages en ont plusieurs, un clic sur son
nom, en haut à droite, permet d'en choisir une autre.

La vue ne montre que ce que vos propres personnages ont relevé (le site, lui, réunit les relevés de tous
les membres). Niveaux, métiers et courbes commencent au premier relevé et se remplissent au fil des jours
où l'un de vos personnages de la guilde est connecté (deux ans de courbes et 90 jours de changements
gardés). Elle marche aussi si vous refusez le partage : tout reste alors sur ce PC.

### Chronique de guilde (`/poly guilde`)

Le site Histoire peut montrer une **chronique de votre guilde** (arrivées, départs, invitations,
promotions et rétrogradations, nouvelles de guilde, sorties du calendrier, message du jour,
changements de niveau ou de métiers des membres, **sorties en donjon et en raid**), visible des **seuls joueurs qui ont un personnage
dans la guilde**. Elle est faite des relevés de tous les membres qui partagent, réunis sans doublon.

- Le partage est **actif par défaut**, sans message. Pour ne pas partager :
  décocher **« Partager les événements de ma guilde »** dans Options, AddOns, Polypode, Histoire
  (aussi au **clic droit sur le bouton Histoire**), ou `/poly guilde partage` (alias
  `/poly guild share`), qui bascule. Décocher retire les relevés du fichier envoyé
  au site ; ils restent sur ce PC, dans celui du personnage, pour la vue **Guilde** (1.39.0).
- L'addon relève ce que le jeu montre à tout membre (journal des membres, nouvelles,
  calendrier, message du jour, liste des membres avec race et métiers, sans les notes), 15 secondes
  après la connexion puis toutes les 15 minutes. Partage actif, les relevés partent au site avec le journal.
- **Sorties de guilde** (1.34.0) : quand un personnage fait un donjon ou un raid avec au moins un autre
  membre de sa guilde, l'addon note l'instance, la difficulté, l'heure du début et du dernier boss,
  les boss tués, la fin (donjon ou raid terminé, clé M+) ou une sortie partielle, le nombre de joueurs
  du groupe et les membres de la guilde présents. Rien n'est noté sans boss tué. Il suffit qu'un joueur
  du groupe ait l'addon ; plusieurs relevés de la même sortie sont réunis par le site.
- `/poly guilde` : lecture immédiate et résumé dans la discussion.

### Taille du journal et export

L'en-tête de la fenêtre donne le nombre d'événements et la taille estimée du journal dans son
fichier de sauvegarde. Au-delà de **2 Mo**, elle passe en orange (« export conseillé ») et un
message le rappelle à la connexion ; au-delà de **5 Mo**, en rouge.

Le bouton **Exporter** déplace les jours **antérieurs au mois précédent** (on garde toujours le
mois en cours et le précédent) vers l'**archive** : le fichier
`WTF\Account\<compte>\SavedVariables\Polypode_Histoire_Archive.lua`, porté par l'addon
« Polypode Histoire Archive », chargé seulement à ce moment-là (jamais au lancement : il ne ralentit
rien). L'archive est **complétée** à chaque export, jamais remplacée ; les jours exportés sont
ensuite retirés du journal, ici et sur les clients connectés. Elle est écrite à la déconnexion ou
au `/reload` du client qui a exporté.

### Format des données

Journal (`PolypodeHistoireData`) et archive (`PolypodeHistoireArchive`) ont le même format,
prévu pour être lu par un logiciel tiers :

```lua
days = {
	["2026-10-11"] = {
		"1791745500~Mordsith-Elune~in",
		"1791747600~Mordsith-Elune~delve~Le Puits~8",
	},
},
deleted = { -- journal seulement (1.11.0) : événements retirés, gardés 120 jours
	["1791746000~Mordsith-Elune~ach~1234"] = "D:1791750000", -- supprimé à la main (clic droit)
	["1791745400~Darà-Elune~in"] = "R:1791745500", -- retiré automatiquement (session trop courte)
},
guilds = { -- journal seulement (1.18.0) : guilde actuelle de chaque personnage, "" = sans guilde
	["Mordsith-Elune"] = { name = "Les Polypodes", realm = "Elune" },
	["Darà-Elune"] = "",
},
races = { -- journal seulement (1.36.0) : race de chaque personnage (fichier, numéro, nom traduit)
	["Mordsith-Elune"] = { file = "BloodElf", id = 10, name = "Elfe de sang" },
},
playtimes = { -- journal seulement (1.41.0) : temps de jeu /played (secondes) et heure du relevé
	["Mordsith-Elune"] = { total = 1234567, at = 1791746000 },
},
```

Un logiciel qui garde son propre historique doit retirer les événements listés dans `deleted`.

Chaque événement : `heure~personnage~type~champs`, heure = secondes depuis 1970 (heure serveur),
personnage = `nom-royaume`, jour = date locale. Types et champs :

| Type | Champs |
|---|---|
| `in` / `out` | — |
| `grp` | équipe, nombre de membres |
| `lvl` | niveau |
| `ach` | identifiant du haut fait |
| `ilvl` | nouveau niveau d'objet, ancien |
| `delve` | nom du gouffre, palier (« 0 » dans les anciens événements : inconnu, non affiché), section, durée (secondes) |
| `enter` | nom de l'instance, identifiant de difficulté, genre (`delve` / `party` / `raid`) |
| `dng` | nom du donjon, identifiant de difficulté, durée |
| `dngp` | nom du donjon, identifiant de difficulté, boss tués, nombre de boss (vide si inconnu), durée (de l'entrée à la sortie) |
| `mplus` | nom du donjon, niveau de la clé, dans les temps (1 / 0), améliorations de la clé, durée (chrono) |
| `boss` | nom du boss, identifiant de difficulté, nom du raid, durée |
| `toy` / `mount` / `pet` | identifiant (objet, monture, espèce de mascotte), nom |
| `renown` | identifiant de la faction majeure, palier, nom de la faction |
| `friend` | nom (BattleTag sans numéro pour un ami Battle.net), `+` / `-`, `c` (personnage) / `b` (Battle.net) |
| `guild` | nom de la guilde, `+` / `-` |
| `club` | nom de la communauté, `+` / `-`, `c` / `b` |
| `rep` | identifiant de la faction, rang (texte), nom de la faction, numéro du rang |

---

## Licence

Polypode Histoire est un logiciel libre, sous licence **GNU GPL version 3** (fichier
[`LICENSE`](LICENSE)) : vous pouvez le reprendre, le modifier et le redistribuer, à condition de
garder cette licence et de citer l'auteur. Copyright (C) 2026 Baktov.

## Langues (Languages)

Polypode Histoire s'affiche dans la langue choisie dans Polypode (option « Langue / Language », `/poly langue`),
par défaut celle du jeu : français, anglais, allemand, espagnol, italien ou portugais du Brésil
(anglais pour une autre langue). Nécessite Polypode 2.9 pour choisir la langue ; avec un Polypode plus
ancien, le module reste en français. La commande `/poly histoire` garde son nom.

*Polypode Histoire follows the language chosen in Polypode ("Langue / Language" option, `/poly language`), by
default the game's: French, English, German, Spanish, Italian or Brazilian Portuguese (English for any
other language).*

---

## Version

`1.45.0` : guilde : **grades à cocher au-dessus de la frise** aussi (toutes les lignes ou une ligne agrandie), communs avec les Graphiques, avec une pastille « Anciens membres » pour ceux qui ont quitté la guilde ; nouveau graphique **Niveau moyen par grade**, une courbe par grade au fil des jours.
`1.44.2` : infobulles : plus de mots seuls sur leur ligne, les textes longs étaient coupés deux fois. Déclaré pour Retail 12.1.7.
`1.44.1` : courbes aux traits et points **lissés** (frise de la guilde, Graphiques, infobulle des statistiques) ; relancer le jeu après la mise à jour (nouveaux fichiers).
`1.44.0` : frise de la guilde : icônes à **liseré vert** (arrivées, promotions, en haut) ou **rouge** (départs, rétrogradations, en bas) à la place des flèches ; **clic sur une ligne pour l'agrandir** (niveaux : tous les noms et niveaux) ; les noms ne couvrent plus les courbes ; les dates s'ouvrent par un clic sous les lignes.
`1.43.0` : frise de la guilde : **arrivées et départs en flèches** au-dessus et au-dessous de la ligne (promotions et rétrogradations dans une piste **Grades**), **courbe de niveau de chaque personnage** ; **Tous** montre les mêmes événements que les autres échelles, par semaine (par mois si l'historique est long), sans icônes qui se chevauchent ; invitations seulement dans la chronique ; infobulle des statistiques au thème Polypode (autres infobulles : Polypode 2.40.0).
`1.42.0` : **frise de la guilde** refaite : une piste par type d'événement sur toute la hauteur, un groupe par jour et par piste en Semaine et en Mois, textes sur deux lignes (qui, quoi) gardés dans le cadre, jour actuel et week-ends teintés ; dessin fait une fois la page affichée (frise mal placée en venant d'un autre onglet).
`1.41.0` : le **temps de jeu** du jeu (`/played`) de chaque personnage, relevé par Polypode Data, est gardé dans le journal (`playtimes`) pour la fiche des personnages du site Histoire.
`1.40.0` : bouton **Graphiques** : niveau, niveau d'objet et temps joué de vos personnages au fil du temps, répartition par niveau, classe et race, pour tous, une équipe ou un seul personnage (Retail et WoW Forever) ; titre de la fenêtre décalé quand les boutons prennent sa place.
`1.39.0` : bouton **Guilde** : chronique, membres, frise et graphiques de la guilde dans le jeu (Retail et WoW Forever), choix de la guilde si vos personnages en ont plusieurs ; relevé quotidien des niveaux et du nombre de membres par grade ; partage refusé : relevés gardés sur ce PC au lieu d'être effacés, rien n'est envoyé.
`1.38.0` : WoW Forever : **crochetage** : paliers de 75 points notés au journal (filtre « Métiers ») ; crochetage, Défense et compétences d'arme du personnage joué envoyés au site avec la chronique de guilde.

`1.37.0` : garde la **liste d'addons** confiée par Polypode Profil (« Envoyer au site Histoire », essai réservé pour l'instant au développeur), envoyée au site Histoire avec le journal (`addonShares`, dernière liste de chaque personnage).

`1.36.0` : la **race** de chaque personnage est gardée dans le journal (`races`), pour l'onglet Grille du site Histoire (l'armurerie de Blizzard ne connaît pas les personnages de bas niveau).

`1.35.2` : WoW Forever : les **Mortemines** ne sont plus annoncées « inconnues » à l'entrée (le Journal des donjons du jeu ne donne pas leurs boss) : donjon retrouvé par son numéro d'instance. Chaque boss tué d'un donjon connu note aussi son instance, pour reconnaître ce donjon dès l'entrée la fois suivante.

`1.35.1` : allemand : guillemets » « à la place de „ “, absents des polices du jeu.

`1.35.0` : avec Polypode 2.36, les textes de ses fenêtres suivent l'option **Police du thème Polypode** (police du jeu, Alegreya Sans, Arial Narrow ou Fira Sans Light), changée tout de suite. Avec un autre thème, ou une version plus ancienne de Polypode, rien ne change.
`1.34.1` : chronique de guilde : plus d'« action bloquée par le jeu » en combat, le relevé de guilde attend la fin du combat.
`1.34.0` : chronique de guilde : **sorties en donjon et en raid** avec au moins deux membres de la guilde (instance, difficulté, horaires, boss tués, fin ou partielle, membres présents), envoyées au site Histoire (Retail et WoW Forever).
`1.33.0` : chronique de guilde (WoW Forever) : points d'Héritage du personnage joué envoyés au site (liste des membres).
`1.32.1` : amis et communautés Battle.net : un seul événement pour le compte même quand un autre personnage ne voit l'ajout que des jours plus tard (30 jours).
`1.32.0` : amis et communautés Battle.net : un seul événement pour le compte, même quand plusieurs de ses personnages voient l'ajout (avant : un par personnage).
`1.31.1` : chronique de guilde : plus de message à la connexion pour annoncer le partage.
`1.31.0` : chronique de guilde : partage **actif par défaut** ; case « Partager les événements de ma guilde » pour le couper (Options, AddOns, Polypode, Histoire, et petite fenêtre au clic droit sur le bouton Histoire).
`1.30.1` : chronique de guilde : race des membres envoyée par son nom dans la langue du jeu (plus son numéro).
`1.30.0` : **chronique de guilde** : avec `/poly guilde partage` (désactivé par défaut), relevé de la guilde (journal des membres, nouvelles, calendrier, message du jour, membres avec race et métiers) envoyé au site Histoire avec le journal ; `/poly guilde` lit tout de suite. Fin des essais 1.29.x.
`1.29.1` : essai `/poly guilde` complété : nouvelles de guilde demandées comme l'onglet Nouvelles du jeu (elles restaient vides), et liste des membres de la communauté de guilde (race, deux métiers et leur niveau, cote Mythique+).
`1.29.0` : commande d'essai `/poly guilde` (alias `guild`) : ce que le jeu donne de la guilde (nouvelles, journal des membres, message du jour, membres, métiers, calendrier), résumé dans la discussion et détail gardé dans le fichier, préparation de la chronique de guilde du site.
`1.28.1` : sortie du patch 12.1.7 « Échos du Noyau-monde » (2 décembre 2026 en Europe) ajoutée aux patchs affichés.
`1.28.0` : **vérification des donjons** : à l'entrée, message dans la discussion qui dit si l'addon connaît le donjon et sur quel boss il notera la fin ; commande `/poly donjon` (détail des numéros pour compléter l'addon si le donjon est inconnu).
`1.27.1` : Retail (Midnight) : les **donjons terminés** sont de nouveau notés (le donjon n'était plus trouvé dans le Journal des donjons : nombre de boss inconnu, aucune fin notée). Difficulté de l'instance relue juste après l'entrée quand le jeu ne la donne pas encore ; une visite n'est plus coupée par ce changement de difficulté.
`1.27.0` : WoW Forever : un **donjon** est noté terminé à la mort de son **boss final** (Mutanus le Dévoreur aux Cavernes des lamentations, Edwin VanCleef aux Mortemines…), même si des boss facultatifs ont été laissés ; sans fin imposée (Gouffre de Ragefeu, Prison de Hurlevent) : tous les boss. Une **déconnexion** pendant un donjon ne coupe plus la visite : en revenant dans les 15 minutes, les boss déjà tués comptent toujours et la « partie » notée à la déconnexion est retirée.
`1.26.0` : catalogue des statistiques (catégories, noms) écrit avec les relevés, pour l'onglet **Stats** du site Polypode Histoire.
`1.25.0` : vue **Stats** aussi sur **Retail** (onglet Statistiques des hauts faits) : chiffres groupés lus, montants en pièces d'or (détail en infobulle), statistiques en texte affichées sans courbe ; relevé reporté en combat.
`1.24.0` : vue **Stats** (WoW Forever) : statistiques de tous les personnages relevées chaque jour, une colonne par personnage, progression sur 7 jours, recherche ; au survol, graphique de l'évolution avec une courbe par personnage à la couleur de sa classe.
`1.23.0` : avec Polypode 2.29, la fenêtre peut aussi prendre la place de la **fenêtre unique** (option « Placement des fenêtres » de Polypode).
`1.22.0` : avec Polypode 2.28, la fenêtre s'ouvre en **tiroir** contre la fenêtre Polypode (ou s'y aimante, selon l'option « Placement des fenêtres » de Polypode) ; pastilles de filtre aux couleurs du thème Polypode.
`1.21.0` : filtre **Connexions** inversé, comme sur le site Histoire : actif par défaut (pastille rouge avec une croix), il masque les connexions et déconnexions ; un clic les remontre.
`1.20.0` : **donjon fait en partie** : un donjon quitté avec au moins un boss tué, sans y revenir dans les 15 minutes, est noté avec le nombre de boss tués (« 2 boss sur 4 »), à l'heure de la sortie ; aussi à la déconnexion, en entrant dans une autre instance ou quand le donjon est réinitialisé.
`1.19.1` : WoW Forever : un **donjon** est noté terminé quand tous ses boss obligatoires ont été tués, dans n'importe quel ordre (avant : seulement si le dernier boss du Journal des donjons mourait en dernier ; le Gouffre de Ragefeu fini sur Oggleflint n'était pas noté). Les boss tués sont gardés après un `/reload`.
`1.19.0` : WoW Forever : la **sortie du jeu** (5 novembre 2026) est signalée comme un patch, en vert dans la liste et par un trait sur la frise ; la pastille **Ext** y est donc active.
`1.18.0` : la **guilde actuelle** de chaque personnage (nom et royaume) est aussi gardée dans le journal (`guilds`), pour que le site Histoire l'affiche et propose une vue par guilde.
`1.17.1` : licence libre **GNU GPL version 3** (fichier `LICENSE`).
`1.17.0` : **nouvelles recettes apprises** (filtre « Métiers ») : celles apprises d'un coup (maître de métier) sont regroupées par métier en un seul événement, avec les noms des trois premières ; aussi sur le site Histoire.
`1.16.1` : WoW Forever : le journal note chaque personnage sous « Prénom Nom », et non plus sous « Prénom-Royaume » (le royaume y est celui de la couche du serveur et change d'une session à l'autre : un même personnage aurait eu plusieurs entrées) ; les événements déjà notés sous les anciennes formes sont réunis au sien (liste, séances, frise). Retail inchangé.
`1.16.0` : liste du journal présentée comme une chronique (site Histoire v2) : fil vertical, grand numéro doré de chaque jour, temps joué du jour, icône de chaque événement, connexions discrètes, titres d'année et de mois soulignés ; repli inchangé ; depuis la frise, le jour cliqué est amené en haut de la liste. Filtres en pastilles (icône et nom de la catégorie, dorées quand cochées) à la place des cases à libellés abrégés.
`1.15.0` : frise : présence lisible à toutes les échelles : cases de chaleur par jour (Mois) ou par semaine (Tous) à la place des barres trop fines, fond de chaleur et total du jour en Semaine, ligne « Tous » cumulant les personnages, week-ends teintés (même représentation que le site Histoire v2).
`1.14.1` : redimensionnement par la poignée du coin corrigé : la fenêtre ne s'agrandit plus d'un coup hors de l'écran (coin haut-gauche fixe, taille bornée à l'écran).
`1.14.0` : double-clic sur la barre de titre : retour à la taille par défaut (Polypode 2.12).
`1.13.0` : Polypode Histoire en anglais, allemand, espagnol, italien et portugais du Brésil, selon la langue choisie dans Polypode (History, Chronik, Historia, Storia, Histórico) ; tout le journal, anciens événements compris, s'écrit dans la langue choisie (phrases construites à l'affichage). *Translated into English, German, Spanish, Italian and Brazilian Portuguese.*
`1.12.0` : frise : clic sur une semaine (vue Mois) ou un jour (vue Semaine) pour l'afficher.
`1.11.0` : événements supprimés (clic droit) ou retirés automatiquement gardés 120 jours dans la sauvegarde (`deleted`), pour qu'un lecteur du fichier (site Histoire) les retire aussi ; un événement supprimé à la main ne peut plus revenir par un autre client.
`1.10.2` : renom sans nom (compteur caché « Gouffres : conversion de fragments de clé de coffre », faction 2739) ni noté ni affiché.
`1.10.1` : frise : infobulle d'une session « de 21:06 à 00:20 » (la flèche s'affichait en carré vide).
`1.10.0` : vue **Frise** (boutons Liste / Frise) : axe horizontal jour, semaine, mois ou tout le journal, icônes, textes courts, infobulles, sessions de chaque personnage, patchs, importance des événements (bouton « ? »).
`1.9.1` : cases de filtre et case « Ext » déplacées en bas de la fenêtre ; titre de nouveau centré.
`1.9.0` : social : amis (du personnage et Battle.net) ajoutés ou retirés, guildes et communautés rejointes ou quittées ; filtre « Soc. ».
`1.8.0` : jouets, montures et mascottes obtenus ; paliers de renom et rangs de réputation atteints ; filtres « Col. » et « Rép. ». Nouveau fichier de sauvegarde par personnage (`PolypodeHistoireChar`) : redémarrer le jeu (un /reload ne suffit pas).
`1.7.0` : patchs annoncés à venir affichés (« à venir ») ; case « Ext » à droite du titre pour afficher ou masquer les jours de patchs et d'extensions.
`1.6.0` : jours de sortie des patchs (Midnight) en vert avec leur nom, dans les mois affichés.
`1.5.1` : filtres : libellés abrégés (Con., H-F, Gou., Don., Rai.), nom complet dans l'infobulle ; fenêtre moins large possible.
`1.5.0` : filtres dans la barre de titre (connexions, hauts faits, gouffres, donjons, raids) ; aucun coché = tout le journal.
`1.4.0` : événements d'un jour du plus récent au plus ancien ; entrée dans un gouffre, un donjon ou un raid notée, et durée affichée à la fin (gouffre, section, donjon, clé M+, boss de raid).
`1.3.0` : temps joué affiché à la déconnexion ; hauts faits affichés par leur nom (et non plus leur numéro), clic pour les ouvrir dans la fenêtre des hauts faits ; gouffres : palier lu dans l'en-tête du scénario (il valait 0 en solo) et section terminée notée.
`1.2.0` : clic droit sur une entrée pour la supprimer du journal (avec confirmation, synchronisé entre clients).
`1.1.0` : déco-reco et sessions de moins de 3 minutes non notées dans le journal.
`1.0.0` : première version : journal commun synchronisé entre clients (connexions, déconnexions, équipe groupée, gouffres, donjons, clés M+, boss de raid, hauts faits, niveaux, niveau d'objet), fenêtre Année > Mois > Jour repliable, événements de plusieurs personnages réunis, avertissement de taille et export vers l'archive Polypode Histoire Archive.
