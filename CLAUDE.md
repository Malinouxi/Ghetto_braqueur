# Ghetto Braqueur : notes pour Claude

GTA-like parodique pour Android (téléphone de référence **Poco F5**, 60 FPS), île de
**Puerto Ghetto**, années 80, héroïne Marisol « La Chispa » Vega. Jeu solo, tactile, en
français, humour noir avec du sang. Le joueur teste sur son téléphone, quelques heures par
semaine, et répond à une liste numérotée de points à vérifier.

- **Où on en est, prochaine étape, bugs connus** : [`docs/SUIVI.md`](docs/SUIVI.md). Le lire
  en premier.
- Plan complet et feuille de route : [`docs/PLAN.md`](docs/PLAN.md) (section 10 : jalons).
- Histoire, personnages, missions : [`docs/HISTOIRE.md`](docs/HISTOIRE.md).
- Ce que contient la version actuelle (vu par le joueur) : [`README.md`](README.md).

## Outils

Godot **4.7.2** (rendu Mobile, physique Jolt), GDScript typé. Aucun asset externe : maillages
procéduraux (`MeshKit`), sons synthétisés, textures dans les shaders.

```bash
tools/godot.sh --version                       # télécharge Godot la première fois si besoin
tools/test.sh                                  # tous les tests (doit finir par « 0 échec(s) »)
tools/test.sh --only=test_shops                # un seul fichier de tests
tools/godot.sh --headless --path . --import    # après l'ajout d'un class_name
tools/shot.sh /tmp/shots/x.png res://scenes/world/island.tscn --at=Centre-ville --hour=21.5
```

- `--check-only` sur un script échoue (autoloads absents) : passer par `tools/test.sh`.
- Captures : Xvfb + lavapipe, **les FPS affichés ne veulent rien dire**. Plusieurs captures
  peuvent tourner en parallèle (`( ... &)`). Regarder l'image avec l'outil Read.
- Arguments de l'île (après `--`) : `--at=<lieu>` (lieux de `LANDMARKS` dans
  `island_layout.gd` : « Planque (Ghetto) », « Centre-ville », « Port », « Les Hauts »...), `--hour=21.5`, `--yaw=90`, `--gps=<lieu>`,
  `--map`, `--overview=x,y,z,yaw,pitch`, `--near=<type>[,distance]` (mobilier, `vitrine`...),
  `--shop=N[,back[,menu]]`, `--watch-traffic`, `--quit-after-ready=N` (test de fumée),
  `--screenshot=chemin.png`, `--screenshot-delay=3` (compté après le chargement de l'île),
  `--touch` (commandes tactiles sur PC), `--no-shadows`.
- Circuit d'essai du J1 : `res://scenes/test/test_level.tscn` (`--demo-drive`, `--demo-sand`).
  Galerie de personnages : `scripts/test/character_gallery.gd` (`--pose=`, `--style=`, `--walk`).

## CI et livraison

- Chaque push lance `.github/workflows/` (import, tests, export) et met à jour l'APK de la
  pré-version « dev » (lien dans le README). Les pushs qui ne touchent que `docs/` ou du `.md`
  ne lancent pas la CI.
- Vérifier la CI avec `gh api` (REST seulement) :
  `gh api "repos/Malinouxi/Ghetto_braqueur/actions/runs?head_sha=$(git rev-parse HEAD)"`.
- `ci/debug.keystore` est une clé de debug **volontairement publique** (mot de passe « android »).
- Commits en français, par étapes d'un jalon : « J4 (1/3) : ... », avec une liste à puces de ce
  qui change pour le joueur. En fin de jalon : README (« Ce qu'il y a dans la version
  actuelle »), tableau des jalons du PLAN, `docs/SUIVI.md`, puis une liste numérotée de points à
  tester sur le téléphone.

## Architecture

- Autoloads : `EventBus` (signaux globaux), `GameState` (argent, vie, énergie, `arsenal`,
  `wanted`), `InputRouter`, `Settings`, `DebugOverlay` (menu Debug, F1).
- Scène principale `scenes/world/island.tscn` → `scripts/world/island_world.gd` : génère l'île
  (`island/island_generator.gd` → `IslandMap`, plan fixe dans `island_layout.gd`), la construit
  (`island/island_builder.gd`), puis crée la vie : `life/pedestrians.gd`, `life/traffic.gd`,
  `parked_cars.gd`, `shops/shops.gd`, `pickups.gd`, puis la police (`scripts/police/police.gd`).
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
  vue, arrestation, « coincée en voiture »). Commissariat et hôpital : `world/services/`.
  Sons synthétisés (sirène, alarme) : `police_sounds.gd`.
- Combat (`scripts/combat/`) : `Combat` (enfant du joueur), armes en `.tres` (`data/weapons`),
  cibles = groupe `Combat.TARGET_GROUP` avec l'interface décrite dans `combat.gd`.
- Boutiques (`scripts/world/shops/`) : `ShopSite` (une par boutique, comptoir, vendeur
  `ShopClerk` qui est une cible) ; braquage express = `Holdup` (jauge d'intimidation, sac,
  alarme), affiché par `ui/holdup_hud.gd`. `ShopSite.robbing` = le braquage en cours (le
  joueur s'en sert pour le bouton « Crier »).
- Souris (PC) : pas dans la table des actions ; `InputRouter.mouse_button()` ne reçoit que les
  clics que l'interface n'a pas pris.
- Personnages : un seul maillage low-poly animé **par shader** (pas de squelette),
  `CharacterVisual` + poses (`CharacterVisual.Pose`), look par quartier (`character_look.gd`).
- Véhicules : physique à rayons maison (`vehicles/vehicle.gd`), surfaces dans `surfaces.gd`.
  Les voitures de la circulation roulent **sur rails** (cinématique, presque gratuit) et
  repassent en physique au choc (`life/traffic_car.gd`).
- Tests : `tests/unit/test_*.gd` (classe `TestSuite`, `assert_eq`, `assert_true`...), lancés
  par la scène `tests/run_tests.tscn` (les autoloads sont donc disponibles).

## Conventions

- GDScript **typé**, tabulations, commentaires `##` et textes du jeu **en français**, ton
  parodique (années 80, humour noir).
- Une fonctionnalité = des tests (placement, comportement, cas limites). Ne jamais désactiver un
  test pour passer.
- Matériaux : `MeshKit.vertex_color_material(roughness, emissive, double_sided)`. Les surfaces
  émissives ne brillent qu'avec l'uniform d'instance `lights_on` ; le groupe `STREET_LIGHTS` est
  allumé la nuit par `DayNight`. Éclairage commun : `shaders/include/lighting.gdshaderinc`.
- Générateur :
  - un **RNG séparé par nouvelle passe** (`L.SEED + 31`, `+47`, `+53`, `+59` déjà pris) pour ne
    pas décaler le reste de l'île ;
  - grille d'occupation `OCC_CELL` 2 m (`OCC_ROAD`, `OCC_SOLID`, `OCC_FURNITURE`) ;
  - `road_clearance_at(x, z).x` = distance au bord de l'asphalte, trottoir `SIDEWALK` = 2 m.
- Orientations : bâtiment `yaw = atan2(-t.y, t.x)` (X local le long de la route, +Z local à
  droite) ; mobilier `atan2(out.x, out.y)` (−Z face à la route) ; un `Label3D` regarde +Z, le
  tourner de PI pour qu'il regarde −Z.
- Performances (Poco F5) : `visibility_range_end` sur tout ce qui est petit, pas d'ombres pour
  les petits objets, maillages fusionnés par chunk. Repères : environ 280 draw calls dans le
  ghetto ; île générée en environ 1,7 s et construite en 1,2 s (machine de dev).

## Pièges déjà rencontrés (Godot 4.7)

- Les tableaux `const` imbriqués typés sont buggés : utiliser des tableaux non typés.
- Pas de lambda dans une coroutine appelée depuis un thread (crash).
- Un objet libéré dans une variable typée : garder l'`instance_id` et vérifier.
- `set_anchors_preset()` seul laisse une taille nulle : utiliser
  `set_anchors_and_offsets_preset()` pour un Control plein écran.
- Un signal d'autoload connecté à une lambda dans un Control : préférer une méthode.
- Après un nouveau `class_name`, relancer l'import avant les tests.
- Dans un test, une voiture de la circulation créée par `Traffic.add_car` roule déjà
  (`speed = cruise * 0.8`) : la mettre à 0 si le scénario la veut à l'arrêt.
