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

## Ce qu'il y a dans la version actuelle (jalon J2 : l'île)

Le jeu démarre maintenant sur **Puerto Ghetto**, devant la planque de Marisol, dans le ghetto.

- **L'île entière** (environ 2,7 × 2,1 km plus un îlot, 4,7 km² de terre), générée au lancement à partir
  d'un plan fixe (toujours la même île) : 12 quartiers (Ghetto, Centre-ville et ses tours,
  Quartier des Palmiers, Les Hauts, Grande Plage, Port, Marina, Golf, Aérodrome, Volcan et
  jungle, la Brousse, l'Îlot des Contrebandiers), environ 1 000 bâtiments, 1 400 palmiers,
  29 km de routes (avenues, rues, corniche, pistes de terre jusqu'au sommet du volcan, piste
  d'avion), la mer avec écume et hauts-fonds.
- **Voitures garées selon la richesse du quartier** : épaves et breaks au ghetto, berlines au
  Quartier des Palmiers, sportives rouges dans Les Hauts. Toutes se volent. Une voiture volée
  ne réapparaît pas tant qu'on reste dans le coin.
- **Cycle jour/nuit** (une journée = 24 min) : coucher de soleil rose et violet, fenêtres
  allumées la nuit, phares de la voiture qu'on conduit.
- **Radar** en haut à gauche : il tourne avec la caméra, dézoome avec la vitesse, montre la
  planque (vert) et l'itinéraire GPS (rose). Le toucher ouvre la carte.
- **Carte** plein écran (touche M sur PC) : glisser pour se déplacer, pincer pour zoomer,
  toucher un endroit pour y poser une destination ; le **GPS** trace l'itinéraire par la
  route et le recalcule en roulant.
- Nom du quartier affiché quand on y entre. Tomber à l'eau ramène sur la terre ferme
  (Marisol ne sait pas encore nager).
- Menu **Debug** : téléportation vers chaque lieu, heure (+2 h), vitesse du temps (×1, ×10,
  figé), passage au circuit d'essai du J1 (et retour).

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
  boutons d'action à droite. Près d'une voiture, le bouton **Action** devient **Voler**.
- **En voiture** : Gaz, Frein (marche arrière à l'arrêt), Frein à main, Sortir.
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
- **Documentation** : [`docs/PLAN.md`](docs/PLAN.md) (plan complet et feuille de route) et
  [`docs/HISTOIRE.md`](docs/HISTOIRE.md) (histoire, personnages, missions annexes).

```bash
# Tests unitaires et simulations de conduite (physique à 60 images/s fixes)
godot --headless --path . --fixed-fps 60 --script res://tests/run_tests.gd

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
```

Sur PC : clic pour contrôler la caméra, ZQSD pour bouger, Espace pour sauter, Maj pour
sprinter, E pour voler une voiture ou en sortir, M pour la carte, F1 pour le menu de debug,
Échap pour libérer la souris. En voiture : Z/S (ou flèches) pour accélérer et freiner, Q/D pour tourner, Espace
pour le frein à main. Une manette fonctionne aussi (gâchettes, stick gauche, RB).

### Arborescence

```
scenes/    scènes Godot (joueur, interface, niveaux)
scripts/   code GDScript (core = services globaux, actors, ui, vehicles, world)
data/      données (véhicules et quartiers en .tres)
shaders/   terrain, mer, routes, bâtiments, radar
tests/     tests unitaires et simulations (tests/unit/test_*.gd)
docs/      plan et histoire
ci/        clé de signature de debug Android (mot de passe public « android »)
```

La clé dans `ci/` est une clé de **debug** standard, volontairement publique : elle permet à
chaque APK de s'installer par-dessus le précédent. La clé de publication, si on publie un jour,
sera stockée dans les secrets GitHub et jamais dans le dépôt.
