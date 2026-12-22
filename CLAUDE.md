# Ghetto Braqueur : notes pour Claude

GTA-like parodique pour Android (téléphone de référence **Poco F5**, 60 FPS), île de
**Puerto Ghetto**, années 80, héroïne Marisol « La Chispa » Vega. Jeu solo, tactile, en
français, humour noir avec du sang. Le joueur teste sur son téléphone, quelques heures par
semaine, et répond à une liste numérotée de points à vérifier.

- **Où on en est, prochaine étape, bugs connus** : [`docs/SUIVI.md`](docs/SUIVI.md). Le lire
  en premier.
- Plan complet et feuille de route : [`docs/PLAN.md`](docs/PLAN.md) (section 10 : jalons).
- Plan des prochains jalons (cascades, tuning, business, territoires, défis, actes 4 et 5) :
  [`docs/PLAN_FUN.md`](docs/PLAN_FUN.md).
- Histoire, personnages, missions : [`docs/HISTOIRE.md`](docs/HISTOIRE.md).
- Ce que contient la version actuelle (vu par le joueur) : [`README.md`](README.md).

## Outils

Godot **4.7.2** (rendu Mobile, physique Jolt), GDScript typé. Aucun asset externe : maillages
procéduraux (`MeshKit`), sons synthétisés, textures dans les shaders. Exceptions : quelques
textures CC0 de Poly Haven réduites en cartes de détail rétro (`textures/`, sources dans
`textures/LICENSES.md` : 128 px, gris, 0,5 = couleur inchangée, mipmaps à l'import ; les
charger par `load()` à la construction, jamais par `preload`, qui casse l'import à froid
de la CI) ; `textures/wall_grime.png` = crépi taché des murs de `building.gdshader`, dosé
par `ZoneData.grime` (alpha de la couleur d'instance). Et des
modèles faits dans Blender (MCP Blender sur le PC du joueur), de plus en plus nombreux depuis
la refonte « Modèles » (style low-poly détaillé) : mairie, église (`models/buildings/`),
cargo et *La Dolce Mafia* (`models/ships/`), voitures (`models/vehicles/<nom du .tres>.glb`,
générées par `models/sources/cars.py` et `bikes.py` depuis les cotes des `.tres`, bateaux
`models/boats/` par `boats.py`, aéronefs `models/aircraft/` par `aircraft.py`), chargées par
`VehicleModel.model_path` ; matériau `peinture*` = couleur de la voiture ; sans Blender sous
la main, `pip install bpy` dans un venv Python 3.13 fait tourner `cars.py` en ligne de
commande : exécuter `lowpoly.py` puis `cars.py` avec `PROJECT` = le dépôt, `build_car(nom)`,
`export_glb(chemin, objets)`). Chaque modèle est un script Python de
`models/sources/` (outils communs `lowpoly.py` : `Builder`, `mat()`, `export_glb()` ; repère
Blender +Y = avant = −Z dans Godot ; `.gdignore` : Godot ne les importe pas), lancé dans
Blender : `exec(open(".../lowpoly.py").read())` puis le script, puis `export_glb(...)`.
`BlenderModel.add(chemin, xform, kits)` recopie les triangles dans des `MeshKit` (cache par
fichier) : couleur = couleur de base du matériau (passée en linéaire avec `srgb_to_linear`),
matériaux `lumiere*` → partie allumée la nuit, `vitre*` → verre. Les collisions, les noms et
ce qui bouge restent dans le code.

```bash
tools/godot.sh --version                       # télécharge Godot la première fois si besoin
tools/test.sh                                  # tous les tests (doit finir par « 0 échec(s) »)
tools/test.sh --only=test_shops                # un seul fichier de tests (--only=a,b : plusieurs)
tools/godot.sh --headless --path . --import    # après l'ajout d'un class_name
tools/shot.sh /tmp/shots/x.png res://scenes/world/island.tscn --at=Centre-ville --hour=21.5
```

- `--check-only` sur un script échoue (autoloads absents) : passer par `tools/test.sh`.
- Captures : Xvfb + lavapipe, **les FPS affichés ne veulent rien dire**. Plusieurs captures
  peuvent tourner en parallèle (`( ... &)`). Regarder l'image avec l'outil Read.
- Arguments de l'île (après `--`) : `--at=<lieu>` (lieux de `LANDMARKS` dans
  `island_layout.gd` : « Planque (Ghetto) », « Centre-ville », « Port », « Grande Plage »,
  « Pontons », « Les Hauts », « Îlot des Contrebandiers »...), `--hour=21.5`, `--yaw=90`, `--gps=<lieu>`,
  `--map` (`--map=legende` : avec la légende), `--overview=x,z,hauteur,cap,inclinaison[,délai]` (caméra fixe, tout affiché à toute
  distance : ses appels de dessin ne veulent rien dire ; avec un délai, elle ne prend la main
  qu'après), `--etoiles=N` (recherchée, N étoiles, 2 s après le chargement), `--near=<type>[,distance]` (type de mobilier comme
  `feu` ou `cabine`, ou `vitrine`, `parking`, `pub`, `muret`, `grillage`, `barbele`, `saut`
  (un tremplin), `cone`, `barriere`, `panneau_travaux` (un chantier), `cabane`, `export` (panneau de Don Chatarra), `conteneurs` (caisses pour y grimper),
  `villa` (portail d'une villa à piscine), `pavillon` (flamants sur la pelouse), `echelle`
  (dans l'eau, au pied d'une échelle de quai), `location` (stand des jet-skis), `bateau`
  (à côté d'un bateau amarré), `helistation` (à côté de l'hélicoptère d'une aire), `avion`
  (à côté d'une avionnette de l'aérodrome), le nom d'un appareil de `map.aircraft_spots`
  (`abeja`, `camello`, `flecha_dorada`, `mastin_loco`, `murcielago`, `pato_borracho`), `echelle_toit` (au pied de l'échelle du toit de l'hôpital), le décor des rues (`etal`,
  `terrasse`, `kiosque`, `linge`, `cales`, `caisses_poisson`...), `service` (dans la rue devant un
  bâtiment public, `--near=service,24`)), `--boat=<fichier>` (à bord d'un
  bateau de `data/boats`, dans l'eau la plus proche), `--large` (en jet-ski à côté du bateau au
  large le plus proche), `--heli=<fichier>[,altitude]` (aux commandes d'un hélicoptère de
  `data/aircraft`, rotor lancé, 12 m devant elle à cette altitude), `--avion=<fichier>[,altitude]`
  (aux commandes d'un avion de `data/aircraft` : au bout de la piste, dans l'axe, ou en vol
  devant elle à cette altitude, à sa vitesse de croisière),
  `--shop=N[,back[,menu]]`, `--eboueurs` (un camion poubelle part devant elle), `--urgence=feu|malaise|bagarre` (une urgence devant elle, secours lancés ; ou une histoire : `voleur`, `montres`, `mariage`, `predicateur`, `tournage`), `--watch-traffic[=style]` (circulation figée, à côté de la voiture la plus
  proche, d'un style donné : `tow`, `moto`...),
  `--casino[=salle|table|roulette]` (devant le casino, dedans, à la table d'Enzo, une partie de roulette), `--casse[=rayon]` (tout casser autour d'elle), `--new-game` (ignore la sauvegarde du PC),
  `--combo[=nitro]` (en berline lancée sur sa voie, combo de cascades en cours ; `nitro` : nitro lancé), `--mission=<id>` (lance une mission) ou `--mission=offre:<donneur>[,vue]` (panneau de proposition, les missions requises comptées faites ; `vue` : devant le donneur, sans le panneau), `--rue=N[,depart]` (de nuit, sur la ligne de la course de rue N, rivaux sur la grille ; `depart` : course lancée), `--garage` (deux voitures rangées au garage de la planque, elle sur l'anneau), `--affaire=<id>[,achete]` (devant le comptoir d'un business : `fredo`, `arcade`, `videoclub`, `foodtruck`, `saturno` ; `achete` : à elle, caisse pleine), `--raid=<id>` (raid lancé sur ce business, elle à 30 m), `--turf=N[,guerre|,carte]` (à 10 m des guetteurs du secteur N ; `guerre` : la guerre lancée ; `carte` : la carte des territoires), `--arcade[=mouettes|racer]` (les bornes de l'Arcade Galaxia, une partie entamée), `--cabine[=<défi>]` (devant une cabine qui sonne ; avec un défi de `data/challenges` : lancé), `--near=cassette`, `--near=flamant`, `--cassettes=N` (les N premières cassettes trouvées), `--recrues[=tir]` (l'équipe de braquage devant la planque ; `tir` : Concha au volant, elle tire par la fenêtre), `--equipe=N[,voiture]` (N équipiers devant elle, caméra face à elle ; `voiture` : elle monte dans une berline, ils la rejoignent), `--atelier[=preparer]` (menu du garage ; `preparer` : page des pièces, de l'argent), `--job=taxi|livraison|ambulance|pompier` (service lancé), `--rallye[=véhicule]` (au départ du rallye, course lancée), `--course=tour[,bateau]|anneaux[,aéronef]` (au départ du tour de l'île ou du circuit des anneaux, dans l'axe, course lancée), `--tremplin=N[,vitesse]` (en jet-ski à 45 m du tremplin flottant N, lancé vers lui, gaz à fond 5 s), `--bench=<secondes>` (mesure jeu, physique,
  appels de dessin, puis quitte), `--quit-after-ready=N` (test de fumée),
  `--screenshot=chemin.png`, `--screenshot-delay=3` (compté après le chargement de l'île),
  `--touch` (commandes tactiles sur PC), `--retro=0|1|2` (rendu rétro Non, Hybride, PS1), `--titre` (écran titre), `--pause` (menu pause), `--carnet` (son carnet), `--cadran` (cadran d'une cabine),
  `--reglages` (ses réglages), `--arme=<id>[,tir[=secondes]]` (une arme en main avec
  des munitions ; elle tire droit devant 2 s après le chargement), `--degats[=boum]` (une berline cabossée et une en feu devant
  elle ; `boum` : elle saute tout de suite), `--no-shadows`, `--weather=pluie|brouillard|beau`
  (météo forcée dès le chargement), `--endurance=<minutes>` (sans rendu de préférence : temps
  ×10, tour de l'île toutes les 40 s, météo et véhicules qui changent, courses en mer et dans les airs, vols à quatre étoiles, une ligne par minute :
  temps de jeu, objets, nœuds, orphelins, ressources, mémoire ; bilan à la fin), `--walk=x,y`
  (elle marche toute seule, joystick tenu : `0,-1` = tout droit), `--interieur=<type>[,endroit]`
  (dans l'intérieur `mairie`, `musee`, `ecole`, `base_militaire`, `commissariat`, `hopital`,
  `eglise`, `planque`, `disco`, à la porte ou à un endroit
  de son plan : `--interieur=musee,socle`).
- Circuit d'essai du J1 : `res://scenes/test/test_level.tscn` (`--demo-drive`, `--demo-sand`,
  `--demo-moto` (virage penché), `--demo-profiles[=N]` : tous les véhicules alignés, ou le n° N
  vu de près).
  Galerie de personnages : `scripts/test/character_gallery.gd` (`--pose=`, `--style=`, `--walk`).

## CI et livraison

- Chaque push lance `.github/workflows/` (import, tests, export) et met à jour l'APK de la
  pré-version « dev » (lien dans le README). Les pushs qui ne touchent que `docs/` ou du `.md`
  ne lancent pas la CI.
- Vérifier la CI avec `gh api` (REST seulement) :
  `gh api "repos/Malinouxi/Ghetto_braqueur/actions/runs?head_sha=$(git rev-parse HEAD)"`.
- `ci/debug.keystore` est une clé de debug **volontairement publique** (mot de passe « android »).
- `tools/test.sh` a un chien de garde : bloqués plus de `TEST_TIMEOUT` s (300), les tests sont
  arrêtés par SIGSEGV et le journal donne la pile GDScript (code de sortie 124).
- Commits en français, par étapes d'un jalon : « J4 (1/3) : ... », avec une liste à puces de ce
  qui change pour le joueur. En fin de jalon : README (« Ce qu'il y a dans la version
  actuelle »), tableau des jalons du PLAN, `docs/SUIVI.md`, puis une liste numérotée de points à
  tester sur le téléphone.

## Architecture

- Autoloads : `EventBus` (signaux globaux), `GameState` (argent, vie, énergie, `arsenal`,
  `wanted`, `day`, `flags` = progression sauvegardée), `InputRouter`, `Settings`, `DebugOverlay` (menu Debug, F1).
- Scène principale `scenes/world/island.tscn` → `scripts/world/island_world.gd` : génère l'île
  (`island/island_generator.gd` → `IslandMap`, plan fixe dans `island_layout.gd`), la construit
  (`island/island_builder.gd`), puis crée la vie : `life/pedestrians.gd`, `life/traffic.gd`,
  `parked_cars.gd`, `shops/shops.gd`, `pickups.gd`, la police (`scripts/police/police.gd`) et
  la casse (`breakables.gd`).
- Construction : `BuildingDetails` (toits, balcons, escaliers de secours... en MultiMesh d'un
  cube et d'un cylindre unitaires), `LandmarkModel` et `ServiceModel` (`world/services/`),
  `StreetInfra` (génération : feux, passages piétons, lignes électriques, pubs, parkings,
  clôtures) et `StreetInfraBuilder` (leur construction). Collisions du décor : un corps
  statique par morceau d'île (`IslandBuilder.chunk_body`), formes ajoutées au serveur
  physique. Feux tricolores : `life/traffic_signals.gd` (cycle commun, lampes animées par
  `traffic_light.gdshader`), respectés par `Traffic.red_light`.
- Tout-terrain (J6) : `Wilds` (génération, dernière passe, `L.SEED + 83`) remplit
  `IslandMap.wild_spots` (cratère, carrière, cascade, cabane, départ du rallye), `plants`,
  `rocks`, `jumps` (tremplins) et `rally_gates` ; `WildsBuilder` les construit (MultiMesh par
  type et par morceau, troncs et rochers solides, fumée en `GPUParticles3D` préparées au
  chargement avec `shaders/smoke.gdshader`). Relief : `volcano_height` (cuvette du cratère),
  `quarry_height`. Sols du volcan par altitude (`JUNGLE_UP_TO`, `VOLCANIC_ROCK_FROM`).
  En jeu : `StuntJumps` (sauts uniques, `flags["saut_<n>"]`), `Rally` (`missions/rally.gd`,
  bouton du HUD au départ, `StepGoTo.shared_clock`, `flags["record_rallye"]`), magot de la
  cabane (`Pickups.place_stash`, `flags["cabane_trouvee"]`).
- Port et aérodrome (J6) : `Docks` (`reserve()` juste après la grille d'occupation : terre-plein
  du quai et aire des avions libres ; `place()` en dernier, `L.SEED + 89`) remplit
  `IslandMap.boxes` (conteneurs, caisses : `Box`), `port` (grues, cargo, passerelle, export,
  postes des vigiles...) et `airfield` (avions, tour, balises) ; points de scénario `docker` et
  `mecano` (tenue `docker`, `Pedestrians.POINT_STYLES`). Relief : `Docks.port_flatten`
  (terre-plein à `PORT_LEVEL`, impasse comprise), `straight_coast` (pas de bruit sur la côte le
  long du quai), `in_port_water` (fond à `QUAY_DEPTH`). `DocksBuilder` construit (MeshKit par
  morceau et par partie, collisions par pile de conteneurs). En jeu : `SiteGuards` (`GangCrew`
  postée : arme à la main près d'eux, délit ou coup de feu à côté → ils tirent ; calmes quand
  elle est loin, morts remplacés), `ExportList` (`missions/export_list.gd` : trois modèles par
  jour tirés de `GameState.day`, livrés arrêtés sur l'emplacement « EXPORT » ;
  `flags["export_jour"|"export_faits"|"export_total"]`).
- Plage et marina (J6) : `Seaside` (`reserve()` après celle des `Docks` : promenade = axe du
  boulevard du front de mer décalé de `PROMENADE_OFFSET` côté mer, postes de maîtres-nageurs,
  paillotes, boucle du quad et son couloir sans serviettes, esplanade de la marina ; `place()`
  après le port : mobilier de la promenade, points `sauveteur`/`barman`/`paillote`/`marin`/
  `plaisancier`, quai, pontons, bateaux, capitainerie, places, *La Dolce Mafia*) remplit
  `IslandMap.beach` et `marina`. Tirages locaux au sel `Seaside.SALT` (103). Relief :
  `marina_flatten` (esplanade à `MARINA_LEVEL`), `marina_road_flatten` (rampe du « Quai des
  Yachts », rue nue), `straight_coast`, `in_marina_water`. `SeasideBuilder` construit (mêmes
  parties que `DocksBuilder`, collisions `Mer_collisions_*`). Policier à quad : `BeachPatrol`
  (`PoliceCar` en physique sans route, `road` = −1, seul sur sa selle) créé par
  `PoliceUnits._maintain_beach_patrol` (le jour, elle à moins de `BEACH_RANGE` de la boucle)
  via `Traffic.add_free_car` ; il parcourt `beach["patrol"]`, poursuit comme une voiture et y
  revient (`end_pursuit`). Véhicules de police : `VehicleData.is_police()` (`police` ou style
  `police`) : gyrophare, jamais à l'export ni au garage. Lieux « Grande Plage », « Pontons ».
- Golf, Les Hauts, Palmiers (J6) : `GolfCourse` (`reserve()` après celle de `Seaside` : départs,
  greens et club-house aplanis (`_flatten`), fairways et bunkers réservés ; `place()` après la
  plage : points `golfeur`, palmiers le long des fairways, voiturettes du club
  (`ParkingSpot.model`)) remplit `IslandMap.golf` (trous `L.GOLF_HOLES`, club-house
  `L.GOLF_CLUBHOUSE`), sel 109 ; fairway clair dans `IslandBuilder._ground_color`
  (`GolfCourse.fairway_weight`) ; `GolfBuilder` construit. Jardins clos : notés par
  `StreetInfra._place_garden_walls` dans `IslandMap.gardens` (`Garden.frame()` : +Z vers la
  rue). `Villas` (après le golf, sel 113) : villas des Hauts (`map.villas` : portail à
  lanternes, piscine, transats, points `transat`/`piscine` en `indoor` qui ressortent par le
  portail, poste du vigile) et pavillons des Palmiers (`map.pavilions` : boîte aux lettres,
  flamants en plastique) ; `VillasBuilder` construit. `PartsBuilder` : base commune de
  `GolfBuilder` et `VillasBuilder` (kits par morceau et partie, collisions, étiquettes).
  Sécurité privée : `SiteGuards.create_site(monde, nom, postes, caps, &"securite")` (tenue
  sable, lunettes, cent pas de 0,4 m). Alarmes : `VehicleData.alarm` (Vendetta Turbo) ; monter
  dans une sportive garée déclenche `CarAlarm` (sirène `alarme_auto`, feux qui clignotent via
  `Vehicle.flashing`, délit `vol_voiture` entendu sans être vu : `Police.HEARD`). Centre
  commercial : `LandmarkModel.CENTRE` (« Plaza Las Palmeras », dernier de `L.SERVICES`) ; son
  parking (`map.lots`), ses places et ses clients (points `galerie`) viennent en dernier
  (`IslandGenerator._place_mall`, sel 127) pour ne pas renuméroter les places de l'île (chaque
  place garde sa voiture : graine = numéro de place).
- Météo (J6) : `Weather` (nœud « Meteo » de l'île, créé après la sauvegarde ; état en statiques
  lues comme `DayNight.night` : `Weather.rain`, `wet`, `fog`, `mode`, remis à zéro par
  `reset()` à la sortie et dans `cleanup()` des tests). Prévision par jour `forecast(day)`
  (sel 131, jour 1 toujours beau) : averse de 3 à 5 h de jeu un jour sur trois, brouillard du
  matin trois fois sur dix ; menu Debug : auto, pluie, brouillard, beau temps forcés. Gouttes
  = `GPUParticles3D` qui suivent la caméra (`shaders/rain.gdshader`, préparées sous l'écran
  de chargement par `warm_up()`), bruit de pluie synthétisé. Globale de shader `wetness`
  (`project.godot`) : routes sombres et luisantes avec flaques (`road.gdshader`), dessus
  des surfaces plus sombres (`vertex_color*.gdshader`), reflets des lampadaires
  (`light_pool.gdshader`). `DayNight._apply` : ciel couvert, brouillard (`fog_distances`),
  soleil voilé. En jeu : adhérence (`Vehicle`, `Weather.wet`), phares (`gloomy()`),
  circulation plus lente et moins dense (`caution()`), passants plus rares et pressés
  (`hurry()`, `Pedestrians.RAIN_SHY_POINTS`, `_shelter`), vue des témoins et de la police
  × `sight()`.
- Mer (J7) : `Sea` (nœud « Mer », `Sea.create(map, heights)` dans `IslandBuilder._build_water`) :
  houle = somme de sinusoïdes verticales (`Sea.WAVES` : trois houles, un clapot), calculée
  pareil par `height_at(x, z)` (physique) et par `water.gdshader` (paramètres de
  `shader_waves()`, phases `shader_phases(Sea.time)`, horloge qui avance avec la physique).
  Calme au bord, houle au large : `swell_at` (texture R8, un octet par sommet de la grille,
  tirée de `map.coast`). Maillage qui suit la caméra (`build_grid_mesh` : mailles de 1,6 m qui
  grossissent, chaque vague effacée avant que les mailles soient trop grandes pour elle,
  anneau plat jusqu'à `FAR`). `floor_at` (terrain, plus profond dans les bassins au pied des
  quais : `map.basins`, la grille de 8 m y fait une pente), `depth_at`, `current_at` (courant
  au-delà de la grille + `CURRENT_MARGIN`), `splash()` (gerbe : matériau des fumées de roues,
  « plouf » synthétisé). Statiques remises à zéro par `reset()` (sortie, `cleanup()` des
  tests). Nage : `Player` (`is_swimming`, `is_diving`, `is_climbing` ; `SWIM_DEPTH`,
  `STAND_DEPTH` ; plongée au bouton Saut ; `find_ledge`/`hoist` sur un bord bas ; échelles
  `map.ladders` (port, marina, poupe de *La Dolce Mafia*) : `Sea.ladder_near`,
  `climb_ladder`, dessinées par `DocksBuilder.ladder_mesh`). Ni arrestation à la nage ni sur
  l'échelle ; policiers et gangsters attendent au bord (`Cop.WADE_DEPTH`). Caméra jamais
  sous l'eau (`CameraRig._pitch_above_water`). Voitures : `Vehicle._update_water` (poussée et
  traînée aux coins du bas de caisse, de `FLOAT_START` à `FLOAT_END` en `SINK_TIME`, moteur
  noyé = épave, le conducteur sort par `bail_out`), `Vehicle.submerged`.
- Bateaux (J7) : `Boat` (`vehicles/boat.gd`, hérite de `Vehicle`, sans roues ; origine à la
  flottaison, proue −Z) : six points de coque en ressorts amortis sur `Sea.height_at`,
  traînée réglée pour la vitesse de pointe (`_thrust_drag`, `_linear_drag`, plus forte gaz
  coupés), quille (`side_grip`, « carve »), hélice seulement si elle trempe, lacet arcade
  (`turn_rate`), gîte (`bank`), déjaugeage (`planing`), sauts sur les crêtes (`_ride_waves`),
  figures en l'air (`tricks` : jet-ski, payées à l'arrivée), chavire → `bail_out`, épave qui
  coule ; sans pilote et arrêté, il « mouille » (`moor()` : figé, posé sur la houle). Données
  `data/boats/*.tres` (`VehicleCatalog.BOAT_PATHS`, `boat(file)`, `instantiate()`), styles
  `VehicleData.BOAT_STYLES`, maillages `BoatModel` (coque à couples). `Moorings` (« Amarres »
  de l'île) : bateaux de la marina (`Seaside.DRIVABLE`), jet-skis de la location
  (`map.beach["rental"]`, meta `rental_price` : payé ou volé, délit `vol_voiture`), hors-bord
  des contrebandiers ; copies en MultiMesh de loin, vrai `Boat` à moins de `ACTIVE_RADIUS`.
  `SeaTraffic` (« BateauxAuLarge ») : flotte `FLEET` sur la boucle `L.SEA_ROUTE` (lissée,
  une voie à droite par sens), sur rails ; `SeaSkipper` (le patron) s'arrête devant elle,
  `can_be_carjacked`/`carjacked` : il saute à l'eau, sa place est reprise loin d'elle.
  `Player` : `boat_near(reach)`, `boat_hint`, `board(other)` (« Aborder », d'un bateau à
  l'autre, sous `BOARD_SPEED`).
- Îlot des Contrebandiers (J7) : `Islet` (dernière passe du générateur, sel 137 ; relief
  `hill_height` ; crique = encoche de `L.COAST[1]`) remplit `IslandMap.islet` (ponton,
  hors-bord, cabane, magot `Islet.STASH_FLAG`, caisses, phare, gardes) ; `IsletBuilder`
  construit (faisceau du phare : `shaders/lighthouse_beam.gdshader`, tourne dans le shader) ;
  gardes `SiteGuards` en tenue `&"contrebandier"`. Lieu « Îlot des Contrebandiers ».
- Ce qui vole (J7) : `Aircraft` (`vehicles/aircraft.gd`, hérite de `Vehicle`) : commandes
  (`input_move` à plat dans le monde, `input_climb`, `input_yaw`, `auto_yaw`), sonde du sol
  (`landed`, `ground_gap` jusqu'à `PROBE_RANGE`, l'eau compte), chocs et crash
  (`_check_air_impact`, `crash` : épave, pilote éjectée), `_torque_for`, turbulences au-delà
  de la grille de l'île (`Sea.beyond_island`, `turbulence`, `home` : secousses ; poussé vers
  l'île, ou l'avion qui y vire). Dans le joueur, `Aircraft` = ce qui vole (caméra lointaine,
  disposition tactile de vol, sortie en vol, messages de crash).
- Hélicoptère (J7) : `Helicopter` (`vehicles/helicopter.gd`, hérite d'`Aircraft`, sans roues ;
  origine sous les patins, nez −Z) : rotor qui se lance (`rotor`, 3 s) et porte au-delà de
  `LIFT_FROM` ; portance qui suit une vitesse verticale visée (`input_climb`, arrondi près du
  sol), force horizontale vers `input_move` (monde, à plat) bornée par `max_accel`, assiette
  ramenée vers « haut penché de l'accélération » (PD), lacet automatique vers où il va
  (`auto_yaw`, un joystick) ou `input_yaw` (deux joysticks : `Settings.fly_scheme`, menu
  Debug) ; posé (`landed`, sonde vers le bas, l'eau compte) : il ne glisse pas. Pales :
  `_check_strikes` (rayons sur le disque : choc, dégâts, rebond) et `_check_blades` (cibles de
  `Combat.TARGET_GROUP` dont la capsule traverse la tranche du disque : `blade_crosses`).
  Épave : chute, la pilote éjectée (`thrown_off`, `CRASH_MESSAGES`). En vol, « Sortir » la
  pose à côté de la porte (elle tombe). Données `data/aircraft/*.tres`
  (`VehicleCatalog.AIR_PATHS`, `aircraft(file)`, `VehicleData.is_aircraft()`/`is_heli()`,
  groupe « Aéronef » : `climb_rate`, `max_tilt`, `max_accel`, `rotor_radius`...), maillage
  `HeliModel` (disque du rotor : matériau du verre, préparé au chargement), son `RotorSynth`.
  Commandes : `InputRouter.get_fly_climb()` (Monter/Descendre), `touch_tilt` (joystick
  droit), dispositions `TouchControls.layout_for(..., is_flying, fly_scheme)` ; caméra
  `CameraRig` en mode hélico (plus loin, plus haut, `HELI_FAR`). Hélistations : `Helipads`
  (dernière passe du générateur, sans tirage : aérodrome, toit de l'hôpital avec son échelle
  de façade `site` = `&"toit"` dans `map.ladders`, poupe de *La Dolce Mafia*) remplit
  `map.helipads` ; `HelipadsBuilder` construit ; `AircraftSpots` (« Aeronefs ») pose un
  hélicoptère sur chaque aire et une avionnette sur chaque place de l'aérodrome qui a un
  fichier (`Docks.PLANES`, clé `plane` de `map.airfield["planes"]`), et remet chacun en
  place quand elle est loin (`spots`, `crafts`).
- Avion léger (J7) : `Airplane` (`vehicles/airplane.gd`, hérite d'`Aircraft` ; origine au
  sol sous les roues, nez −Z) : train à trois rayons (ressorts amortis, adhérence de côté,
  roulement ou freins gaz coupés, roulette avant qui braque moins en vitesse :
  `_nose_wheel_angle`) ; gaz `input_power` (0 = croisière en l'air, freins au sol ;
  `throttle` réel), poussée et traînée en v² (vitesse de pointe à plein gaz) ; portance
  verticale qui suit la montée voulue (trim automatique), plafonnée en (vitesse /
  `stall_speed_kmh`)² (`stalled` : le nez tombe) ; la pente rend ou prend de la vitesse
  (`ENERGY`, seulement ce que l'aile porte) ; virage par force centripète (`turn_error` vers
  `input_move` ou manche `input_roll`), dérive (`KEEL`), assiette PD vers la trajectoire
  (bornée : `MAX_DIVE`, `MAX_CLIMB`) penchée de `turn × max_tilt` ; arrondi près du sol et
  gaz coupés au joystick en descendant (`LANDING_IDLE_BELOW`) ; atterrissage dur
  (`HARD_LANDING`, `hard_landings`) ou crash (`CRASH_LANDING`) ; garé, il s'endort
  (`_settle`). Données `data/aircraft` (style `avion`, `is_plane()`, `stall_speed_kmh`,
  `wingspan`), maillages `PlaneModel` (cabine vitrée, hélice à part et son disque), son
  `EngineSynth`. Joueur : `Player._pilot` (un joystick : direction et gaz = poussée ; deux :
  gauche gaz et palonnier, droit manche) ; caméra `plane_distance`... ; HUD : « DÉCROCHAGE »
  (`Hud.air_speedo_text`).
- Refonte des aéronefs (v1.9) : chaque appareil a sa cellule Blender
  (`models/sources/aircraft.py`, coques découpées `Skin`, une fonction par silhouette) choisie
  par `VehicleData.shape` ; ce dont le jeu a besoin (siège, moyeux, hélices, roues, centre de
  gravité, collisions, phare) est dans `HeliModel.SPECS` et `PlaneModel.SPECS`, **à garder
  d'accord avec le script Blender** (`test_models.gd` compare). Pas de repli procédural.
  Rotors : `HeliModel.hubs` (deux pour le birotor), `has_tail_rotor`. Avions : `wheels`
  (roulette de queue : braque à l'envers, assis sur la queue : `parked_transform`), `props`
  (aucune pour le jet, `JetSynth`). Hydravion : `Seaplane` (hérite d'`Airplane`,
  `_ground_under` sur la houle, `moor()`, `has_floats()` ; `Player.boat_near` le trouve
  aussi). Places en plus : `Helipads._more_spots` → `map.aircraft_spots`, lues par
  `AircraftSpots`. Une coque découpée passe par `AirKit.oriented` (sinon le recalcul des
  normales y fait des trous).
- Appareils de fuite (retours d'après la 1.9) : `Helipads._escape_spots` (toits
  `ROOF_SPOTS` : immeuble `kept_clear`, échelle jaune `escape` ; coins dégagés
  `GROUND_SPOTS` cherchés en spirale ; hydravions `WATER_SPOTS`) ajoutés à
  `map.aircraft_spots` avec `lazy` (créés sous 420 m, `AircraftSpots._refresh_lazy`),
  dessinés sur la carte (`Radar.draw_aircraft_icon`). Passants : `AircraftWatch` (tenu par
  `Pedestrians`) → `Pedestrian.make_room` (états `BACK_OFF`, `WATCH` : le souffle écarte,
  les curieux regardent, un passage rapide au ras des têtes fait fuir) ;
  `Helicopter.downwash()` (poussière).
- Quartiers simplifiés vus de loin (J7) : `FarDistricts` (`IslandBuilder.far`, nœud
  « Lointain ») : par carré de 2 × 2 morceaux, un sol à mailles de 16 m (rubans des routes
  posés dessus, jupes sur les bords) et une copie de ses immeubles (même boîte, même
  matériau, mêmes données) et des bâtiments publics (boîtes) ; dessiné au-delà de
  `FAR_FROM` du centre du carré (`custom_aabb` commune) ; les morceaux détaillés (sol,
  routes, immeubles, `Services`) y sont reliés par `visibility_parent` (`attach`,
  `attach_at`) et ne se dessinent qu'en deçà. Caméra en hélicoptère jusqu'à
  `CameraRig.HELI_FAR` (6 km), mer jusqu'à `Sea.FAR`, ciel sous l'horizon teinté comme la mer
  (`DayNight.SEA_HAZE`).
- Monde (v1.4) : `BuildingMassing` (sel 163) : étages en retrait (`add_tier`, ajoutés en fin
  de `map.buildings`, `Building.base` = socle, `upper`), couronnements `ROOF_PYRAMID`/
  `DOME`/`SPIRE`, sheds `ROOF_SAWTOOTH`, kit `DETAIL_MARQUEE`... `SILOS` (`ZoneData`,
  « Architecture ») dessiné par `BuildingDetails`. `AlleyClutter` (sel 167) : bennes,
  palettes, rampes dans les ruelles. `Breakables.FURNITURE` : ce qui se renverse.
  Ronds-points : `L.ROUNDABOUTS`, `Junction.island`/`ring_lane()`, `Traffic.ring_curve`,
  `RoadGraph.rings` ; boutiques et services placés sur le réseau d'avant (voir « Rues »
  plus bas) : **tout changement de carrefour qui touche leurs places candidates les
  déplace sinon**. Voie rapide : type `voie_rapide`,
  route `elevated` (`Road.lift`, `raised(i)`, `_raise_viaduct`), tablier hors de
  `road_clearance_at` (on marche dessous), `IslandMap.deck_above`, `ViaductBuilder`
  (tablier, parapets, piles `pillars()`). Chantiers : `Roadworks` (sel 173, dernière passe,
  `map.roadworks` de `Roadworks.Site`, objets `cone`, `barriere`, `panneau_travaux`).
  Circulation : `TrafficCar.change_lane`, `Traffic.works_ahead`/`try_change_lane`
  (chantier, dépassement), `yield_time` (sirène derrière : `_check_sirens`).
- Rues (v1.7) : rues qui coupent les grands pâtés du ghetto et des Palmiers, en fin de
  `L.ROADS` avec `"added": true` (`Road.added`) ; leurs croisements sont des nœuds insérés
  dans les rues d'avant (sur un tronçon droit). Boutiques et services se placent pendant
  `_before_rings` sur `_legacy_roads` (`IslandGenerator._build_legacy` : le réseau sans
  les routes `added`, coupé à ses seuls carrefours d'avant, rognures et rayons d'avant les
  ronds-points ; `_placement_roads()`, `_legacy_junctions` dans `_near_junction`) : mêmes
  places candidates, même tirage, ils ne bougent pas ; seul ce qui tomberait sur une rue
  nouvelle cherche plus loin (`test_added_streets_move_nothing`). Pour ajouter une rue :
  `added`, nœuds insérés, et vérifier ce test. On se gare deux fois moins sur une rue
  ajoutée (`ADDED_PARKING`). Les places de stationnement, immeubles, cassettes et flamants
  le long des rues, eux, changent.
- Intérieurs (v1.5, `scripts/world/interiors/`) : construits au lancement sous leur
  bâtiment, à `Interiors.DEPTH` (Y = −500), mêmes x, z. `Interiors` (nœud de l'île) : portes
  (`portal_near`, « Entrer : ... »/« Sortir », fondu, `enter`/`leave`/`jump`), statiques
  `inside`, `here`, `door_index`, remises à zéro par `reset()` ; `Interiors.surface(p)` = la
  porte par laquelle elle est entrée tant qu'elle est sous `SURFACE_FROM` (la ville, la
  circulation, les passants et `IslandWorld.actor_position` la suivent). `Interior` : corps
  statique, lumières, gens (`folk`), gardes, portes `doors` [{name, outside, out_xf,
  inside, in_xf}]. `InteriorPlan` (`MairiePlan`, `MuseePlan`, `EcolePlan`, `BasePlan` :
  `Interiors.plan_for(kind)`) : `rooms` (radar, carte, `room_at`), `spots` (endroits des
  missions et de `--interieur`), `people`, `portals` (portes de sortie en plus),
  `guards` [position, cap] et `guard_kind`, `floor_name()` ; dessin par `InteriorKit`
  (dalles, murs à ouvertures, escaliers, plafonniers, panneaux, tableaux). Ajouter un
  intérieur : un plan, `plan_for`, et un bâtiment de `L.SERVICES` **en fin de liste** (les
  autres ne bougent pas). Base militaire : `LandmarkModel.BASE` (cour à ciel ouvert,
  `base_guard_posts()`, `base_hangar_door()`), soldats `SiteGuards` `&"soldat"`
  (`strict` : dans `zone`, ils tirent dès qu'ils la voient). Gardes dedans :
  `GangCrew.solid_floors` (`floor_below`, rayon vers le plancher). Police :
  `PoliceUnits._maintain_raid` (agents à pied entrés par une porte après `RAID_DELAY`),
  `is_indoors`, arrestation et tirs seulement du même côté. Missions : `StepInterior`
  (porte → `spot` et pourcentage → sortie ; à la prise, `alarm_stars` et gardes
  provoqués). Menu Debug : ligne « Intérieur » (`DebugOverlay.interior_text`), entrée
  « Intérieur : ... ».
  Refaits (retours d'après la 1.9) : neuf plans (en plus : `CommissariatPlan`, `HopitalPlan`,
  `EglisePlan`, `PlanquePlan`, `DiscoPlan`). Un seul maillage par intérieur,
  `shaders/interior.gdshader` (sans éclairage) : carte de lumière vue de dessus
  (`InteriorLight.bake` : lampes `kit.lamps`, ombre au pied des formes solides, hauteur sous
  plafond) et matière par l'alpha du sommet (`InteriorKit.TAG_*` : mur, sol, plafond, allumé).
  Une boîte plate et large devient un sol. `InteriorPlan.wainscot` (soubassement), `lamp_tint`,
  `music`, `actions` ([id, bouton, position] → `InteriorActions.near`/`act`). Meubles de
  `InteriorKit` (`desk`, `chair`, `shelves`, `bed`, `sofa`, `counter`, `lockers`, `bars`...) :
  `at` au sol, `yaw` 0 = face vers −Z. Armes confisquées : `flags["scelles"]`. Porte du plan :
  `outside_door()` (décalée pour la planque et la discothèque, dont l'action de la porte
  principale est prise). `test_interiors.gd` marche jusqu'à chaque `spots`, action et garde.
- Cohérence (J6) : une boutique par quartier (clé `zone` d'une boutique de `L.SHOPS` : le
  quartier exigé, ajoutées en fin de liste car les boutiques se placent à la suite) ;
  `IslandMap.mixed_zone_at(x, z, rng)` (tirage dans un disque de `MIX_RADIUS`) donne le
  quartier d'un passant ou d'une voiture de la circulation : mélange aux frontières.
- Casse (`Breakables`) : lampadaires, feux, cabines et bouches d'incendie sont des instances
  des MultiMesh du mobilier (`IslandBuilder.prop_slots`) ; casser = instance à l'échelle
  zéro + forme coupée + épave, réparé loin de l'héroïne. Vitres : `EventBus.bullet_hit`,
  `Vehicle.shatter_glass`, `ShopSite.shatter`, uniform d'instance `shatter` de
  `glass.gdshader`. Cabine démolie (ou banc, table) : `Breakables.point_broken(idx)`.
- Sauvegarde (`core/save_game.gd`) : un emplacement JSON `user://partie.json`, versionné
  (`SaveGame.VERSION`, `migrate()` à compléter à chaque changement de format), écrit via un
  fichier temporaire. Relue une fois au lancement (`IslandWorld._load_save`), on réapparaît
  devant la planque. Planque = `Hideout` devant la porte du bâtiment `LandmarkModel.PLANQUE`
  (laverie de Chucho, le lieu « Planque (Ghetto) » est déplacé devant sa porte) : dormir fait
  passer le temps, soigne et sauvegarde. Les tests écrivent dans `user://test_partie.json`.
- Missions (`scripts/missions/`) : `MissionData` (`data/missions/*.tres`, listées dans
  `MissionCatalog.PATHS`, étapes en sous-ressources `MissionStep` : `StepGoTo`, `StepSteal`,
  `StepLoseWanted`, `StepTalk`, `StepGive` (arme, argent), `StepRob` (braquer une boutique,
  `ShopSite.times_robbed`), `StepRepaint` (atelier)...), répliques « qui|texte ». Chrono :
  `StepGoTo.time_limit`. Un donneur apparaît sur la carte dès qu'il a une mission pour elle. `Missions` (enfant de l'île) place
  les donneurs (`MissionCatalog.GIVERS`, `MissionGiver` : icône, halo, « Parler à... »), fait
  tourner la `MissionRun` (étape, véhicules de mission par nom, point de reprise), le repère
  (`MissionMarker`) et le GPS. Réussite : argent, `GameState.flags["mission_<id>"]`, sauvegarde.
  Échec (mort, arrestation, voiture perdue ou épave) : `MissionHud` propose Réessayer / Abandonner.
- Acte 2 (port) : rangs `MissionCatalog.RANKS` (`flags["rang"]`, `MissionData.promotes`),
  `StepCollect` (caisses posées autour d'un lieu, `points` en décalages, ou flottant sur la
  houle avec `at_sea` ; maillage partagé `crate_mesh()`), donneur `leboeuf` (commissariat),
  pot-de-vin `Bribe` (`police/bribe.gd` : cabine en état de marche, `Wanted.clear(&"pot_de_vin")`).
  Bateau de mission : `StepSteal` avec un `model` bateau → `MissionRun.spawn_afloat` (eau la
  plus proche, `IslandWorld.water_near`) ; rendez-vous en mer : `StepGoTo` `offset` + `direct`.
  Bande rivale en mer : `RivalBoat` (`gangs/rival_boat.gd`, `FLEE`/`CHASE`, cale sous
  `STALL_HEALTH`, `can_be_carjacked`/`carjacked` pour l'abordage), `StepBoatChase`,
  `StepGoTo.chasers`.
  Capture d'une mission à une étape donnée : `--mission=<id>,<n° d'étape>`.
- Braquages (J8) : `LandmarkModel.BANQUE`/`BIJOUTERIE` (intérieurs, `floor_rect` → plancher
  dans `ground_at`), `BankVault` (porte ronde), `HeistSite` (vitrines `JewelCase`, caméras
  `SecurityCamera`, cibles seulement `armed`), `StepHeist` (butin marqué `run.vars["butin"]`,
  alarme), `StepFence` (receleur Don Chatarra, commission), `ArmoredVan`/`StepArmoredVan`
  (fourgon blindé, `VehicleData.armor`), `HeistSafe`/`StepVilla` (coffre à percer, vigiles à
  cône de vue ; lieu `villa:<nom>` = `Villas.heist_villa`), `StepBank` (porte ronde, sacs :
  `Player.set_loot_bags`, `load_factor`). Voir `docs/SUIVI.md`.
- Rétro (refonte « console des années 90 + Miami 1986 », après la v1.1) : `RetroRenderer`
  (autoload) dessine la 3D dans un `SubViewport` qui partage le monde de la fenêtre (sa
  caméra recopie `root.get_camera_3d()` à chaque image ; la fenêtre a `disable_3d`), agrandi
  en pixels nets sous l'interface (`CanvasLayer` −100, `retro_screen.gdshader` : tramage 15
  bits). `Settings.retro` (Non, Hybride 360 lignes, PS1 240). Le jeu continue d'utiliser la
  caméra de la fenêtre (`get_viewport().get_camera_3d()`, `unproject_position`). Mesures
  GPU : sommer `RetroRenderer.render_viewports()`. Tremblement des sommets : globale
  `retro_snap`, `#include "res://shaders/include/retro.gdshaderinc"` après `render_mode` et
  `RETRO_VERTEX` à la toute fin de `vertex()` dans tout nouveau shader d'objet (pas sur ce qui
  est posé à plat sur le sol). Ciel : `shaders/sky.gdshader` (`DayNight`), palette HUD
  `UiStyle.MONEY`... et `UiStyle.retro_font()`. Néons : `NeonSigns` (`plan(map)` puis
  `build`, sel 139 : lames et rubans, `shaders/neon.gdshader` avec la police 5 × 7, lettre
  et état dans les UV) ; `ZoneData.neon_*`, `lamp_tint` (flaques des lampadaires en
  couleur d'instance), `palm_spots` (`IslandBuilder.palm_spots`). Décor des rues : `StreetClutter`
  (dernière passe du générateur, sel 149) : étals, terrasses, kiosques devant les vitrines
  (`ZoneData.stall_chance`...), cartons, herbes, linge (`laundry.gdshader`, alpha = pend),
  voitures sur cales, caisses du port ; du mobilier ordinaire (`StreetClutter.KINDS`). Vie des trottoirs : `StreetLife` (juste après, sel 151) :
  points `groupe`, `dominos`, `perron`, `mur` (pose `LEAN_WALL`), `boombox` et leurs objets
  (`LIFE_KINDS`), probabilités `ZoneData.talk_groups`... ; musique `Boomboxes` (boucle « salsa »
  de `MusicSynth.EXTRA`). Effets
  (étape 4) : `BlobShadow` (ombre en disque des personnages et véhicules, remplace leur
  ombre portée en rétro), `CarLights` (halos et traînées des feux, caché éteint),
  `Explosion.fireball` (`fireball.gdshader`), reflets peints (`glass`, `building`) ; tout
  shader d'effet qui n'existe pas au chargement va dans `ShaderWarmup`.
- Matières (refonte graphique, v1.9) : `shaders/include/detail.gdshaderinc` (`d_grain` carrés
  nets du monde, `d_noise`, `d_near` fondu au loin, `d_sky` occlusion selon la normale, à
  mettre dans `AO`) ; `terrain.gdshader` devine la matière à la couleur du sommet (vert =
  herbe, chaud = sable, gris = béton). Nuages et lune dans `sky.gdshader` (dérive `cloud_shift`
  donnée par `DayNight`, jamais `TIME`), `DayNight.MOON_DIR`, `NIGHT_FILL`, `WHITE`.
  Étalonnage (saturation, contraste, vignette) dans `retro_screen.gdshader` (`grade` = 0 avec
  la lueur, déjà faite par l'environnement).
  Personnages : `CharacterModel._loft` (volumes à huit pans posés sur des anneaux, normales
  lisses ; rester sous 3 000 sommets, `test_life.gd`) ; alpha du sommet = matière
  (`CharacterModel.Kind`, mêmes numéros que les constantes de `character.gdshader`), peinte
  dans `fragment()` d'après la position au repos (`rest_pos`) : visage, mèches, coutures,
  boutons ; yeux à `EYE_MAN`/`EYE_WOMAN`. Motif du haut `CharacterLook.motif` (`Motif`),
  rangé dans l'alpha de la couleur `EXTRA` de la palette, choisi sans tirage (`_motif_for`).
  Véhicules : alpha = `BlenderModel.MATTE`/`LACQUER`/`CHROME` (`finish_of`, d'après le nom du
  matériau Blender ; la peinture est laquée), normales lissées des surfaces brillantes
  (`smoothed`, préparées par `preload_models`), reflet peint `painted_world`
  (`include/reflection.gdshaderinc`, aussi dans `glass.gdshader`), couleurs du ciel en
  globales `sky_high`/`sky_low` données par `DayNight._share_sky`.
- Services (jalon « Vie ») : véhicules à part (`VehicleCatalog.SERVICE_PATHS`,
  `VehicleData.is_service()`/`is_emergency()`, modèles en boîtes `garbage`, `fire`,
  `ambulance` dans `VehicleModel`). Camion poubelle : `GarbageRound` (« Eboueurs ») crée un
  `GarbageCar` (hérite de `TrafficCar` ; arrêt par `TrafficCar.stop_gap`, éboueurs en
  `CharacterVisual` enfants du conducteur = coordonnées du monde, `release_crew`).
  Passants installés plafonnés (`Pedestrians.MAX_SEATED`). Capture : `--eboueurs`.
  Urgences : `Emergencies` (« Urgences ») crée des `Incident` (`world/emergencies/` :
  `FireIncident`, `MedicalIncident`, `ArrestIncident` ; personnages en `CharacterVisual`
  `top_level`) et leur envoie un `ResponderCar` (physique, `map.graph.route`, `go`/`leave`,
  `on_stolen`). Particules de feu : `Incident.flames()`/`smoke()` (allumer après
  `add_child`). `EventBus.vehicle_exploded`, `Vehicle.set_beacons`. Tenues `policier`,
  `pompier`, `ambulancier`, `eboueur`. Capture : `--urgence=feu|malaise|bagarre`.
  Histoires (étape 5) : `StreetStory` (hérite d'`Incident`, sans secours : `voleur`,
  `montres`, `mariage`, `predicateur`, `tournage`), lancées par `Emergencies` sur leur propre
  minuterie (`STORY_EVERY`, `pick_story`) ; `Incident.disturb` (coup de feu à côté) ; le
  fuyard devient un vrai passant (`spawn_fleeing`), abattu il lâche l'argent
  (`Pickups.drop_cash`). Jobs `ambulance` (`StepPickup.pose` LIE → `Jobs.hospital_curb`) et
  `pompier` (`StepExtinguish` : arrêtée près du feu, la lance du toit l'éteint), sirène.
  Sons de la rue (étape 6) : `StreetSounds` (« BruitsDeRue », sel 157) : trois lecteurs
  déplacés vers la source la plus proche (salsa filtrée derrière les fenêtres le soir,
  `SoundKit` « neon » près des enseignes la nuit, sirène au loin).
- Finitions (J9, v1.0) : `TitleScreen`, `PauseMenu`, `SettingsPanel` (`ui/`, style commun
  `UiStyle` : boutons avec `SoundKit.ui`) ; préréglages `Settings.quality`
  (`QUALITY_PRESETS` : résolution, ombres, MSAA, `glow`). Audio : `MusicSynth` (boucles
  calculées dans des fils), `SoundKit` (ambiances, bruitages courts, `make()` sans état),
  `MusicDirector` (nœud « Musique », humeur `mood_for`, ambiances `ambience_mix`, bus
  `Musique`/`Ambiance`). Dégâts des voitures : shader `vehicle.gdshader` (paramètres
  d'instance de `include/vehicle_damage.gdshaderinc`, toutes les carrosseries via
  `MeshKit.vehicle_material`), `Vehicle.dent_from`/`lose_bumper`/`catch_fire`/`explode`,
  `Explosion`, `VehicleDebris`. Effets : lueur et couleurs dans `DayNight` (`glow_for`),
  `Sparks.burst`, `CameraRig.shake`/`shake_near`. Astuces : `Tutorial` (enfant du HUD,
  `TIPS`, `flags["astuce_<id>"]`, `Settings.tips`). Version : `application/config/version`
  et `export_presets.cfg` (`version/code`, `version/name`), affichée sur l'écran titre.
- Jobs (`missions/jobs.gd`) : au volant d'un taxi (`body_style` `taxi`) ou d'un fourgon, un
  bouton du HUD lance un service ; chaque niveau est une `MissionData` construite à la volée
  (`job` non vide : pas de drapeau d'histoire), jouée par `Missions` avec son véhicule prêté
  (`MissionRun.adopt`, jamais retiré). `StepPickup` (client), `StepGoTo.point`/`stop`. Record :
  `GameState.flags["record_<job>"]`.
- Courses (J7) : `Race` (`missions/race.gd`, base commune, `Race.all`) : départ (`start_point`,
  `start_radius`, `start_height`), véhicule accepté (`accepts`), bouton du HUD
  (`Race.button_for`), parcours construit à la volée (`Race.compose` : une `StepGoTo` par
  porte, `shared_clock`, chrono = longueur / allure + marge), récompense et record
  (`flags["record_<job>"]`), drapeau à damier sur la carte (`map_label()`, vide pour le
  rallye). `Rally` (terre, `Rally.build_for(map)`), `BoatRace` (« TourDeLIle » :
  `L.BOAT_RACE`, bouées qui suivent la houle, `AHEAD` portes affichées), `AirRace`
  (« CircuitDesAnneaux » : `L.AIR_RACE` en (x, hauteur au-dessus de l'obstacle, z),
  `floor_under`, anneaux en MultiMesh émissif du groupe `STREET_LIGHTS`, l'anneau visé
  à part). `StepGoTo.direct` (GPS en ligne droite, sans routes) et `ring` (distance 3D, pas
  de repère au sol) ; `MissionStep.shows_marker`/`flies_there`. GPS : `set_target(point,
  hold, straight)` (`held` : pas de « Vous êtes arrivée » ni d'effacement à l'arrivée).
  Tremplins flottants : `SeaJumps` (« TremplinsFlottants », `L.SEA_JUMPS`, `ramps` en
  statique, `surface_at` lu par `Boat` en plus de la houle, `_ride_ramp` ; saut suivi comme
  `StuntJumps`, `flags["saut_mer_<n>"]`). `Boat._hold_pitch`/`_hold_roll` : gaz, frein ou
  direction tenus au décollage ignorés en l'air jusqu'au relâchement.
- Gangs (`scripts/gangs/`) : `GangCrew` (une bande créée par une étape : `StepEliminate`,
  `StepSteal.guards`, gardée par nom dans `MissionRun.crews`) place des `Gangster` sur les
  trottoirs (`free_spots`), les rend hostiles (approche, coup reçu, coup de feu proche), tire
  pour eux (`MAX_SHOOTERS` à la fois). Le chef = `boss_look()` (le Grand Kévin). Mission réussie :
  `release()`, la bande disparaît quand elle est loin. Repaire : lieu « QG des Requins ».
- État des voitures : `Vehicle.health` (1 = neuve), baisse aux chocs (`_check_impact` :
  variation de vitesse d'une image au-delà de `IMPACT_FROM`) et aux balles ; fumée sous
  `SMOKE_BELOW`, moteur affaibli puis épave (`engine_factor()`). Après une téléportation,
  appeler `forget_impacts()`. Garage : `Workshop` (`world/workshop.gd`, emplacement bleu devant
  l'atelier) ouvre `ui/workshop_menu.gd` (réparer, repeindre = perdre la police si elle ne
  voit pas, revendre `SALES_PER_DAY` voitures par jour). Capture : `--atelier`.
- Données en `.tres` : `data/vehicles`, `data/zones` (`ZoneData` : richesse, styles, voitures,
  argent en poche, habillage), `data/shops`.
- Événements : `EventBus.stimulus_emitted(kind, position, radius, source)` fait réagir les
  passants (`accident`, `mort`, `agression`, `coup_de_feu`, `racket`) ;
  `EventBus.crime_committed(kind, position, severity, offender)` est écouté par `Police` : les
  passants qui voient (ou entendent) un délit de l'héroïne courent à une cabine ; un appel
  abouti appelle `GameState.wanted.report()` (`police/wanted.gd` : chaleur, étoiles, zone de
  recherche). Barème des délits : `Wanted.CRIMES`.
- Police (`scripts/police/`) : `Police` (témoins, appels) crée `PoliceUnits` (voitures
  `PoliceCar` = `TrafficCar` avec une tâche PATROL/PURSUIT/PARKED/BLOCK, agents `Cop`, barrages,
  vue, arrestation, « coincée en voiture » ; `BeachPatrol` : le quad de la plage).
  Commissariat et hôpital : `world/services/`.
  Sons synthétisés (sirène, alarme, rotor) : `police_sounds.gd`, tous préparés au chargement
  par `PoliceSounds.prepare()` (la sirène coûte 25 ms à synthétiser).
- Police en mer et dans les airs (J7) : `CoastGuard` (vedette `vedette_policia`, pilote et
  tireur : `SEA_UNITS` selon les étoiles quand `PoliceUnits.heroine_at_sea()`, apparition au
  large hors de vue, sonde du fond `clear_heading`/`deepest_heading`, attente au rivage,
  éperonnage à `RAM_STARS`) ; `PoliceHeli` (enfant de son `Helicopter` `halcon_policia`,
  pilote et cible du combat : orbite, montée devant les obstacles, projecteur la nuit avec
  le pinceau `beam_mesh()` du phare, rafales ; `take_hit` abîme l'hélicoptère ; abattu →
  `heli_wrecks`, répit `HELI_COOLDOWN`). Tirs de la police : `PoliceUnits.fire_at(bouche,
  cible, source, portée, précision, corps à ignorer)` (jamais quand elle plonge :
  `heroine_hidden()` ; balle perdue arrêtée par l'eau). Combat : cible `is_airborne()`
  (optionnel) = visée sans limite verticale, portée × `AIR_REACH`, coque tolérée `AIR_HULL`.
  Cinq étoiles : `SEALS` (barrages de `build_roadblock(..., site)` au port et à
  l'aérodrome, hors de vue, jamais à moins de `SEAL_NEAR`), hors du compte des barrages
  ordinaires.
- Combat (`scripts/combat/`) : `Combat` (enfant du joueur), armes en `.tres` (`data/weapons`),
  cibles = groupe `Combat.TARGET_GROUP` avec l'interface décrite dans `combat.gd`.
  Armes lourdes (v1.1) : `WeaponData.projectile` → `Projectile` (roquette, grenade) →
  `Explosion` (`radius`, `offender`), `ScorchMarks` (traces au sol), `WeaponData.flame` →
  `Combat._flame_puff` et `Burning` (gens en feu), `spin_up`/`fire_slow` (minigun). Vente
  chez Paco : `ShopItem.unlock` (drapeau de mission), annoncée par `Shops`.
- Boutiques (`scripts/world/shops/`) : `ShopSite` (une par boutique, comptoir, vendeur
  `ShopClerk` qui est une cible) ; braquage express = `Holdup` (jauge d'intimidation, sac,
  alarme), affiché par `ui/holdup_hud.gd`. `ShopSite.robbing` = le braquage en cours (le
  joueur s'en sert pour le bouton « Crier »).
  Magasins où l'on entre (retours d'après la 1.9) : genres `armurerie` et `mode` de
  `ShopModel` = les murs de la supérette (`_build_store`), aménagés par `StoreFittings` ;
  placés par `L.STORES` (après les services, sel 181 ; `L.SHOPS` ne bouge pas), stock commun
  par `ShopData.stock_of`. Menu `ShopMenu` : liste d'entrées {texte, achetable, action},
  onglets de l'armurier, essayage (caméra devant elle, `open_wardrobe()` pour une armoire).
  `WeaponMods` (pièces, `apply` sur une copie ; `Arsenal.mods`, `data_of`, visibles dans
  `WeaponModel`), délit `tir_silencieux` (vu seulement), gilet `GameState.armor`
  (`absorb`), tenues `Outfits` (`flags["tenue"|"tenues"|"tenues_grillees"]`, `wear` :
  incognito si la police ne la voit pas).
- Souris (PC) : pas dans la table des actions ; `InputRouter.mouse_button()` ne reçoit que les
  clics que l'interface n'a pas pris.
- Personnages : un seul maillage low-poly animé **par shader** (pas de squelette),
  `CharacterVisual` + poses (`CharacterVisual.Pose`), look par quartier (`character_look.gd`).
- Véhicules : physique à rayons maison (`vehicles/vehicle.gd`), surfaces dans `surfaces.gd`.
  Conduite assistée (`Vehicle.assisted`, posé par `Player._drive` selon `Settings.drive_assist` ;
  jamais la police ni la circulation, dont les pilotes sont réglés sans) : `_steer_assisted`
  (joystick à fond = limite des pneus, contre-braquage), `_update_drift`/`drift_angle`
  (dérapage entretenu : frein à main puis gaz), `_assist_yaw`, `_assist_air` (gaz tenus au
  décollage ignorés), `look_lead` (caméra). Tests `test_drive_assist.gd`.
  Les voitures de la circulation roulent **sur rails** (cinématique, presque gratuit) et
  repassent en physique au choc (`life/traffic_car.gd`). Deux-roues (`VehicleData.two_wheels()`) :
  la physique reste droite, seul `Vehicle.seat_parent()` (modèle, roues, pilote) penche ; un
  conducteur peut avoir `thrown_off(vehicle, velocity, impact)` (éjecté au gros choc). `VehicleData.drivable` (la moto est un
  décor), `livery` (garde ses couleurs). Dépanneuse : `TowHitch` (enfant « Attelage »),
  `Generic6DOFJoint3D` en physique, remorque qui suit sur rails dans la circulation.
- Poses : `CharacterVisual.Pose` = les `special_pose(id)` de `character.gdshader` ; les poses
  du haut du corps vont de `FIRST_UPPER_POSE` à `LAST_UPPER_POSE` (15 à 18), `RIDE` (19, à
  moto) est une pose entière, attentes de l'héroïne 20 à 23, salut `WAVE` (24) et adossé au mur `LEAN_WALL` (25) aussi
  (`PlayerIdle`). Uniform d'instance `body` (inclinaison, épaules rentrées) :
  `CharacterVisual.set_body`. Ajouter une pose = l'ajouter aux deux endroits.
  Refonte des animations (v1.9) : `CLIMB` (26), `TREAD` (27, surplace dans l'eau), `RELOAD`
  (28, haut du corps) ; `leg_cycle` et `lowest` (le pied d'appui touche toujours le sol),
  démarches `body.z` (homme, femme, costaud ; `armed` : pas de mains dans les poches),
  élan `body.w` (calculé dans `animate`), `panic` ; gestes = uniform d'instance `act` :
  `strike` (coup), `recoil`, `flinch`, `land`, `set_axis` (volant : `Vehicle._steer_driver`,
  ou vitesse verticale du saut) ; `anim.z` = pose + 64 × pose quittée (`from_pose`, fondu
  direct). L'arme suit par `CharacterVisual.hand()`/`hand_known()`. **Toute formule de
  `leg_cycle`, `lowest`, `strike_curve`, `locomotion` (bras droit, torse, bassin) et des
  poses 12, 15 à 18 et 28 est recopiée dans `CharacterPoses`** (`test_animation.gd` compare).
- Cascades (Bitume, `docs/PLAN_FUN.md`) : `StuntScore` (« Cascades » de l'île) : figures
  continues (`add_points`, `live`) et d'un coup (`trick`), multiplicateur ×1 à ×5,
  encaissement `cash_in` après `CHAIN_TIME` (pas en mission), combo cassé par
  `Vehicle.impacted` ; `Traffic.lane_side` (contresens), `Traffic.car_velocity` (voitures sur
  rails) ; affichage `StuntHud`. Capture : `--combo`. Ralenti : `SlowMotion` (statique, seul
  à toucher `Engine.time_scale` : `request(id, vitesse, secondes réelles, priorité, cinema)`,
  `release`, `hit_stop(ms)`, nœud « Ralenti » de l'île qui l'avance, `reset()` en sortie et
  dans `TestSuite.cleanup`) ; caméra de saut `CameraRig.stunt_cam`.
- Tuning (Bitume 3/6) : `VehicleTuning` (pièces, prix, `apply(base)` sur une copie,
  `to_dict`/`from_dict`), `Vehicle.retune(t)` (`base_data` = le `.tres`, `data` = la copie),
  `Vehicle.model_data()` pour reconnaître un modèle (jamais `data.resource_path`),
  `Vehicle.hop()` (hydrauliques, bouton du HUD), `Workshop.tune`, page « Préparer » de
  `WorkshopMenu`.
- Nitro (Bitume 4/6) : `Nitro` (enfant « Nitro » du véhicule, `Nitro.fit(v)` depuis
  `retune`, `Nitro.of(v)`) : `fire()`, `charges`, `thrust(vitesse, au sol)`, flammes en
  particules des fumées de roues ; `CameraRig.fov_kick` ; bonus `StuntScore.NITRO`.
- Garage de la planque (Bitume 5/6) : `Garage` (`Garage.current`, `IslandWorld.garage`) :
  anneau `bay`, places `slots` (`curb_slots`), fiches `Garage.records()` dans
  `flags["garage"]`, `store(v, joueur)`, `refresh(centre)`, `build`/`finish` (une voiture
  d'après sa fiche) ; `SaveGame.VERSION` 2.
- Courses de rue (Bitume 6/6) : `StreetRace` (hérite de `Race`, `IslandLayout.STREET_RACES`,
  `build_course` sur `map.graph.route`, ouvert 21 h à 4 h : `is_open`), rivaux `RacerCar`
  (hérite de `ResponderCar` : `launch`, `progress_at`, élastique `band`) ;
  `ResponderCar.max_speed()` et `yields_to_heroine` ; délit `course_de_rue`.
- Affaires (Les Affaires 1/6) : `BusinessData` (`data/business/*.tres`, `Businesses.PATHS` :
  bâtiment `building`, prix, `income`, `cap_days`, `perk`) ; `Businesses` (« Affaires » de
  l'île, `Businesses.current`, `IslandWorld.businesses`) : comptoir par business
  (`LandmarkModel.counter_local`), panneau « SE VENDE » puis « DE LA CHISPA », caisse
  `flags["affaires"]` (`accrue` par jour jusqu'au plafond, `collect` sur place), achat
  `buy`, bouton `hint_for`/`act` (branché dans `Player._update_interaction`). Avantages :
  `tuning_price` (Fredo, `Workshop.tune` et `WorkshopMenu`), `fence_commission`
  (`StepFence.rate()`), cubano (soin), alibi (`Wanted.drop_star`, `flags["alibi_jour"]`).
  Bâtiments `LandmarkModel.ARCADE`, `VIDEOCLUB`, `DISCO`, `FOODTRUCK` en fin de
  `L.SERVICES` (clé `street` : le long de cette rue). Carte : `Radar.draw_dollar`. Le port
  (`PortBusiness`) garde son versement automatique.
  Raids (Les Affaires 2/6) : `Businesses.raid_hour(jour)` (tirage fixe par jour),
  `raid_refusal`/`try_raid` (cible tirée selon la caisse), `build_raid` (mission
  `job` = `raid`, `retry` faux : ratée, elle s'arrête sans panneau ; `start_banner` faux),
  bande `racket` posée dès le départ, gérant mains en l'air ; perdu (`mission_ended`) :
  caisse vidée, `eteint` = jour. Lieu de mission `affaire:<id>` (`MissionRun.resolve`).
  Bipeur : `EventBus.pager_message(numéro, texte)` → `Pager` (HUD), son `bipeur`.
  Territoires (Les Affaires 3/6) : `Turf` (« Territoires » de l'île, `Turf.current`,
  `IslandWorld.turf`) : secteurs `L.TURFS` (rectangles), bande `gang_of(n)` (`flags["turf_<n>"]`,
  sinon celle du plan ; `give_to`), `sector_at`/`owns_at`, places des trottoirs `spots` et coin
  `posts` par secteur ; guetteurs (`update_loiterers`) puis guerre `build_war` (job `turf` :
  trois `StepEliminate` (`rapid` à la dernière), `StepHold`) ; contre-attaque `attack_hour`,
  `try_attack`, `build_defense` (job `turf_defense`, `StepEliminate.time_limit`) ; revenu
  `accrue`/`collect` (`Hideout.rest`) ; `crew_look` (passants roses des points `perron`/`mur`) ;
  lieu de mission `turf:<n>` (`rally_point`) ; `check_queen`.
  Équipe (Les Affaires 4/6) : `Squad` (hérite de `GangCrew`, « Equipe » de l'île,
  `Squad.current`) : `recruit_candidate` (`Pedestrian.her_crew`), `recruit`/`add_mate`,
  `MAX`, `seats(data)`, `seat_position`, `door_position`, `_pick_targets` (bandes hostiles,
  `Cop` si recherchée), `shoot`, `decoy_for` (lu par `GangCrew.fire`), `toggle` ;
  `Follower` (hérite de `Gangster` : `_follow_spot`, `board`/`get_out`, `seated()`) ;
  `Combat._can_aim_at` ignore les `Follower`.
  Élection (Les Affaires 5/6) : donneur `probite` (Mairie), `probite_1` à `_4` ;
  `StepPlant` (poser : panneaux `source` = "pub" (`billboards_near`), `points`, ou la voiture
  `vehicle_model` ; `hold_time`, `guards` en tenue `&"securite"` (`GangCrew.set_style`) qui ne
  doivent pas la voir, `fuse` puis `explode`, `safe_distance`) ; `MissionCatalog.mayor_elected()`
  (`MAYOR_FINE` dans `GameState.arrest`, `MAYOR_ZONE` dans `Wanted._set_stars`).
- Cabines (`docs/PLAN_FUN.md`, partie 3) : `PayphoneCalls` (« Cabines » de l'île,
  `PayphoneCalls.current`) : cabines de `map.scenario_points` (`point_broken` exclues),
  `update` (tirage `RING_CHANCE` par passage, `called_today`, `ring_refusal`), `ring`
  (sonnerie `SoundKit` « sonnerie » en 3D, radar `Radar.draw_phone`), `can_answer`/`answer`
  (« Décrocher » dans `Player._update_interaction`), `choose`, `build(défi, cabine, map,
  rng)` → `MissionData` job « cabine » (`retry` faux) ; `declined` (via
  `Missions.decline(data)`) ; arme prêtée `Arsenal.lend`/`take_back` ; records
  `record_flag`/`count_flag`. Défis `ChallengeData` (`data/challenges`, genres `carnage`,
  `demolition`, `cible`, `fragile`, `chrono`, `flics`), étapes `StepKillCount` (arme
  imposée, bande `GangCrew.set_melee` : battes, `strike`), `StepDestroy`
  (`Vehicle.explosions`), `StepMark` (cible au volant d'un `ResponderCar`, puis passant
  `Pedestrian.marked` via `TrafficCar.escaped`), `StepKeepWanted`, `StepGoTo.health_label`
  (jauge de la marchandise).
  Collection (partie 3, étape 2) : passe `Collectibles` (sel 179, dernière du générateur,
  `building_grid`, `spot_ok`) → `map.cassettes` ({"position", "where"}) et
  `map.fortuna_flamingos` ; nœud `Collection` (« Collection », `Collection.current`) :
  `collect(i)` (`flags["cassettes"]`), chansons `SONGS` (toutes les `PER_SONG`, rendues par
  `MusicDirector.ensure_song`, jouées au volant : `radio_for`, `Settings.radio`,
  `next_station`, bouton « Radio » du HUD), `break_flamingo(i)` (`flags["flamants"]`), la
  vengeance `build_fortuna` (job `fortuna`, `fortuna_refusal`) → arme `pistolet_or`.
  Carnet (étape 3) : `Stats` (« Carnet » de l'île : `flags["stat_*"]`, `add`, `travel`,
  `mode_of`, écouteurs de l'`EventBus`, `notebook(info)`), `Completion` (`WEIGHTS`,
  `items`/`percent(info)`, `info_for(world)`), page « Carnet » de `PauseMenu` ; cadran
  `PhoneDial` (HUD, « Composer un numéro » devant une cabine) → `Cheats.dial` (« Triche »,
  `CODES`, `digits` du clavier, `flags["tricheuse"]`, `IslandWorld.spawn_vehicle`).
  Donneurs du coin (étape 4) : `paulette` (Palmiers) et `prophete` (centre-ville), missions
  `act` = 0 ; `StepSmash` (haie devant le muret d'un pavillon, `hedge_spots`, engin prêté
  `cart_model`), `StepCatch` + `AlleyCat` (chat qui fuit par à-coups, rues et trottoirs
  seulement), `StepDestroy.vehicle_model` (voitures précises à cabosser sous `dent_below`),
  `StepRob.time_limit`/`shared_clock`, `StepIgnite` + `Pyre` (cible qui ne prend que le
  feu, `catch_fire`) + `WeaponLoan` (arme prêtée, rendue à `_exit_tree`) ; armes
  `rouleau` (`WeaponData.stun` → `Pedestrian.knock_out`), `fusil_chasse`, `molotov`
  (`Projectile` kind `molotov` → `shatter` → `FirePool`) ; bétonnière `betonniere.tres`
  (style `mixer`, `VehicleModel._mixer_drum` → `MixerDrum` qui tourne).
  Donneurs de l'étape 5 : `pecheur` (Pontons) et `caddie` (Golf) ; grenade ou balle de golf
  à l'eau : `Projectile.sunk`, `underwater_blast` → `EventBus.underwater_blast` ;
  `FishShoal` + `StepDynamite` (grenades prêtées), `Dolphin` + `StepDolphin`,
  `StepCollect.on_floor` (`floor_spot`, bouées) ; `WeaponData.underwater` (harpon : le
  combat continue à la nage, `Player._physics_process`) ; projectile `golf`
  (`Combat.GOLF_LOFT`) ; lieux `golf:<n>`/`golf:club` (`MissionRun.golf_spot`) ;
  `StepGoTo.no_hit_text` ; `Debtor` + `StepConvince` ; `MissionRun.clear_vehicles` rend
  tout de suite les `WeaponLoan`.
  Donneurs de l'étape 6 : `notaire` (centre-ville) et `pilar` (food truck) ; `Jogger` +
  `StepJogger` (promenade `map.beach["promenade"]`), `PromoterHeli` + `StepHeliHit`
  (hélicoptère animé sans physique, cible `is_airborne` ; aire réservée par
  `AircraftSpots.held`), `StepGoTo.cool_time` (marchandise qui refroidit), arme `hachoir` ;
  bornes de l'arcade : `InvadersGame`, `RacerGame` (logique pure), `ArcadePanel` (HUD, jeu en
  pause, `flags["record_arcade_*"]`), branchées par `Businesses.ARCADE_HINT` (caisse vide),
  tableau `Businesses.board`.
- Retours (v1.8) : `MapLegend` (bouton « Légende » de la carte, `draw_icon`, capture
  `--map=legende`), `SignFit` (enseigne à la largeur de sa façade : `fit(label, largeur)`,
  `pixel_size`), panneaux et places tracées du `Garage` (`refresh_signs`, astuce par
  `EventBus.tip_requested`), borne d'arcade publique (`Businesses.near_cabinet`,
  `CABINET_PRICE`, `ArcadePanel.open(prix)`, `--near=borne`). Voitures des années 80 :
  `VehicleData.shape` (silhouette Blender de `cars.py` : `CLASSICS`). Circulation
  pendulaire : `Commute` (statique, d'après `DayNight.clock` : `density`, `max_cars`,
  `pace`, `goal_zones`, `occupancy`, `parked`), `TrafficCar.commute_to`/`commuting`,
  `Traffic.commute_goal`/`zone_center`, `ParkedCars.spot_used` (une place vide selon
  l'heure : les tests qui veulent une voiture garée à une place donnée fixent
  `DayNight.clock`).
- Acte 4 (`docs/PLAN_FUN.md`, partie 4) : casino *Le Flamant Rose* : `CasinoModel`
  (`world/services/`, bâtiment `LandmarkModel.CASINO`, plancher `floor_rect`, places en
  constantes, `points()` : `croupier`, `joueur`), nœud `Casino` (`world/casino/`,
  `Casino.current` : `near_roulette`/`play`, `table_xf`, `enzo_car`, lieux de mission
  `casino:table|roulette|entree`), `RouletteGame` (logique et argent, plafond
  `DAILY_CAP`) et `RoulettePanel` (HUD, jeu en pause). Donneur `enzo` ; étapes
  `StepDinner` (donneur assis à table, caché devant sa porte par `GiverAway`),
  `StepDuel` (course à deux sur `StreetRace.build_course`, voiture prêtée `voiture`,
  rival `SuitorCar` : hérite de `RacerCar`, freine avant les virages, se traîne après
  `LET_WIN`, `_rescue` s'il est coincé), `StepPaparazzo` (hérite de `StepMark` : rattrapé
  à pied, il donne la pellicule).
  Contrebande (2/6) : `StepAircraft` (appareil prêté sur sa place d'`AircraftSpots`, ou
  `place`), `StepDrop` (cibles, bouton de l'étape, viseur `Airdrop.predict` = même calcul que
  la chute `Airdrop`), `StepWinch` (barge, treuil, `CameraRig.look_down`, vedette rappelée).
  Bouton d'une étape : `MissionStep.action_text`/`act` (à bord : HUD, avant jobs et courses ;
  à pied : bouton Action, `Player._update_interaction`).
  Golf (3/6) : `GolfRound` (nœud avancé par `StepGolf` : voiturette du Don sur rails,
  `route`/`parking`, états `State`, putt `sweet_spot`/`is_holed`, `GolfDon` = le toucher fait
  rater), jauge `PuttHud`, `StepAmbush` (fuite `escape` ou prime), `HitHeli` (hérite de
  `PoliceHeli` : méthodes `_her_position`, `_ground_height`, `_crew_look`, `_fire`..., appareil
  `data`), `HitCart` (voiturette de tueurs), tir commun `HitHeli.shot`.
  `stage(run)` d'une étape = sa mise en scène pour `--mission=<id>,<n>`.
  Équipe de braquage (4/6) : `Specialists` (« Recrues » de l'île, `Specialists.current` :
  `ROLES` Concha `chauffeuse`, Luz `pirate`, El Mudo `tireur` ; mission faite → elles
  attendent près de la planque, `hire(role)`, `has`/`available`, `flags["blesse_<rôle>"]` =
  jour) ; dans l'équipe, `Follower.role`, `Squad.specialist(role)`. Passagère :
  `Player.set_chauffeur(Chauffeur)`, `is_passenger()`, `swap_seats()` (bouton du HUD, touche
  T), `leaning`, visée à 360° (`Combat.ride`), `EventBus.seat_changed`,
  `TouchControls.ride_layout()` ; `Chauffeur` (`goal`, `locked`, `pace`) conduit par
  `RoadPilot` (suit `graph.route` en physique, partagé avec `ChaseCar`, la berline de tueurs
  de `HitCart`). `Squad.jams(p)` : caméras et cabines coupées autour de Luz ; `Marksman` :
  El Mudo posté (`find_perch`), muet tant que la bande est calme. Déguisement :
  `SiteGuards.dress_code` + `Disguise` (soupçons 0 à 1 : `is_fooled()`, courir, sauter,
  coller un garde ; arme = démasquée), style de gardes `&"smoking"`, tenue `serveuse` de
  `Outfits.GIFTS` (jamais vendue : `give`, `clean`), plateau `Player.set_tray`. Étapes
  `StepMeet`, `StepRide`, `StepCover`, `StepServe` (`yacht(map)`, `deck`, `stern`, lieu
  `yacht:poupe`) ; `StepVilla.owner` (`villa:traiteur` = la seconde villa,
  `Villas.rank_of`), `cameras` (balayage, `jammed` si Luz). **Dans `begin`, un objet de
  `run.vars` peut être l'ancien, en cours de libération (« Réessayer ») : tester
  `is_queued_for_deletion()`.**
  Fête (5/6) : `chucho_10` ; `YachtParty` (« FiestaBlanca », décor sans collision dans le
  repère du yacht : invités, Don, salsa ; `panic`, `blackout` = `lights_on` à 0 autour du
  yacht, `climb`), `StepServe.party` (démasquée → fusillade, `run.vars["demasquee"]`),
  `StepFiesta` (noir : `GangCrew.sight` réduit ; renfort ; Concha, Luz, El Mudo sur un bateau
  = `Marksman.deck`), `DonHeli` (hérite de `PromoterHeli`, animé, étapes `Leg`),
  `StepDonFlight` (abattre, ou « SAUTER SUR SES PATINS » depuis un hélicoptère : `act`
  remplace le décor par un vrai `Helicopter`), `StepDonLast` (à terre) ;
  `flags["fin_fortuna"]` = `abattu`, `patins` ou `aerodrome`.
- Relief (demandé pendant l'acte 4) : `Relief` (`island/relief.gd`) : `CITY_HILLS` (bosses en
  cos² ajoutées à l'identique au terrain, `add_city_hills`, et aux routes **après** leur
  lissage, `IslandGenerator._climb_city_hills` : carrefours plats, montée entre les deux ;
  jamais sous une boutique ou un service : `test_relief.gd`), `add_wild` (`WILD_HILLS`,
  ravines, ravin `BARRANCO` : terrain seul, effacé près des routes et de `CALM_SPOTS`), côte
  sauvage `wild_coast(p)` (falaises), `COVES` (criques en pente douce). Pont : `L.BRIDGES`,
  `Road.bridge` + `Road.lift` (`_lift_bridge`), tablier compté comme route **et** comme pont
  dans `index_roads`, dessiné par `ViaductBuilder` ; `_clear_under_decks` garde le terrain
  sous les tabliers. `WildCoast` (sel 191 : `reserve()` après le golf, `place()` après
  `Wilds`) → `map.wild_coast` (grotte `cave_floor`/`in_cave`, `lookouts`, `camps`) et sauts
  `Jump.cliff`/`sea` en fin de `map.jumps` ; `WildCoastBuilder` (rochers `_tunnel` : grotte et
  arche). En jeu : `Lookouts` (« Miradors », `flags["mirador_<id>"]`), `StuntJumps`
  (`CLIFF_DISTANCE`, l'eau vaut atterrissage), trésor `flags["grotte_trouvee"]`. Magasins
  de `L.STORES` épinglés par `at`. Captures : `--near=grotte|crique|mirador|saut_falaise`,
  `--at="Puente de la Calanque"`.
- Rues vivantes : `Palms` (`island/palms.gd`, `shaders/palm.gdshader` : alpha = souplesse au
  vent, 0 = tronc) : quatre espèces (`species_at` selon le quartier), un maillage de près et un
  de loin par morceau de `SMALL_CHUNK` (même `custom_aabb`, bascule à `PALM_DETAIL`).
  `StreetMeshes` : mobilier ajouté (`SOLID` = collision, `VARIANTS`) et modèles de quartier des
  lampadaires, bancs et poubelles (`PropMeshes.variant_for` : un seul par quartier, sinon les
  appels de dessin doublent). `shaders/prop.gdshader` : matière par l'alpha de la couleur
  (`PropMeshes.TAG_*`). `StreetDressing` (sel 193, dernière passe, hérite de `StreetClutter`) :
  tables `CURB`, `BACK`, `WALL` par quartier, jamais au milieu du trottoir. Casse : tout est
  dans `Breakables.RULES` (façon, vitesse, ralentissement, rayon, balles, débris) : **un nouveau
  type de mobilier y a sa ligne** (`test_street_dressing.gd` le vérifie) ; `bullet_line` et
  `strike` appelés par `Combat`, `Breakables.current`. Palmier abattu : `FallingPalm`
  (`palm_speed(masse)`). `Vehicle.exploded` : `Player._can_take` et `enter_vehicle` refusent,
  `blown_out` l'éjecte. Galerie : `res://scenes/test/prop_gallery.tscn` (`--page=N`,
  `--palmiers`, `--casse`). Captures : `--near=<type>`, `--near=palmier,8 --abattre=1`.
  Distance d'affichage d'un MultiMesh : mesurée au **centre** de sa boîte, donc jamais plus
  courte que la demi-diagonale du morceau.
- Tests : `tests/unit/test_*.gd` (classe `TestSuite`, `assert_eq`, `assert_true`...), lancés
  par la scène `tests/run_tests.tscn` (les autoloads sont donc disponibles).

## Conventions

- GDScript **typé**, tabulations, commentaires `##` et textes du jeu **en français**, ton
  parodique (années 80, humour noir).
- Une fonctionnalité = des tests (placement, comportement, cas limites). Ne jamais désactiver un
  test pour passer.
- Matériaux : `MeshKit.vertex_color_material(roughness, emissive, double_sided)` (le
  double face n'a pas d'émission : pour un objet allumé vu des deux côtés, prendre le simple
  face émissif et ajouter les deux enroulements, comme les anneaux d'`AirRace`). Les surfaces
  émissives ne brillent qu'avec l'uniform d'instance `lights_on` ; le groupe `STREET_LIGHTS` est
  allumé la nuit par `DayNight`. Éclairage commun : `shaders/include/lighting.gdshaderinc`.
- Générateur :
  - un **RNG séparé par nouvelle passe** (`L.SEED + 1`, `+31`, `+47`, `+53`, `+59`, `+61`,
    `+67`, `+71`, `+73`, `+79`, `+83`, `+89` déjà pris ; `+97`, `+101` et `+107` pour le décor
    de `WildsBuilder`, `DocksBuilder` et `SeasideBuilder` ; sels 103 `Seaside` (+7 :
    couleurs des bateaux amarrés), 109 `GolfCourse`, 113 `Villas`, 127 centre commercial,
    131 météo, 137 `Islet`, 139 `NeonSigns`, 149 `StreetClutter`, 151 `StreetLife`, 157 `StreetSounds`,
    193 `StreetDressing`, 163 `BuildingMassing`, 167 `AlleyClutter`, 173 `Roadworks`, 179 `Collectibles`, 181 `L.STORES`, 191 `WildCoast`) pour ne
    pas décaler le reste de l'île ;
  - **tirages locaux** (depuis J6 (3/6)) : le décor repart d'une graine propre à chaque tronçon
    de route (`Road.key()`), immeuble ou bout de grille (`IslandGenerator.local_seed(passe,
    a, b, c)`, `spot_seed(passe, position)`) ; ajouter quelque chose ne change l'île qu'autour
    (le port : 13 immeubles). Garder ce principe dans toute nouvelle passe. Une route
    `"bare": true` (l'impasse du port) n'a ni immeubles, ni mobilier, ni boutique ;
  - grille d'occupation `OCC_CELL` 2 m (`OCC_ROAD`, `OCC_SOLID`, `OCC_FURNITURE`) ;
  - `road_clearance_at(x, z).x` = distance au bord de l'asphalte, trottoir `SIDEWALK` = 2 m ;
  - `coast_distance_at`, `surface_at`, `is_land` lisent le **sommet le plus proche** de la
    grille de 8 m (en escalier, jusqu'à 4 m d'écart) : interpoler `map.coast` pour placer
    quelque chose à une distance précise du rivage (`Seaside._coast`). Un sommet pile sur le
    trait de côte peut tomber à l'eau : faire passer la côte d'un quai sous sa dalle ;
  - aplanissement sous les routes (`_flatten_segment`) : à poids plein, la route la plus
    proche l'emporte (sans ça, deux rues voisines faisaient des marches dans le terrain).
- Orientations : bâtiment `yaw = atan2(-t.y, t.x)` (X local le long de la route, +Z local à
  droite) ; mobilier `atan2(out.x, out.y)` (−Z face à la route) ; un `Label3D` regarde +Z, le
  tourner de PI pour qu'il regarde −Z.
- Performances (Poco F5) : `visibility_range_end` sur tout ce qui est petit, pas d'ombres pour
  les petits objets, maillages fusionnés par chunk. Repères (`--bench=10`, machine de dev) :
  environ 300 appels de dessin et 3,2 ms de physique au ghetto (planque), 500 et 5,3 ms au
  centre-ville, 150 et 2,6 ms au port (île redistribuée au J6 (3/6)), 295 et 4,5 ms à la
  plage, 235 et 3,7 ms aux pontons (J6 (4/6)) ; fin du J6 : 293 appels à la planque, 535 au
  centre-ville, 300 au port, 389 à la plage, 382 dans Les Hauts, 196 au sommet du volcan ;
  J7 (3/6) : 299 à la planque, 504 au centre-ville, 305 au port, 323 à la plage, 307 dans
  Les Hauts ; en hélicoptère au-dessus du centre (toute l'île visible) 454 à 40 m, 334 à
  120 m, 308 à 250 m ; J7 (4/6) : 280 à l'aérodrome (268 avant, avec les avionnettes en
  décor), 295 en avion à 120 m au-dessus du centre ; J7 (5/6) : en bateau de nuit à la plage,
  80 appels et 2,3 ms de physique au calme, 108 à 116 et 4,2 à 5,6 ms à quatre étoiles (deux
  vedettes et l'hélicoptère).
  Fin du jalon « Modèles » : 283 appels et 724 000 triangles à la planque, 521 et 872 000 au
  centre-ville, 369 et 463 000 à la plage (les triangles ont augmenté d'un tiers, pas les
  appels de dessin).
  Jalon « Monde » (v1.4, `--bench=10 --new-game` sous Xvfb, avant → après) : 515 → 504
  appels à la planque, 532 → 506 au centre-ville, 382 → 388 à la plage, 336 → 370 dans
  Les Hauts (sous le viaduc).
  Jalon « Intérieurs » (v1.5) : 519 à la planque, 539 au centre-ville, 375 dans la cour de
  la base ; dedans 140 (mairie), 148 (musée), 149 (école), 164 (bunker). Les modèles des
  véhicules sont lus au chargement (`VehicleModel.preload_models`) : relire un maillage
  importé en cours de partie attend le fil de rendu (pic de 430 ms).
  Rues vivantes : 624 appels à la planque (575 avant), 634 au centre-ville (588), 436 à la
  plage (389), 426 dans Les Hauts (380) ; triangles inchangés.
  Mesures bruitées (physique de 5 à 12 ms pour une même version) : comparer à la version
  précédente sur la même machine, plusieurs fois, au besoin sans rendu avec `--headless`.
  Fuites : `--endurance=30` (sans rendu), comparer objets et mémoire d'un même lieu.
- Pas de nouveau `StandardMaterial3D` (ni de nouveau shader) créé en cours de partie : sa
  compilation fige le jeu (30 ms mesurées). Le préparer au chargement ou réutiliser un
  matériau existant (`MeshKit.vertex_color_material`, `CombatFx._glow_material`).

## Pièges déjà rencontrés (Godot 4.7)

- Les tableaux `const` imbriqués typés sont buggés : utiliser des tableaux non typés.
- Pas de lambda dans une coroutine appelée depuis un thread (crash).
- Pas d'`AudioStreamGenerator` : un générateur libéré pendant une lecture figeait le jeu
  (J6), et même partagé et jamais libéré, le fil audio du téléphone plantait en le lisant
  (en conduisant, v1.0.4). Le son des moteurs est en boucles enregistrées (`EngineLoops`),
  jouées plus ou moins aiguës par `VehicleAudio`.
- `CPUParticles3D` : après chaque `amount = ...`, appeler `ParticleBuffer.blank(p)` (mémoire
  graphique non initialisée, dessinée telle quelle : triangle noir sur le ciel ; vérifié par
  `test_graphics.gd`).
- `BILLBOARD_PARTICLES` : toujours `billboard_keep_scale = true`, sinon les particules pas
  encore nées (échelle zéro) sont dessinées en grand et en noir pendant le premier cycle.
- Un corps posé (`global_transform`, `rail_move`) entre deux images de physique peut revenir
  où il était : garder sa position à soi (`GolfRound._at`) plutôt que relire le corps.
- Une boucle `AudioStreamWAV` est lue jusqu'à `loop_end` **compris**, sans marge après les
  données : régler une boucle avec `SoundKit.loop(wav, fin)` (marge recopiée du début),
  jamais `loop_end` à la main (lecture hors du tampon : plantage sur le téléphone, v1.0.6).
- Plantage sur le téléphone : `adb logcat` en débogage sans fil ; sans symboles (export
  debug), les chaînes d'erreur compilées près des adresses de la pile situent le fichier.
- Les mesures et captures avec `--audio-driver Dummy` ne mélangent aucun son : pour tester
  le son, lancer sans cet argument (vrai pilote audio).
- `Engine.time_scale` : jamais à la main, passer par `SlowMotion` (sinon un ralenti en
  annule un autre, ou traîne).
- `set_physics_process(false)` avant `add_child` ne tient pas : Godot le rallume au `_ready`
  d'un script qui a `_physics_process`. L'appeler après l'entrée dans l'arbre.
- Un objet libéré dans une variable typée : garder l'`instance_id` et vérifier.
- Héroïne : son corps (`Player`) reste **sans rotation** ; seul `model` tourne, avec des angles
  du monde. La poser avec `Player.place(xform)` (ou `respawn_at`), jamais `global_transform =`
  avec une rotation (elle marchait de travers). Où elle regarde : `Player.facing()`.
- `set_anchors_preset()` seul laisse une taille nulle : utiliser
  `set_anchors_and_offsets_preset()` pour un Control plein écran.
- Un signal d'autoload connecté à une lambda dans un Control : préférer une méthode.
- Après un nouveau `class_name`, relancer l'import avant les tests.
- Dans un test, une voiture de la circulation créée par `Traffic.add_car` roule déjà
  (`speed = cruise * 0.8`) : la mettre à 0 si le scénario la veut à l'arrêt. `Traffic._spawn`
  peut tirer une moto ou une dépanneuse : filtrer avec `VehicleCatalog.is_car()`.
- `signal` est un mot-clé : pas de variable ni de paramètre de ce nom.
- `PackedStringArray` n'a pas de `.any()` : `Array(args).any(...)`.
- Jolt reconstruit la forme composée d'un corps à chaque forme ajoutée : des milliers de formes
  dans un seul corps, c'est quadratique (des secondes au chargement). Un corps par morceau.
- `Generic6DOFJoint3D` (Jolt) : les repères sont pris quand `node_a`/`node_b` sont posés dans
  l'arbre ; limites linéaires verrouillées par défaut ; vider `node_a`/`node_b` détache.
- Paramètre d'instance (`lights_on`...) posé pendant les premières images : Godot le perd
  parfois (la planque restait éteinte la nuit) et ignore ensuite une valeur identique.
  `DayNight.refresh_lights()` repasse par l'autre valeur, une seconde après le chargement.
- Dans un test, un corps statique déplacé juste après son entrée dans la scène est encore vu
  à l'origine par la physique pendant la première image : lui donner sa position avant
  `add_node`.
- En test (sans écran), le serveur de rendu est factice : `MultiMesh.get_instance_transform()`
  et `get_instance_custom_data()` ne relisent rien. Garder ses propres copies.
