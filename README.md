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

## Ce qu'il y a dans la version actuelle (jalon J0)

- Terrain d'essai avec toutes les surfaces (asphalte, terre, sable, herbe, boue, gravier,
  béton, bois), tremplins, escalier, caisses et barils à renverser.
- Personnage à la troisième personne : course, sprint, saut.
- Commandes tactiles : joystick à gauche (il apparaît sous le doigt), glisser à droite pour la
  caméra, boutons d'action à droite.
- Bouton **Debug** en haut à droite : stats de performance, résolution 3D, FPS max, ombres,
  anti-aliasing, sensibilité de la caméra, ralenti, réapparition.

## Développement

- **Moteur** : Godot **4.7.2** (rendu Mobile, physique Jolt), GDScript typé.
- **Documentation** : [`docs/PLAN.md`](docs/PLAN.md) (plan complet et feuille de route) et
  [`docs/HISTOIRE.md`](docs/HISTOIRE.md) (histoire, personnages, missions annexes).

```bash
# Tests unitaires
godot --headless --path . --script res://tests/run_tests.gd

# Lancer le jeu sur PC avec les commandes tactiles (simulées à la souris)
godot --path . -- --touch

# Capture d'écran automatique après 2 s (vérification du rendu)
godot --path . -- --screenshot=/chemin/capture.png
```

Sur PC : clic pour contrôler la caméra, ZQSD pour bouger, Espace pour sauter, Maj pour
sprinter, F1 pour le menu de debug, Échap pour libérer la souris.

### Arborescence

```
scenes/    scènes Godot (joueur, interface, niveaux)
scripts/   code GDScript (core = services globaux, actors, ui, world)
tests/     tests unitaires (tests/unit/test_*.gd)
docs/      plan et histoire
ci/        clé de signature de debug Android (mot de passe public « android »)
```

La clé dans `ci/` est une clé de **debug** standard, volontairement publique : elle permet à
chaque APK de s'installer par-dessus le précédent. La clé de publication, si on publie un jour,
sera stockée dans les secrets GitHub et jamais dans le dépôt.
