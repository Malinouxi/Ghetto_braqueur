# Plan « Fun » : donner envie de rejouer

Rédigé le 20 décembre 2026, après la version 1.3.0 (« Vie »), à la demande du joueur :
« Que proposes-tu pour améliorer le gameplay et le fun du jeu ? », puis « Fais le plan
détaillé de tout ce que tu proposes ».

Rien n'est commencé. Ce plan se prend jalon par jalon, comme les précédents. Chaque étape
fait un commit (« Bitume (2/6) : ... ») et doit se jouer sur le téléphone, et chaque jalon
se termine par une liste numérotée de points à tester.

## Sommaire

0. [Constat et principes](#0-constat-et-principes)
1. [Jalon « Bitume » : cascades, sensations, tuning](#1-jalon--bitume--cascades-sensations-tuning)
2. [Jalon « Les Affaires » : business, territoires, équipe](#2-jalon--les-affaires--business-territoires-équipe)
3. [Jalon « Cabines » : défis, collection, carnet, annexes](#3-jalon--cabines--défis-collection-carnet-annexes)
4. [Jalon « Acte 4 : Les Hauts »](#4-jalon--acte-4--les-hauts-)
5. [Jalon « Acte 5 : À crédit » → version 2.0](#5-jalon--acte-5--à-crédit---version-20)
6. [Économie : ce que ça rapporte, ce que ça coûte](#6-économie--ce-que-ça-rapporte-ce-que-ça-coûte)
7. [Règles communes à toutes les étapes](#7-règles-communes-à-toutes-les-étapes)
8. [Questions au joueur avant de commencer](#8-questions-au-joueur-avant-de-commencer)

---

## 0. Constat et principes

**Ce qui marche** : le monde est riche et réagit (conduite, mer, air, police à cinq
étoiles, vie des rues, braquages, urgences, petites histoires).

**Ce qui manque pour avoir envie de rejouer** :

| Manque | Pourquoi ça compte |
|---|---|
| L'argent ne sert plus à grand-chose après les armes lourdes | La banque rapporte 10 000 $, le minigun coûte 9 000 $ ; ensuite, plus rien à acheter, sauf réparer et repeindre. |
| Rien ne récompense le jeu libre | Conduire vite, drifter, frôler les voitures, semer la police : aucun score, aucun dollar. C'est pourtant ce qu'on fait 70 % du temps. |
| L'histoire s'arrête à mi-chemin | 23 missions, acte 3 allégé (ni élection ni blanchiment), actes 4 et 5 absents : pas de Fortuna, pas de *La Dolce Mafia*, pas de fin. |
| On ne voit pas son ascension | Le port verse sa part, mais rien d'autre sur la carte ne montre qu'elle monte. |
| Peu de raisons de fouiller l'île | Les sauts uniques, la cabane, le magot de l'îlot, et c'est tout. |

**Principes** (repris du plan de départ) :

- **Le fun d'abord**, et des **sessions courtes** : chaque nouveauté doit pouvoir se jouer en
  1 à 10 minutes sur le téléphone.
- **Réutiliser les systèmes en place** : étapes de mission (`MissionStep`), `GangCrew`,
  `SiteGuards`, `ResponderCar`, `Race`, `PortBusiness`, `StuntJumps`, `Workshop`, les cabines
  de `Breakables`. On ajoute des règles, pas de nouveaux moteurs.
- **L'ordre compte** : on commence par ce qui se sent à chaque minute (la conduite), puis ce
  qui donne un but à l'argent, et l'histoire en dernier, parce qu'elle s'appuie sur tout le
  reste (équipe, business, garage).

| Ordre | Jalon | Version | Ampleur |
|---|---|---|---|
| 1 | Bitume | 1.4.0 | 6 étapes |
| 2 | Les Affaires | 1.5.0 | 6 étapes |
| 3 | Cabines | 1.6.0 | 6 étapes |
| 4 | Acte 4 : Les Hauts | 1.7.0 | 6 étapes, 7 missions |
| 5 | Acte 5 : À crédit | 2.0.0 | 6 étapes, 6 missions, 3 fins |

Les jalons 1 à 3 sont **indépendants** : on peut les prendre dans un autre ordre si le joueur
préfère. Les actes 4 et 5 se servent de l'équipe (jalon 2, étape 4) et du garage (jalon 1,
étape 5) ; sans eux, ils se font avec des complices écrits, comme au J8.

---

## 1. Jalon « Bitume » : cascades, sensations, tuning

> ✅ **Fait** (6 étapes, version 1.4.0, décembre 2026) : détail de ce qui a été fait, et de
> ce qui a changé par rapport à ce plan, dans [`SUIVI.md`](SUIVI.md) (« Bitume : avancement »).

**Critère de fin** : une balade de 10 minutes en voiture, sans mission, rapporte de l'argent
et donne envie de battre son record ; le joueur a une voiture « à lui », préparée chez Fredo.

### Bitume (1/6) : score de cascades

**Pour le joueur** : au volant (voiture, moto, quad), les figures s'affichent en néon en bas
de l'écran et s'enchaînent en combo :

| Figure | Condition (à régler sur le téléphone) | Points |
|---|---|---|
| **Drift** | `skid_amount` > 0,45 au-dessus de 40 km/h, angle entre le cap et la vitesse > 20° | 10 par dixième de seconde, × l'angle |
| **Vol plané** | toutes les roues en l'air plus de 0,6 s (les sauts uniques de `StuntJumps` comptent en plus) | 50 par seconde, bonus si elle retombe droite |
| **Deux roues** | voiture sur deux roues plus de 1 s | 40 par seconde |
| **Frôlé !** | une voiture de la circulation passe à moins de 1,2 m, vitesse relative > 50 km/h, sans choc | 100 |
| **Contresens** | sur la voie d'en face d'une avenue, au-dessus de 60 km/h | 15 par seconde |
| **Entre deux flics** | passer entre deux voitures de police à moins de 4 m l'une de l'autre | 300 |
| **Barrage forcé** | traverser un barrage de police (`build_roadblock`) | 500 |
| **Tonneau** | un tour complet sur le côté et retombée sur les roues | 400 |

- **Multiplicateur** ×1 à ×5 : il monte d'un cran par figure enchaînée en moins de 2,5 s.
  **Un choc casse tout** : `_check_impact` au-delà d'un seuil, ou une baisse de `health`.
  Combo cassé : « ¡ CHOCADO ! » en rouge, rien n'est payé.
- **Encaissé** 2,5 s après la dernière figure : 1 $ pour 10 points, plafonné à 1 500 $ par
  combo, toast vert. Pendant une mission, les points comptent sans rien payer : on ne gagne
  pas d'argent en route vers un braquage.
- **Record** du plus gros combo (`flags["record_cascade"]`), annoncé en jaune s'il tombe.
  Fanfare `SoundKit` courte à chaque palier du multiplicateur.

**Technique** :

- `StuntScore` (`scripts/world/stunt_score.gd`, nœud « Cascades » de l'île, créé à côté de
  `StuntJumps`) : lit le véhicule conduit (`Player.vehicle`). Les figures sont des fonctions
  pures et testables (`drift_points(skid, angle, speed, delta)`...).
- Frôlés : `Traffic._cars` exposé en lecture (`Traffic.cars_near(p, r)`, grille de 32 m comme
  `Breakables.GRID`) ; seulement les voitures à moins de 8 m, quatre au plus.
- Contresens : `Traffic.nearest_track(p, heading)` donne la voie et son sens.
- Pour les tonneaux, on cumule le roulis tant qu'elle est en l'air ou sur le côté.
- HUD : `StuntHud` (enfant du HUD), une ligne au-dessus des boutons de conduite, police
  `UiStyle.retro_font()`, pas de nouveau matériau.
- Bateaux : les figures du jet-ski (`Boat.tricks`) entrent dans le même combo (« Vrille »).

**Tests** (`test_stunt_score.gd`) : barème de chaque figure, un choc casse le combo, le
paiement est plafonné, rien n'est payé en mission, un frôlé à 1,1 m compte et un choc ne
compte pas, record sauvegardé. **Capture** : `--combo` (berline lancée à 90 km/h sur une
avenue, circulation dense, HUD des cascades visible).

### Bitume (2/6) : sensations (ralenti, coups, caméra)

**Pour le joueur** :

- **Ralenti** de 0,8 s quand une voiture qu'elle a touchée explose à moins de 25 m, quand
  elle s'envole d'un tremplin, au dernier gangster d'une bande, et quand elle force un
  barrage.
- **Petit arrêt sur image** (40 à 70 ms) aux gros chocs, aux coups de batte, au dernier coup
  de feu sur un policier : le coup « pèse ».
- **Caméra de saut** : sur un saut unique ou un vol plané de plus de 1,5 s, la caméra passe
  de côté, plus bas, puis revient en douceur à l'atterrissage.
- Pas de réglage (choix du joueur) : le ralenti est toujours là, court et pas trop souvent.

**Technique** :

- `SlowMotion` (statique, `scripts/core/slow_motion.gd`) : une seule source de vérité pour
  `Engine.time_scale`. Demandes avec priorité et durée (`request(scale, seconds, priority)`),
  la plus forte gagne, remise à 1 en sortie et dans `cleanup()` des tests. `StuntJumps` et
  `SeaJumps` (qui touchent `Engine.time_scale` chacun de leur côté aujourd'hui) passent par
  lui. Le menu Debug aussi.
- Arrêt sur image : `SlowMotion.hit_stop(ms)`, plafonné à un toutes les 0,5 s.
- Son : les lecteurs suivent `time_scale` (`AudioServer.playback_speed_scale`), pour un
  ralenti grave et « cinéma ».
- Caméra : `CameraRig.stunt_cam(vehicle, seconds)`, avec un angle tiré parmi trois qui ne
  traverse pas le décor (rayon vers le véhicule).

**Tests** : priorités, durée, remise à zéro, `StuntJumps` passe par `SlowMotion`, pas deux
ralentis coup sur coup.

### Bitume (3/6) : tuning chez Tío Fredo

**Pour le joueur** : un nouveau bouton « Préparer » au menu de l'atelier. Fredo commente
chaque pièce (« Un turbo ? Petite, ce moteur a vu Fidel jeune. »).

| Pièce | Niveaux | Effet | Prix (à équilibrer) |
|---|---|---|---|
| Moteur | 1 à 3 | `power_kw`, `max_drive_force` ×1,12 / 1,25 / 1,4, `top_speed_kmh` +6 / 12 / 20 % | 800 / 2 000 / 4 500 $ |
| Pneus | route, sport, tout-terrain | `tire` (`Surfaces.Tire` : l'adhérence par surface change vraiment) | 300 $ |
| Freins | 1 à 2 | `brake_force` ×1,2 / 1,45 | 500 / 1 200 $ |
| Suspension | sport ou rehaussée | sport : `suspension_rest` −25 %, `anti_roll` +40 % ; rehaussée : +30 % de garde au sol, idéale pour le volcan | 600 $ |
| Blindage | 1 à 2 | `armor` +0,3 / +0,6, masse +8 / 15 % | 3 000 / 6 000 $ |
| Pneus increvables | oui | (prépare l'étape suivante, si les balles crèvent les pneus) | 1 500 $ |
| **Hydrauliques** (lowrider) | oui | bouton « Hop ! » : la caisse saute sur ses ressorts (impulsion verticale aux quatre coins), danse à l'arrêt | 1 500 $ |

- La voiture garde ses pièces tant qu'elle existe. Pour les garder longtemps, il y a le
  garage de la planque (étape 5).
- Pas sur les véhicules de police ni de service ; pas de blindage sur les deux-roues.

**Technique** :

- `VehicleTuning` (`scripts/vehicles/vehicle_tuning.gd`, `Resource`) : les niveaux de chaque
  pièce et `apply(data) -> VehicleData`, qui travaille sur une **copie** (`data.duplicate()`) :
  les `.tres` sont partagés par toutes les voitures du même modèle. `Vehicle.tuning`
  (optionnel), et `Vehicle.retune()` reprend `data` et les paramètres qui en découlent.
- Hydrauliques : `Vehicle.hop()`, des impulsions aux points d'attache des roues ; bouton du
  HUD seulement si la pièce est montée.
- Menu : `WorkshopMenu` gagne une seconde page (liste de pièces, niveau actuel, prix, gris
  si trop cher), avec les mêmes boutons que la première.

**Tests** (`test_tuning.gd`) : chaque pièce change la bonne valeur, le `.tres` d'origine
n'est pas touché, les prix, ce qu'on refuse (police, deux-roues), et l'effet en conduite
(une berline moteur 3 va plus vite sur 200 m de ligne droite, des pneus tout-terrain
adhèrent mieux sur le sable). **Capture** : `--atelier=preparer`.

### Bitume (4/6) : nitro

**Pour le joueur** : la pièce « Nitro » (2 500 $, trois charges) ajoute un bouton flamme
au HUD de conduite. Une charge dure 2,5 s : poussée ×1,8, vitesse de pointe +25 %, champ de
vision qui s'élargit, flammes bleues aux échappements, sifflement. Les charges reviennent
une par une, une toutes les 20 s. Une vraie arme de fuite : une charge au bon moment sème
une voiture de police.

**Technique** : `Nitro` (enfant du véhicule, comme `TowHitch`), force ajoutée dans
`Vehicle._physics_process` via `engine_factor()`. Flammes : `GPUParticles3D` avec le
matériau des fumées de roues teinté, **préparées par `ShaderWarmup`** (pas de compilation en
jeu). Son `SoundKit` « nitro » (souffle filtré, préparé au chargement). `CameraRig.fov_kick`.
Les combos du (1/6) donnent un bonus « Nitro ! » quand une figure est faite sous nitro.

**Tests** : charges, recharge, poussée seulement roues au sol, aucun effet si la pièce
n'est pas montée.

### Bitume (5/6) : garage de la planque

**Pour le joueur** : une porte de garage s'ouvre à côté de la laverie de Chucho. Elle y
range jusqu'à **deux voitures** (puis quatre, à 5 000 $). Chaque voiture garde son modèle,
sa couleur, ses pièces et son état. En sortant de la planque, ses voitures sont devant. Une
voiture rangée **ne disparaît jamais**, et une épave rangée revient réparée le lendemain,
contre 50 % du prix de Fredo (« Le cousin de Chucho est carrossier... »). Les bateaux et ce
qui vole ont leur place plus tard (villa de l'acte 4).

**Technique** :

- `Garage` (`scripts/world/garage.gd`) : emplacement devant la porte, comme
  `Workshop.in_bay`. Il garde des fiches (fichier du `.tres`, couleur, `VehicleTuning`,
  `health`, dégâts) dans `GameState.flags["garage"]` (tableau de dictionnaires simples).
- Sauvegarde : `SaveGame.VERSION` 2, `migrate()` (une partie de version 1 a un garage vide).
- Les voitures sortent garées (`ParkedCars`), jamais remplacées par la circulation tant
  qu'elles sont dans le quartier.

**Tests** : ranger et ressortir (mêmes pièces, même couleur), sauvegarde et relecture, la
migration de la version 1, plein → refus, une voiture de police refusée.

### Bitume (6/6) : courses de rue la nuit, version 1.4.0

**Pour le joueur** : de 21 h à 4 h, un attroupement avec des voitures aux phares allumés
attend à trois endroits (ghetto, port, avenue du front de mer). « Courir » : elle **mise**
(100, 500 ou 2 000 $) contre trois pilotes sur un parcours de rues. Gagner rapporte le pot
(×3), perdre fait perdre la mise. Les rivaux ont des voitures préparées, et il faut le
tuning pour gagner les grosses mises. Un policier qui voit passer la course donne une
étoile.

**Technique** :

- `StreetRace` (hérite de `Race`) : départ, portes (`Race.compose`), classement.
- Rivaux : `RacerCar` (hérite de `ResponderCar`, qui roule déjà en physique sur un
  itinéraire de `map.graph.route`), qui vise la porte suivante. Vitesse réglée par niveau,
  avec un peu d'**élastique** (plus rapide quand il est loin derrière, plus lent quand il est
  loin devant) pour garder la course serrée.
- Classement à l'écran (1/4, 2/4...) dans `MissionHud`. Lieux et horaires dans `L.STREET_RACES`.

**Tests** : la mise est retirée puis le pot rendu, classement, les rivaux finissent la course
seuls (test sans elle), pas de course le jour.

**Fin de jalon** : README, tableau des jalons, `SUIVI.md`, version 1.4.0, liste à tester.

---

## 2. Jalon « Les Affaires » : business, territoires, équipe

**Critère de fin** : la carte montre ce qui est à elle ; l'argent sert à acheter des
affaires qui en rapportent ; défendre un quartier est un moment fort.

### Affaires (1/6) : acheter des business

**Pour le joueur** : des panneaux « SE VENDE » sur des commerces. Sur la carte, une icône
(dollar barré quand ce n'est pas encore à elle).

| Business | Où | Prix | Rapport par jour | Avantage |
|---|---|---|---|---|
| **Taller Tío Fredo** (associée) | ghetto (garage existant) | 4 000 $ | 200 $ | −20 % sur tout le tuning |
| **Arcade Galaxia** | Rue de l'Arcade | 8 000 $ | 400 $ | bornes jouables (jalon 3) |
| **Vidéo-club VHS Paradiso** | Rue du Vidéo-Club | 12 000 $ | 600 $ | le receleur prend 20 % au lieu de 30 % (blanchiment) |
| **Food truck Cubano** | Grande Plage | 5 000 $ | 250 $ | sandwich = soin complet, gratuit |
| **Discothèque Saturno** | centre-ville | 25 000 $ | 1 200 $ | une étoile de moins à la sortie (« alibi ») une fois par jour |
| Port (existant) | port | (acte 2) | 1 000 $ | hors-bord de course |
| Casino *Le Flamant Rose* | Les Hauts | (acte 4) | 3 000 $ | — |

- **Récupération** (choix du joueur, changé le 20 décembre) : chaque business met son rapport
  du jour dans sa **caisse**, à partir du lendemain de l'achat, jusqu'à un **plafond** de trois
  jours (au-delà, le gérant « oublie » de compter). Elle vient la vider sur place, devant la
  porte (« Vider la caisse : 600 $ »). Raison de faire le tour de ses affaires, et ce qu'on
  risque de perdre quand les rivaux s'en prennent à un business (étape 2).
- Le port garde son versement automatique de l'acte 2 (Chucho lui apporte sa part).
- À l'achat : réplique de l'ancien patron, puis l'enseigne « SE VENDE » laisse place au néon
  rose Chispa « DE LA CHISPA ».

**Technique** :

- `BusinessData` (`data/business/*.tres`) : nom, type de bâtiment, prix, rapport, plafond,
  avantage (`perk`). `Businesses` (« Affaires », nœud de l'île) : achat, caisse
  (`flags["affaires"]` : jour compté et somme dans la caisse par business), avantages.
  `PortBusiness` ne change pas.
- Bâtiments : nouveaux types dans `LandmarkModel` (`ARCADE`, `VIDEOCLUB`, `DISCO`), ajoutés
  **en fin de `L.SERVICES`** (comme le centre commercial et la banque) pour ne pas
  renuméroter l'île. Façades en boîtes avec enseignes `NeonSigns` (mots dans
  `ZoneData.neon_words`), à refaire dans Blender si le joueur veut. Le food truck est un
  véhicule de service garé (`body_style` `foodtruck`).
- Carte : `MapScreen` gagne une couche « Affaires » (icône, rapport du jour).

**Tests** : achat refusé si elle est trop pauvre, caisse qui se remplit par jour (jours
sautés compris) jusqu'au plafond, vidée seulement sur place, le port garde son comportement,
les avantages s'appliquent (prix de Fredo, commission du receleur, alibi), sauvegarde. **Capture** : `--near=business,arcade`, `--map` avec la couche Affaires.

### Affaires (2/6) : les rivaux s'en prennent à ses affaires

**Pour le joueur** : de temps en temps (au plus une fois par jour de jeu, jamais pendant une
mission ni à plus de 2 étoiles), un bipeur sonne : « Les Requins rackettent l'Arcade ! ».
Elle a 3 minutes pour y aller : une bande (4 à 6) attend devant, le gérant mains en l'air.
Gagné : prime de 300 $. Trop tard : la bande **vide la caisse** et le néon reste éteint
jusqu'au lendemain (un business vidé souvent attire moins les raids : rien à prendre).

**Technique** : `BusinessRaid` (une `MissionData` construite à la volée, comme les jobs :
`StepGoTo` avec `time_limit`, puis `StepEliminate` avec la bande de `GangCrew`), lancée par
`Businesses`. Le **bipeur** arrive ici : `Pager` (HUD), bip `SoundKit`, numéro et texte,
réutilisé au jalon 3.

**Tests** : jamais en mission ni à 3 étoiles, une fois par jour au plus, échec = caisse
vidée, néon éteint jusqu'au lendemain.

### Affaires (3/6) : territoires

**Pour le joueur** : le ghetto, le port et le centre-ville sont découpés en **12 secteurs**,
coloriés sur la carte : bleu pour les Requins du Bitume, turquoise pour les Barracudas (port),
gris pour le neutre, rose pour elle.

- **Prendre un secteur** : entrer dans un secteur ennemi avec une arme à la main et abattre
  trois de ses membres déclenche « Guerre de territoire ». Trois vagues de plus en plus
  armées (batte, pistolet, PM), puis 45 s à tenir. Gagné : le secteur passe au rose.
- **Ce qu'il rapporte** : 100 $ par jour (dans la caisse de la laverie, à la planque), ses gars en rose sur les perrons et les points « mur » (des passants
  `StreetLife` habillés à ses couleurs), et pas de racket des rivaux dans ses rues.
- **Contre-attaques** : un secteur à elle peut être attaqué, au plus un à la fois, seulement
  quand elle est à moins de 300 m (pas de perte injuste quand elle est à l'autre bout de
  l'île). Ignoré pendant 5 minutes, il est perdu.
- Tout prendre : « Reine du ghetto » (fanfare, 5 000 $, tenue rose pour ses gars).

**Technique** :

- `Turf` (`scripts/gangs/turf.gd`) : secteurs (polygones en dur dans `L.TURFS`, tracés sur
  les rues pour suivre les pâtés de maisons), propriétaire dans `flags["turf_<n>"]`.
- `TurfWar` : vagues de `GangCrew` (`spawn` sur `free_spots` au bord du secteur, `provoke`),
  `MAX_SHOOTERS` inchangé.
- Look par secteur : `CharacterLook` des passants de `StreetLife` tiré selon le propriétaire
  (graine du point : rien ne bouge ailleurs).
- Carte : polygones semi-transparents (couche de `MapScreen`).

**Tests** : prise de secteur (vagues, minuterie), contre-attaque seulement à portée, revenus,
sauvegarde, les passants d'un secteur rose changent de tenue sans changer de place.
**Capture** : `--turf=3` (guerre lancée dans le secteur 3).

### Affaires (4/6) : son équipe

**Pour le joueur** : dans un secteur à elle, le bouton « Recruter » sur un de ses gars le
fait la **suivre** (deux au plus). Ils la suivent à pied, montent dans sa voiture (places
passager), tirent sur ce qui l'attaque (gangsters, policiers quand elle est recherchée),
et se mettent à couvert derrière les voitures. Bouton « Reste ici / Suis-moi ». Un équipier
tué est perdu (« Pobre Ramón... »). Plus tard, il y aura des recrues spéciales (acte 4).

**Technique** :

- `Follower` (`scripts/gangs/follower.gd`) : hérite de `Gangster` (cible du combat, poses,
  tir), avec une conduite de suite à pied (vise un point derrière elle, rattrape au sprint,
  téléporté hors de vue s'il est perdu à plus de 80 m).
- En voiture : assis comme le conducteur des `TrafficCar` (`CharacterVisual` enfant du siège),
  et il tire par la fenêtre (pose du haut du corps).
- Tir : par `GangCrew.fire` (même balistique, `MAX_SHOOTERS` partagé). Les policiers les
  prennent pour cible (`Combat.TARGET_GROUP`).
- `Vehicle.seats` : places passager par modèle (deux pour une berline, zéro pour une moto,
  une pour un quad).

**Tests** : il suit, monte, descend, tire sur un gangster hostile et jamais sur un passant,
il est perdu quand il meurt. **Capture** : `--equipe=2` (deux équipiers derrière elle).

### Affaires (5/6) : l'élection du Maire Probité (fin de l'acte 3)

**Pour le joueur** : le Maire Gérard Probité (donneur, devant la mairie) a besoin d'elle.
Quatre missions courtes et absurdes, avec les systèmes en place :

1. **« Affiches »** : coller 8 affiches du maire sur les panneaux publicitaires (`StepCollect`
   sur les pubs de `StreetInfra`) en 4 minutes, en arrachant celles de l'adversaire.
2. **« Le caniche »** : voler le caniche du candidat adverse (`StepSteal` d'une voiture où il
   attend) et le ramener sans une égratignure (`health` > 0,8).
3. **« Bourrage d'urnes »** : livrer trois cartons de bulletins à trois bureaux de vote
   (école, poste, église), la police aux trousses à deux étoiles (`StepGoTo` avec `chasers`).
4. **« Le débat »** : le jour du débat télévisé, faire sauter la camionnette de l'adversaire
   devant la mairie sans être vue (cône de vue des vigiles, comme `StepVilla`).

Probité élu : la police l'oublie plus vite (zone de recherche −20 %) et les amendes baissent
de moitié. Rang « Lieutenant » confirmé.

**Technique** : `MissionData` en `.tres` (`probite_1` à `_4`), donneur `probite` dans
`MissionCatalog.GIVERS`. Nouvelle étape `StepPlant` (poser un objet sur un point et le tenir
2 s, réutilisée pour les affiches et les bombes) ; le reste existe déjà.

**Tests** : chaque mission se joue en entier en test (comme les missions existantes), les
effets de l'élection.

### Affaires (6/6) : équilibrage et version 1.5.0

Revoir les prix et les revenus des business, des territoires, du tuning et des cascades
ensemble (tableau de la partie 6) ; `--endurance=30` avec des territoires et des raids ; README,
tableau des jalons, `SUIVI.md`, liste à tester.

---

## 3. Jalon « Cabines » : défis, collection, carnet, annexes

**Critère de fin** : il y a toujours quelque chose de court à faire là où elle est ; on a
envie de fouiller l'île ; les donneurs annexes de l'histoire donnent des armes qui changent
la façon de jouer.

### Cabines (1/6) : les cabines qui sonnent

**Pour le joueur** : quand elle passe à moins de 15 m d'une cabine en état de marche, il
arrive qu'elle **sonne** (sonnerie en 3D, petite icône sur le radar). Décrocher lance un
**défi chronométré** de 1 à 3 minutes, à faire ou à refuser :

| Défi | Exemple de réplique |
|---|---|
| **Carnage** : X gangsters avec l'arme imposée | « Les Requins ont traité ma mère de flamant. 10 Requins, la batte, 90 secondes. » |
| **Démolition** : faire sauter N voitures | « J'ai une assurance à toucher. Cinq voitures, deux minutes. » |
| **Le type en chemise jaune** : une cible marquée qui s'enfuit en voiture | « Il me doit 40 $. Il ne doit plus rien à personne, tu me suis ? » |
| **Livraison intacte** : une valise à porter en voiture sans choc (`health`) | « C'est de la porcelaine de Limoges. Et des explosifs. Surtout de la porcelaine. » |
| **Contre la montre** : traverser l'île en moins de X | « Ma femme accouche à l'hôpital. Moi je suis au port. Va lui dire. » |
| **Pas vue** : tenir 2 minutes à 3 étoiles sans être vue | « Les flics m'ennuient. Occupe-les. » |

- Prime de 200 à 1 500 $ et record par défi (`flags["record_cabine_<id>"]`).
- Au plus un appel par cabine et par jour ; jamais en mission ni dans les 2 minutes après un
  défi.

**Technique** : `PayphoneCalls` (« Cabines », nœud de l'île) lit les cabines de `Breakables`
(`point_broken(idx)` les exclut). `ChallengeData` (`data/challenges/*.tres`) : le défi est
une `MissionData` construite à la volée (comme les jobs), avec de nouvelles étapes
`StepKillCount` (abattre N cibles d'un type, arme imposée prêtée par `StepGive` et reprise à
la fin) et `StepDestroy` (N véhicules, via `EventBus.vehicle_exploded`). Sonnerie
`SoundKit` « sonnerie » en `AudioStreamPlayer3D` posé sur la cabine.

**Tests** : une cabine cassée ne sonne pas, les fréquences, chaque type de défi réussi et
raté, l'arme prêtée est rendue. **Capture** : `--cabine=carnage`.

### Cabines (2/6) : cassettes et flamants

**Pour le joueur** :

- **30 cassettes pirates** cachées : sur les toits (échelles de secours), sous les pontons,
  au fond du cratère, sur le cargo, dans la jungle, sur l'îlot. Ramassées : « Cassette
  12/30 ». Toutes les six cassettes, une **nouvelle musique** pour l'autoradio (italo-disco,
  hip-hop naissant, merengue, ballade synthé, « Puerto Ghetto Nights »). Bouton « Radio »
  au volant pour changer de morceau.
- **40 flamants roses en plastique** de Don Fortuna, plantés dans les endroits riches
  (pelouses des Palmiers, golf, marina, Les Hauts) : en casser un fait « crac » et rapporte
  50 $. Tous cassés : Don Fortuna est furieux et lui envoie ses hommes (petite fusillade
  écrite), récompense **Pistolet plaqué or** (dégâts du pistolet ×1,5, brille au soleil).

**Technique** :

- `Collectibles` (« Collection », dernière passe du générateur, **nouveau sel 163**, graine
  par endroit) : places tirées dans des listes de lieux candidats (`map.ladders`, toits avec
  échelle de secours de `BuildingDetails`, `wild_spots`, ponton, cargo...), plus 8 places
  écrites à la main pour les plus vicieuses. Cassette en MultiMesh qui tourne (shader de
  sommets, `RETRO_VERTEX`), flamants = le maillage des pavillons, cassables comme le mobilier
  de `Breakables`.
- Musique : nouvelles boucles dans `MusicSynth.SONGS`, calculées dans un fil **seulement
  quand elles sont débloquées** (mémoire du téléphone). Morceau courant dans `Settings`.

**Tests** : nombre de places et aucune dans un mur ou dans l'eau (comme les tests du
générateur), ramassage et sauvegarde, déblocage d'une musique, flamants cassés réparés ou non
(décision : jamais réparés). **Capture** : `--near=cassette`, `--near=flamant`.

### Cabines (3/6) : le carnet et les codes de triche

**Pour le joueur** :

- Un **carnet** dans le menu pause : kilomètres parcourus (à pied, en voiture, en bateau, en
  vol), voitures volées, policiers semés, plus gros combo, meilleure course, sauts uniques,
  cassettes, flamants, territoires, missions, défis, **pourcentage de jeu complété**. Ton
  parodique (« Gens renversés : 214. Excuses présentées : 0. »).
- **Codes de triche composés sur une cabine** (les années 80 obligent) : décrocher sans
  appel entrant fait apparaître un cadran. Par exemple 555-PLUIE (pluie), 555-TANK (le
  véhicule le plus solide), 555-FLAMANT (pluie de flamants), 555-PIOU (les passants ont des
  armes), 555-ZEN (plus aucune étoile). Une partie qui a triché le dit dans le carnet
  (« Tricheuse »), sans rien bloquer.

**Technique** : `Stats` (compteurs dans `GameState.flags["stat_*"]`, incrémentés par des
écouteurs de l'`EventBus`), `Completion.percent()` (liste des choses à faire, pondérée).
Page « Carnet » de `PauseMenu`. Cadran : `PhoneDial` (interface, boutons 0 à 9 avec les
lettres du clavier de téléphone), `Cheats.apply(code)`.

**Tests** : compteurs, pourcentage (0 % au début, 100 % avec tous les drapeaux), chaque code.

### Cabines (4/6) : Mamie Paulette et le Prophète du parking

Donneurs annexes de `HISTOIRE.md`, trois missions chacun, avec une arme à la clé.

- **Mamie Paulette** (Quartier des Palmiers, rue de la Mamie) : vendettas de voisinage.
  1. « La haie » : raser la haie trop haute du voisin à la tondeuse (voiturette du golf) ou
     à la voiture.
  2. « Le chat insolent » : rattraper le chat qui a volé son dentier (une cible rapide sur
     les toits et les murets).
  3. « Le club de bridge » : faire peur au club rival (cabossage de voitures, `StepDestroy`).
  Récompenses : **rouleau à pâtisserie** (mêlée, assomme : le passant tombe et se relève),
  puis le **fusil de chasse de feu son mari** (deux coups, recharge longue, très puissant).
- **Le Prophète du parking** (centre-ville, frère Ezequiel des histoires de rue) :
  préparatifs pour la fin du monde nucléaire.
  1. « Les conserves » : braquer trois supérettes en 5 minutes (`StepRob`).
  2. « L'abri » : voler une bétonnière (nouveau véhicule de service) et la livrer.
  3. « Le signe » : allumer trois bûchers sur la plage (lance-flammes prêté).
  Récompense : **cocktails Molotov** (projectile qui met le feu au sol, réutilise `Burning`
  et le feu des urgences).

**Technique** : nouvelles `WeaponData` (`rouleau`, `fusil_chasse`, `molotov`), modèles dans
`WeaponModel` ; « assommer » = un état du passant (`Pedestrian.knock_out(s)`).

### Cabines (5/6) : le Pêcheur Philosophe et le Caddie

- **Le Pêcheur Philosophe** (pontons) : pêche « sportive ».
  1. « La pêche à la dynamite » : lancer des grenades dans des bancs de poissons (taches qui
     bougent sur l'eau) depuis un bateau.
  2. « Le dauphin » : poursuite d'un dauphin voleur de casquette (une cible à la surface,
     `StepBoatChase` adapté).
  3. « Le trésor » : plonger récupérer trois caisses au fond (`StepCollect` sous l'eau,
     plongée existante).
  Récompense : **fusil-harpon** (tire aussi sous l'eau, épingle la cible).
- **Le Caddie** (club-house du golf) : golf mafieux.
  1. « Le parcours » : faire le tour des six trous en voiturette en moins de X sans toucher
     un golfeur.
  2. « Le recouvrement » : trois débiteurs sur le green, à « convaincre » au club.
  3. « Le 19e trou » : défendre le club-house contre des hommes de Fortuna (prépare l'acte 4).
  Récompenses : **Fer 7 de la Mort** (mêlée, envoie voler), puis les **balles de golf
  explosives** (grenades lancées au club : trajectoire tendue et rebonds).

### Cabines (6/6) : le Notaire, le chef du food truck, version 1.6.0

- **Le Notaire** (centre-ville) : « contrats » parodiques bien payés (2 000 à 5 000 $) :
  le présentateur d'aérobic (cible en survêtement qui court sur la promenade), le promoteur
  immobilier (dans un hélicoptère qui décolle de l'hôpital), le critique gastronomique (à
  empoisonner en livrant un plat : il faut voler la camionnette du traiteur).
- **Le chef du food truck** (plage, si le food truck n'est pas encore à elle) : trois
  livraisons chronométrées en scooter où les plats refroidissent (la jauge baisse vite à
  chaque choc). Récompense : **hachoir de boucher** (mêlée rapide) et le menu à bonus du
  food truck (« Cubano piquant » : énergie de sprint pendant 3 minutes).
- Bornes de l'**Arcade Galaxia** (si elle est à elle) : deux mini-jeux en 2D dans
  l'interface, « Mouettes Invaders » (tir) et « Tío Racer » (course vue de dessus), avec un
  record affiché dans la salle.
- README, tableau des jalons, `SUIVI.md`, version 1.6.0, liste à tester.

---

## 4. Jalon « Acte 4 : Les Hauts »

**Critère de fin** : l'acte se joue d'une traite (environ 1 h 30), a deux moments
inoubliables (le golf, le yacht), et Marisol finit **Marraine**.

Donneurs : **Enzo Fortuna** (décapotable rose, devant le casino), **Don Salvatore Fortuna**
(sur *La Dolce Mafia*, puis absent), **Chucho**, toujours là.

### Acte 4 (1/6) : le casino *Le Flamant Rose* et Enzo

- Nouveau bâtiment en fin de `L.SERVICES` : le casino-hôtel *Le Flamant Rose* (Les Hauts,
  sur l'avenue du même nom), grande façade à néons, avec une salle de jeu au rez-de-chaussée
  (plancher par `floor_rect` comme la banque).
- Mission **« Le rendez-vous »** (Enzo) : un dîner désastreux, puis Enzo la provoque en course
  sur la Corniche dans sa décapotable (`StreetRace` à un rival), il la laisse gagner
  (mal), puis des paparazzi la prennent en photo et il faut récupérer la pellicule (moto,
  `StepSteal`).
- Activité du casino : **roulette** dans l'interface, mises de 10 à 1 000 $, plafonnée par
  jour (pour ne pas casser l'économie).

### Acte 4 (2/6) : vols de contrebande

- Mission **« Livraison par les airs »** (Fortuna, par Enzo) : avionnette chargée à
  l'aérodrome, larguer cinq colis sur des cibles (bateaux, clairière, toit) en vol bas.
  Nouvelle étape `StepDrop` : bouton « Larguer », la caisse tombe avec la physique, le score
  dépend de la distance à la cible.
- Mission **« La vedette des douanes »** : les garde-côtes ont saisi un chargement. Hélicoptère
  et treuil (hélico qui reste en vol stationnaire au-dessus d'une caisse 3 s), sous le feu
  de la vedette (`CoastGuard` existant).

### Acte 4 (3/6) : le golf (twist)

- Mission **« Partie de golf avec le Don »** : en voiturette, suivre le Don de trou en trou,
  des répliques (il parle opéra et flamants). Au 5e trou, Fortuna s'en va et **un hélicoptère
  ouvre le feu** : `HitHeli` (hérite du comportement de `PoliceHeli` : orbite, rafales, mais
  hostile et sans projecteur), plus deux voiturettes d'hommes de main. S'échapper (fuite
  libre, sans chemin imposé : terre, mer ou air) ou l'abattre au lance-roquettes (prime).
  Le Caddie (jalon 3) l'aide s'il est fini : il lui lance le Fer 7.

### Acte 4 (4/6) : préparer la fête, l'équipe de braquage ✅

- **Recrues spéciales** (pour le jalon 2 : `Follower` avec un rôle) : un **chauffeur**
  (conduit sa voiture pendant qu'elle tire par la fenêtre : nouveau mode passager, elle vise
  à 360°), une **pirate** (la Hackeuse, avec un Minitel : coupe les caméras `SecurityCamera`
  à distance) et un **tireur** (fusil à lunette, couvre depuis un point haut). Chacun se
  recrute par une courte mission.
- Mission **« Les invitations »** : voler les invitations au coffre d'une villa (`StepVilla`).
- Mission **« La serveuse »** : déguisement (tenue de serveuse) : les gardes ne la
  reconnaissent pas tant qu'elle ne court pas et ne sort pas d'arme. Nouveau : `Disguise`
  (la reconnaissance des gardes de `SiteGuards` dépend de la tenue).

### Acte 4 (5/6) : la fête sur *La Dolce Mafia* (finale) ✅

- Mission **« Fiesta en el yate »** : de nuit, déguisée en serveuse, approche par la mer.
  Selon l'équipe recrutée : la hackeuse coupe les lumières (tout le yacht passe dans le noir,
  les gardes ont des lampes), le tireur couvre depuis le ponton, le chauffeur attend avec un
  hors-bord. Fusillade sur les ponts (gardes `SiteGuards` en smoking), Don Fortuna fuit en
  hélicoptère depuis la poupe (aire existante) : poursuite au-dessus de la mer, en hélico ou
  au lance-roquettes depuis le pont.
- Plusieurs façons d'en finir : abattre l'hélicoptère, sauter sur ses patins (si elle est
  dans un hélicoptère au contact) ou le laisser filer et le cueillir à l'aérodrome.

### Acte 4 (6/6) : Marraine, la villa sur la falaise, version 1.7.0

- **La villa sur la falaise** devient sa planque (seconde planque : dormir, sauvegarder),
  avec un garage de six places, un ponton (deux bateaux rangés) et une hélistation (un
  aéronef rangé). Le casino lui revient (business, 3 000 $ par jour).
- **Le panneau publicitaire** : « Marisol Vega vous souhaite la bienvenue à Puerto Ghetto »,
  visible de loin (sur `FarDistricts`).
- Rang **Marraine** ; les gangs qui restent paient leur dîme ou deviennent hostiles.
- README, tableau des jalons, `SUIVI.md`, version 1.7.0, liste à tester.

---

## 5. Jalon « Acte 5 : À crédit » → version 2.0

**Critère de fin** : le jeu a une **fin** (trois possibles), et le monde libre continue après.

### Acte 5 (1/6) : la paranoïa

- Missions courtes à l'humour noir : **« Le glacier »** (le camion du glacier la suit
  partout ; elle finit par le faire sauter... il vendait vraiment des glaces), **« Les
  micros »** (fouiller trois de ses business pour trouver des micros, `StepCollect` à
  l'intérieur), **« Le sosie »** (une femme habillée comme elle cause des ennuis en ville :
  la rattraper).
- Effet en jeu : de temps en temps, une voiture noire la suit en ville (fausse alerte ou
  pas).

### Acte 5 (2/6) : l'Agence

- **Agent spécial Dupont-Smith** : une **sixième couche de police**. À 4 et 5 étoiles, des
  berlines noires de l'Agence (plus rapides, plus solides) remplacent une partie des
  patrouilles, et des agents en costume tirent mieux. Un barrage spécial (herses : les pneus
  crèvent, sauf pneus increvables, tuning du jalon 1).
- Mission **« Le fédéral »** : Dupont-Smith la convoque. Il faut le faire tomber dans le
  ridicule (voler sa voiture pendant qu'il fait sa conférence de presse).

### Acte 5 (3/6) : les trahisons

- Lebœuf passe dans le camp de l'Agence : le pot-de-vin aux cabines ne marche plus (la
  cabine sonne occupé) jusqu'à ce qu'elle règle ça (mission **« Le ripou »** : sa villa,
  ses dossiers, poursuite en voiture de police).
- Enzo veut venger son père : il attaque ses business l'un après l'autre (raids du jalon 2
  plus violents), puis duel en voiture (**« La décapotable »**).

### Acte 5 (4/6) : le choix

- Mission **« Chucho »** : des preuves laissent penser que Chucho la vend à l'Agence. Scène
  de dialogue avec **un choix** (nouvelle étape `StepChoice` : deux gros boutons, drapeau
  `flags["confiance_chucho"]`). Lui faire confiance ou non change la finale et ouvre ou non la
  fin secrète.

### Acte 5 (5/6) : l'assaut de la villa

- Mission **« Tout le monde contre elle »** : Agence, hommes d'Enzo et anciens Barracudas
  donnent l'assaut à la villa sur la falaise. Défense en vagues (voitures, bateaux à la
  plage, hélicoptères), avec son équipe et le minigun sur la terrasse. À mi-chemin, la
  villa prend feu (`Incident.flames`) et il faut choisir la sortie :
  - **La légende** : rester et tomber les armes à la main. Le générique défile sur le panneau
    publicitaire qui explose.
  - **La fuite** : rejoindre l'**hydravion** au ponton, décoller sous le feu, cap sur
    l'îlot avec le magot.
  - **Fin secrète** (si elle a fait confiance à Chucho et a fini la collection de
    cassettes) : Chucho a préparé une fausse mort. Un an plus tard, un food truck de
    sandwichs cubains sur l'îlot.

### Acte 5 (6/6) : hydravion, générique, version 2.0.0

- **Hydravion** : un `Airplane` avec flotteurs. Le train à trois rayons lit
  `Sea.height_at` comme un sol, avec un « freinage » par traînée d'eau (même principe que
  `Boat._linear_drag`). Il décolle et se pose sur l'eau (et sur la piste). Modèle dans
  Blender (`aircraft.py`). Utilisable ensuite en monde libre (ponton de l'îlot).
- **Générique** parodique (texte qui défile sur une vue de l'île au coucher de soleil, avec
  la musique « Puerto Ghetto Nights »), puis retour en **monde libre** (sauf la fin « La
  légende » : on reprend juste avant l'assaut, comme dans les jeux de l'époque).
- README, tableau des jalons, `SUIVI.md`, version 2.0.0, liste à tester.

---

## 6. Économie : ce que ça rapporte, ce que ça coûte

À vérifier sur le téléphone à chaque fin de jalon : **l'argent doit manquer un peu**, tout le
temps.

| Source | Ordre de grandeur |
|---|---|
| Missions de l'histoire | 150 à 10 000 $ (existant) ; acte 4 : 5 000 à 15 000 $ ; acte 5 : 10 000 à 25 000 $ |
| Cascades | 20 à 400 $ un combo ordinaire, 1 500 $ au plus |
| Courses de rue | mise ×3 (100 à 2 000 $ misés) |
| Défis des cabines | 200 à 1 500 $ |
| Business | 200 à 1 200 $ par jour (casino 3 000 $), dans une caisse à vider (plafond : trois jours) |
| Territoires | 100 $ par jour et par secteur (12 secteurs) |
| Contrats du Notaire | 2 000 à 5 000 $ |

| Dépense | Ordre de grandeur |
|---|---|
| Tuning complet d'une voiture | environ 15 000 $ (moteur 3, nitro, blindage 2...) |
| Garage (deux places de plus) | 5 000 $ |
| Business | 4 000 à 25 000 $ (environ 54 000 $ pour tout) |
| Armes inédites | gratuites (récompenses), munitions payantes |
| Casino | ce qu'elle veut perdre (gain plafonné par jour) |
| Amendes, hôpital | existant, la moitié après l'élection |

---

## 7. Règles communes à toutes les étapes

Reprises de `CLAUDE.md`, à respecter dans chaque étape de ce plan :

- **Générateur** : toute nouvelle passe (cassettes, flamants...) a son propre sel (163, puis
  167, 173...) et des **tirages locaux** ; tout nouveau bâtiment va **à la fin** de
  `L.SERVICES`. Rien ne doit bouger ailleurs sur l'île (vérifier avec les tests du
  générateur, qui comparent les places).
- **Aucun matériau ni shader créé en cours de partie** : flammes du nitro, cassettes,
  fumée des business en feu, tout passe par `ShaderWarmup` ou réutilise un matériau existant.
- **Sons** : boucles par `SoundKit.loop`, jamais de `loop_end` à la main, jamais
  d'`AudioStreamGenerator`. Préparés au chargement ou dans un fil.
- **Sauvegarde** : chaque nouveau format (garage, tuning, territoires, collection, stats)
  passe par `SaveGame.VERSION` et `migrate()`, avec un test de migration.
- **Performances** : à chaque étape qui ajoute des personnages ou des objets, `--bench=10`
  à la planque, au centre-ville et à la plage (comparer aux repères de `CLAUDE.md`), et
  `--endurance=30` en fin de jalon (fuites). Équipiers, rivaux de course et bandes de
  territoire comptent dans les tireurs de `MAX_SHOOTERS` et dans les plafonds de passants.
- **Héroïne** : `Player.place()`, jamais `global_transform` avec une rotation.
- **Tests** : chaque étape a son fichier de tests (placement, comportement, cas limites) ;
  `tools/test.sh` doit finir par « 0 échec(s) ». Une capture de chaque nouveauté
  (`tools/shot.sh`, regardée avant de livrer), avec un argument de capture nouveau quand il
  le faut (`--combo`, `--atelier=preparer`, `--turf=N`, `--equipe=N`, `--cabine=<type>`,
  `--near=cassette`...).
- **Textes** en français, parodiques, années 80 ; noms parodiques inventés (aucune marque ni
  aucun personnage d'un autre jeu).

---

## 8. Questions au joueur avant de commencer

**Réponses du joueur (20 décembre)** : « Commence le jalon Bitume avec les choix par
défaut », sauf : business en **récupération** (une caisse à aller vider sur place ; le
joueur avait d'abord choisi le versement automatique, puis a changé d'avis au lancement des
Affaires), cascades **payées en argent**, ralenti **oui, sans réglage**. Le reste suit les
choix par défaut ci-dessous (ordre Bitume → Affaires → Cabines → Acte 4 → Acte 5,
contre-attaques seulement quand elle est proche, deux équipiers, « La légende » reprend juste
avant l'assaut, modèles en boîtes d'abord).

Questions posées :

Les réponses changent le plan ; les choix par défaut sont en gras.

1. **Ordre des jalons** : **Bitume → Affaires → Cabines → Acte 4 → Acte 5**, ou les deux actes
   d'abord (l'histoire), ou Cabines avant Affaires (plus court) ?
2. **Business** : coffre à aller vider (raison de se déplacer, risque de raid), ou
   **versement automatique** comme le port ? → récupération (caisse à vider).
3. **Cascades** : payées **en argent**, ou seulement un score et des records ? → en argent.
4. **Ralenti** : oui, réglable, ou jamais ? → **oui, sans réglage**.
5. **Territoires** : contre-attaques **seulement quand elle est proche**, ou n'importe quand
   (plus dur, on peut perdre un secteur en son absence) ?
6. **Équipe** : **deux équipiers** au plus, ou trois (plus spectaculaire, plus lourd pour le
   téléphone) ?
7. **Fin « La légende »** : on reprend **juste avant l'assaut**, ou le jeu continue avec un
   « héritier » ?
8. **Modèles** : business, casino, hydravion et bétonnière en **boîtes d'abord** (Blender plus
   tard sur le PC), ou on attend une séance Blender ?
