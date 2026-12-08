# Ghetto Braqueur

Jeu d'action en monde ouvert (type GTA-like) parodique, sur l'île caribéenne de
**Puerto Ghetto**, dans les années 80, pour Android.
Appareil de référence : **Poco F5**. Jeu solo, en français, conçu pour le tactile.

1980. Marisol « La Chispa » Vega, jeune mécanicienne cubaine, débarque à Puerto Ghetto avec une
dette envers des contrebandiers. Du ghetto aux villas sur la falaise, elle gravit les échelons
de la mafia de l'île jusqu'à devenir la Marraine, avant que tout ne s'effondre. Parodie, humour
noir, néons, et fuites par la route, la mer ou les airs.

## Installer la dernière version sur le téléphone

1. Sur le téléphone, ouvrir
   **https://github.com/Malinouxi/Ghetto_braqueur/releases/download/dev/ghetto-braqueur-dev.apk**
2. Ouvrir le fichier téléchargé et accepter l'installation depuis une source inconnue
   (demandé seulement la première fois).
3. Les versions suivantes s'installent par-dessus la précédente.

Chaque push sur le dépôt reconstruit l'APK automatiquement (onglet **Actions**) et met à jour
la pré-version « dev » (onglet **Releases**).

## Dernier jalon : J5 « Missions et économie » (acte 1 jouable)

- **Planque et sauvegarde** : le studio de Marisol au-dessus de la laverie de Chucho. « Dormir »
  passe au matin, soigne et sauvegarde ; sauvegarde automatique après chaque mission réussie.
- **Missions** : donneurs avec une icône « ! » (radar, carte), « Parler », consigne en haut,
  dialogues, GPS et repère jaune ; échec : « Réessayer » au dernier point de reprise.
- **Acte 1, huit missions** : Tío Fredo, Chucho, Don Chatarra le ferrailleur et Capitaine
  Morue ; vol sur commande, braquage guidé, livraisons chronométrées, guerre contre les
  **Requins du Bitume** et finale contre **le Grand Kévin**, dette de Morue payée.
- **Garage de Tío Fredo** : les voitures s'abîment (fumée, moteur qui faiblit, épave) ;
  à l'atelier, réparer, repeindre (la police perd ta trace si elle ne te voit pas) et
  revendre les voitures volées.
- **Jobs** : taxi (taxis jaunes) et livraisons express en fourgon, niveaux qui s'enchaînent.

Jalon précédent, « Ville dense » (ville plus dense, bâtiments publics, feux tricolores,
dépanneuse, casse) : validé sur le téléphone. Prochain jalon : **J6, toute l'île** (voir
[`docs/SUIVI.md`](docs/SUIVI.md)).

## Ce qu'il y a dans la version actuelle (jalon J5)

Le jeu démarre sur **Puerto Ghetto**, devant la planque de Marisol, dans le ghetto, avec 60 $
en poche (ou là où on s'était arrêté, si une partie est sauvegardée).

- **Planque** : devant la laverie Burbujas, « Dormir (et sauvegarder) » : fondu au noir,
  réveil le matin (ou 6 h plus tard), vie pleine. Impossible avec la police aux trousses. Une
  seule sauvegarde, aussi écrite après chaque mission réussie. Horloge « Jour N · HH h MM »
  en haut à droite.
- **Missions de l'acte 1** (dans l'ordre) : « Commande spéciale » et « Peinture fraîche »
  (Tío Fredo, au garage), « Fin de mois », « Racket à la laverie » et « Le Grand Kévin »
  (Chucho, devant la planque), « Tombées du camion » et « Ferraille et plomb » (Don Chatarra,
  à la casse près du port), « Poisson pas frais » (Capitaine Morue, au port). Un donneur qui a
  une mission affiche un « ! » (aussi sur le radar et la carte) ; « Parler » ouvre la
  proposition. Mort, arrestation, voiture perdue ou trop abîmée, chrono dépassé : « Réessayer »
  ou « Abandonner ».
- **Requins du Bitume** : le gang du ghetto, en blouson bleu requin, au « QG des Requins » (sur
  la carte). Ils attaquent quand on approche, qu'on tire près d'eux ou qu'on touche l'un des
  leurs, trois tireurs à la fois au plus.
- **État des voitures** : jauge au-dessus du compteur ; chocs et balles l'abîment, le capot
  fume, le moteur faiblit puis lâche (épave).
- **Atelier de Tío Fredo** : s'arrêter en voiture sur l'emplacement bleu devant le garage, puis
  « Atelier de Tío Fredo » : réparer (selon les dégâts), repeindre (120 $, les flics perdent ta
  trace s'ils ne te voient pas), revendre une voiture volée (3 par jour, selon la gamme et
  l'état ; pas les voitures de police).
- **Jobs** : au volant d'un taxi jaune, « Faire le taxi » (prendre un client au bord du
  trottoir, s'arrêter, le déposer avant la fin du chrono) ; au volant d'un fourgon,
  « Livraisons express » (1 à 3 colis par tournée). Les niveaux s'enchaînent, plus loin et plus
  vite ; « Fin du service » pour arrêter.

- **Armes** : une **batte** gratuite posée devant la planque ; pistolet « El Chulo » (80 $),
  pistolet-mitrailleur « Tchac-Tchac » (250 $) et fusil à pompe « Bonne Nuit » (350 $), plus
  les munitions, chez la **Ferretería Paco**, à 90 m de la planque, ouverte jour et nuit.
- **Combat** : visée automatique sur la menace la plus proche (toucher une cible pour la
  verrouiller), bouton **Frapper** ou **Tirer**, bouton **Viser** pour tenir quelqu'un en
  joue, toucher le panneau de l'arme (en haut à droite) pour en changer. Passants blessés,
  sang, morts, fuite et mains en l'air ; viser un conducteur le fait sortir de sa voiture.
- **Témoins et étoiles** : un délit vu (ou un coup de feu entendu) fait courir un témoin à la
  cabine la plus proche (pastille jaune au-dessus de lui, point jaune sur le radar) ; s'il
  appelle, la police te recherche : étoiles de 1 à 5 en haut de l'écran et zone de recherche
  bleue sur le radar. Pour semer : sortir de la zone et y rester un moment.
- **Police** : commissariat et hôpital au centre-ville, patrouilles dans la circulation
  (gyrophares, sirène) et policiers à pied. En poursuite, les voitures foncent par les routes,
  puis droit sur toi, et te tamponnent ; à pied, l'équipage descend et te court après. Tirs à
  partir de 2 étoiles, barrages à partir de 3. Arrêtée en voiture, on t'arrache de ton siège.
- **Arrestation** : jauge des menottes à l'écran, puis « COFFRÉE ! » : sortie du commissariat
  avec une amende (15 % de l'argent, 25 $ au moins) et les armes confisquées.
- **Braquage express** : viser le caissier d'une supérette SUPER 24 ou d'un stand lance le
  braquage. Il lève les mains et remplit le sac ; le panneau « BRAQUAGE » montre la jauge
  d'intimidation et le sac. Le bouton **Crier** (« Le fric, vite ! ») et un coup de feu en
  l'air font monter la pression ; si on baisse l'arme ou qu'on s'éloigne, il lorgne le bouton
  puis déclenche l'alarme (deux étoiles, on garde ce qui est déjà dans le sac). Sac plein : il
  appelle la police quelques secondes après (une étoile). Caisse vide pendant 5 minutes.
  Paco, lui, ne se laisse pas braquer.

- **Des gens dans les rues** : passants habillés à la mode des années 80 selon le quartier
  (débardeurs et casquettes au ghetto, costumes pastel chez les riches, maillots à la plage). Ils marchent sur les
  trottoirs, traversent, s'assoient sur les bancs, téléphonent dans les cabines, bronzent et se
  baignent, mangent aux stands et font leurs courses. Ils esquivent les voitures, paniquent et
  fuient quand ça tourne mal.
- **Circulation** : les voitures roulent à droite, s'arrêtent aux carrefours et aux **feux
  rouges** (sauf les sirènes et ceux qui fuient une fusillade), klaxonnent quand ça bloque.
  Percutées, elles valsent pour de vrai puis reprennent leur route. On voit les conducteurs
  (et Marisol) au volant. On y croise des camionnettes, des motos et des dépanneuses qui
  emmènent une voiture accrochée.
- **Dépanneuse** : au volant de la Grúa Paco, reculer jusqu'à une voiture garée puis
  **Remorquer** (touche T) : la voiture est soulevée et suit, elle tangue et se met en travers
  dans les virages ; **Lâcher** pour la reposer.
- **La casse** : en voiture, un lampadaire ou un feu se plie au choc (à partir d'une vingtaine
  de km/h), une cabine téléphonique se renverse si on arrive fort (on ne peut plus y appeler
  la police : le témoin file vers une autre cabine ou abandonne), une bouche d'incendie
  arrachée crache un geyser qui soulève les voitures. Feu plié : le carrefour passe à l'orange
  clignotant. Les vitrines éclatent sous les balles ou sous le choc d'une voiture lancée, les
  vitres des voitures sous les balles. Tout est réparé quand on s'éloigne.
- **Braquer une voiture** : devant une voiture arrêtée, le bouton devient **Braquer** et le
  conducteur est jeté dehors.
- **Boutiques** : la supérette **SUPER 24** (près de la planque, au centre-ville et dans le
  Quartier des Palmiers), avec ses rayons et son caissier, et des stands de nourriture (Tacos
  Loco, Frita Cubana, Coco Loco à la plage, Hot Dog Paradiso à la marina), fermés la nuit.
  Icônes sur le radar et la carte. Au comptoir, le bouton devient **Acheter** : la nourriture
  soigne, le café fait sprinter plus vite, et Marisol mange en sortant.
- **Argent et vie** (en haut à droite et sous le radar) : renversée, blessée en tombant de
  haut ou abattue, Marisol peut mourir ; elle se réveille à l'hôpital avec 10 % d'argent en
  moins. Un passant renversé laisse tomber ses billets (une misère au ghetto, une liasse
  chez les riches).
- **Habillage** : vitrines avec enseignes (BODEGA CHUCHO, PRÊTS RAPIDES, HOTEL FLAMINGO...),
  stores rayés et néons allumés la nuit, tags, sacs poubelle, pneus et carcasses de voitures
  au ghetto ; lampadaires, bancs, cabines, arrêts de bus, bouches d'incendie ; serviettes et
  parasols sur les plages. Lignes électriques et terrains vagues grillagés dans les quartiers
  populaires, panneaux publicitaires des années 80 le long des grands axes, parkings.
- **Lieux** : mairie et sa place, église San Judas, caserne des pompiers, poste, école, garage
  de Tío Fredo, casse du Ferrailleur, déchetterie, entrepôts du port, hangars de
  l'aérodrome, stations-service Gas Flamingo (braquables comme les supérettes). Tous dans le
  GPS et sur la carte.
- **L'île entière** (environ 2,7 × 2,1 km plus un îlot), toujours la même : 12 quartiers
  (Ghetto, Centre-ville et ses tours, Quartier des Palmiers, Les Hauts, Grande Plage, Port,
  Marina, Golf, Aérodrome, Volcan et jungle, la Brousse, l'Îlot des Contrebandiers), environ
  2 650 bâtiments (immeubles sur rue, rangées derrière, ruelles), 29 km de routes.
- **Voitures garées selon la richesse du quartier** : épaves et breaks au ghetto, berlines au
  Quartier des Palmiers, sportives rouges dans Les Hauts. Toutes se volent.
- **Cycle jour/nuit** (une journée = 24 min), **radar** (touche pour ouvrir la carte),
  **carte** plein écran (glisser, pincer, toucher pour poser une destination) et **GPS** qui
  trace l'itinéraire par la route.
- Menu **Debug** : nouvelle partie (efface la sauvegarde), téléportation, heure, vitesse du
  temps, +100 $, soigner, toutes les armes, étoiles +1 ou effacer, faire venir une patrouille,
  aller au comptoir de la boutique suivante, circuit d'essai du J1.

## Jalon J1 : la conduite (toujours disponible dans le circuit d'essai)

- Terrain d'essai avec toutes les surfaces (asphalte, terre, sable, herbe, boue, gravier,
  béton, bois), tremplins, escalier, caisses et barils à renverser.
- Personnage à la troisième personne : course, sprint, saut.
- **Quatre voitures des années 80 à voler**, garées devant le point de départ :

  | Voiture | Style | Caractère |
  |---|---|---|
  | Grosso Familia '74 | break boisé, propulsion V8 | lourde, molle, increvable |
  | Sedanita GL | berline, traction | sage, facile à conduire |
  | Vendetta Turbo | sportive V12, phares escamotables | très rapide, nerveuse, perdue hors route |
  | Mulo 4x4 | tout-terrain, 4 roues motrices | lente sur route, reine du sable et de la boue |

- **Adhérence selon la surface** : chaque sol a son grip et sa résistance au roulement ;
  les pneus (route, sport, tout-terrain) réagissent différemment. Dérapages au frein à main.
- Effets : traces de pneus sur le dur, poussière colorée selon le sol, fumée en dérapage,
  bruit de moteur, crissements et grondement sur la terre synthétisés (aucun fichier son).
  Volume réglable (ou coupé) dans le menu **Debug** → « Son des véhicules ».
- Caméra de poursuite qui se recale derrière la voiture et élargit le champ avec la vitesse.
- Une voiture retournée se remet sur ses roues toute seule après un moment.

### Commandes tactiles

- **À pied** : joystick à gauche (il apparaît sous le doigt), glisser à droite pour la caméra,
  boutons d'action à droite. Le bouton **Action** devient **Voler** près d'une voiture garée,
  **Braquer** près d'une voiture avec quelqu'un dedans, **Acheter** au comptoir d'une boutique
  et **Crier** pendant un braquage. **Frapper** (ou **Tirer** avec une arme à feu) et **Viser** ;
  toucher le panneau de l'arme pour en changer.
- **En voiture** : Gaz, Frein (marche arrière à l'arrêt), Frein à main, Sortir ; dans une
  dépanneuse, **Remorquer** / **Lâcher**.
  Trois façons de diriger, au choix dans le menu **Debug** → « Conduite » :
  - **Joystick** (par défaut) : le joystick à gauche ;
  - **Boutons** : deux flèches gauche/droite ;
  - **Inclinaison** : tourner le téléphone comme un volant (la position neutre est prise en
    montant dans la voiture ; « Inclinaison inversée » si le sens est faux).
- Bouton **Debug** en haut à droite : stats de performance, résolution 3D, FPS max, ombres,
  anti-aliasing, sensibilité de la caméra, ralenti, réapparition, **faire apparaître une
  voiture** devant soi.

## Développement

- **Moteur** : Godot **4.7.2** (rendu Mobile, physique Jolt), GDScript typé.
- **Documentation** : [`docs/PLAN.md`](docs/PLAN.md) (plan complet et feuille de route),
  [`docs/HISTOIRE.md`](docs/HISTOIRE.md) (histoire, personnages, missions annexes) et
  [`docs/SUIVI.md`](docs/SUIVI.md) (où on en est, retours des tests, bugs connus, prochaine étape).
- Outils en ligne de commande dans `tools/` : `godot.sh` (télécharge Godot 4.7.2 si besoin),
  `test.sh` (tests), `shot.sh` (captures d'écran sans écran).

```bash
# Tests unitaires et simulations de conduite (physique à 60 images/s fixes)
godot --headless --path . --fixed-fps 60 res://tests/run_tests.tscn

# Lancer le jeu sur PC avec les commandes tactiles (simulées à la souris)
godot --path . -- --touch

# Capture d'écran automatique après 2 s (vérification du rendu)
godot --path . -- --screenshot=/chemin/capture.png

# Démonstrations automatiques sur le circuit d'essai : dérapage en sportive, 4x4 dans le sable
godot --path . res://scenes/test/test_level.tscn -- --touch --demo-drive --screenshot=/chemin/derapage.png --screenshot-delay=3.4
godot --path . res://scenes/test/test_level.tscn -- --touch --demo-sand --screenshot=/chemin/sable.png --screenshot-delay=3

# Sur l'île : lieu de départ, heure, destination GPS, carte ouverte, vue aérienne
# (le délai de capture compte à partir de la fin du chargement)
godot --path . -- --at=Centre-ville --hour=21.5 --screenshot=/chemin/nuit.png
godot --path . -- --gps="Les Hauts" --map --screenshot=/chemin/carte.png --screenshot-delay=1
godot --path . -- --overview=-150,1500,700,0,-32 --hour=11 --screenshot=/chemin/ile.png

# Devant un objet (mobilier, vitrine...), tout casser autour, mesurer les performances
godot --path . -- --at=Centre-ville --near=feu,12 --casse=25 --screenshot=/chemin/casse.png
godot --path . -- --at=Centre-ville --bench=10
```

Sur PC : clic pour contrôler la caméra, ZQSD pour bouger, Espace pour sauter, Maj pour
sprinter, E pour voler une voiture (ou en sortir) et pour acheter au comptoir (touches 1 à 9
dans le menu), M pour la carte, F1 pour le menu de debug,
Échap pour libérer la souris. En voiture : Z/S (ou flèches) pour accélérer et freiner, Q/D pour tourner, Espace
pour le frein à main, T pour remorquer avec la dépanneuse. Une manette fonctionne aussi (gâchettes, stick gauche, RB).

### Arborescence

```
scenes/    scènes Godot (joueur, interface, niveaux)
scripts/   code GDScript (core = services globaux, actors, ui, vehicles, world)
data/      données (véhicules et quartiers en .tres)
shaders/   terrain, mer, routes, bâtiments, radar
tests/     tests unitaires et simulations (tests/unit/test_*.gd)
docs/      plan, histoire et suivi
tools/     scripts : Godot, tests, captures d'écran
ci/        clé de signature de debug Android (mot de passe public « android »)
```

La clé dans `ci/` est une clé de **debug** standard, volontairement publique : elle permet à
chaque APK de s'installer par-dessus le précédent. La clé de publication, si on publie un jour,
sera stockée dans les secrets GitHub et jamais dans le dépôt.
